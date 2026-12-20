// SPDX-License-Identifier: MIT
// Testes do PrivacyBackend (CF18, #142, RF18, RNF06): so Qt Core, sem janela e sem rede. Os coletores sao FALSOS: programas de
// teste (scripts) numa pasta que vira o PATH, arquivos numa pasta temporaria e um dpkg/status de mentira.
// Confere a leitura de cada tipo de estado, que falha de leitura nunca vira "desligado" e que nenhum comando passa por shell.
#include "privacybackend.h"
#include "privacyfakes.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLocale>
#include <QRegularExpression>
#include <QTest>
#include <memory>

using namespace PrivacyFakes;

class TstPrivacyBackend : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void realListLoadsAndNeverClaimsOffWithoutReading();
    void readsEachKindOfState();
    void fileReadingHandlesQuotesFallbackAndLastValue();
    void readingAgainFollowsTheSystem();
    void failedReadsAreUnknownNeverOff();
    void unreadableStateOfThePackageIsNotAbsent();
    void argumentsAreNeverInterpretedByAShell();
    void invalidListMakesTheBackendUnavailable_data();
    void invalidListMakesTheBackendUnavailable();
    void namesFollowTheLocale();
    void destroyingWhileReadingIsSafe();
    void noNetworkLibraryIsLoadedAndNoShellIsUsed();

private:
    PrivacyBackend::Config config(const QStringList &entries, int probeTimeoutMs = 5000) { return m_env->config(entries, probeTimeoutMs); }
    QStringList fakeEntries() const { return m_env->entries(); }
    void fakeState(const QString &name, const QByteArray &value) { m_env->state(name, value); }
    QString dir() const { return m_env->dir(); }
    QString stateOf(const PrivacyBackend &b, const QString &id) const { return entry(b, id).value(QStringLiteral("state")).toString(); }
    QVariantMap entry(const PrivacyBackend &b, const QString &id) const
    {
        for (const QVariant &v : b.collectors()) {
            if (v.toMap().value(QStringLiteral("id")).toString() == id) {
                return v.toMap();
            }
        }
        return {};
    }
    void waitIdle(const PrivacyBackend &b) { QTRY_VERIFY_WITH_TIMEOUT(!b.reading(), 15000); }

    std::unique_ptr<Environment> m_env;
};

void TstPrivacyBackend::init()
{
    m_env = std::make_unique<Environment>();
    QLocale::setDefault(QLocale(QLocale::English, QLocale::UnitedStates));
}

void TstPrivacyBackend::cleanup()
{
    QLocale::setDefault(QLocale::c());
    m_env.reset();
}

// O coletores.json de verdade: carrega, na ordem, e com todos os programas ausentes nenhum coletor por comando aparece como "off".
void TstPrivacyBackend::realListLoadsAndNeverClaimsOffWithoutReading()
{
    PrivacyBackend::Config c = config(fakeEntries());
    c.collectorsFile = QStringLiteral(COLLECTORS_FILE);
    c.dpkgStatus = dir() + QStringLiteral("/nao-existe");
    PrivacyBackend b(c);
    QVERIFY(b.available());
    waitIdle(b);
    QStringList ids;
    for (const QVariant &v : b.collectors()) {
        ids << v.toMap().value(QStringLiteral("id")).toString();
    }
    QCOMPARE(ids, (QStringList{QStringLiteral("user-feedback"), QStringLiteral("apport"), QStringLiteral("whoopsie"), QStringLiteral("popularity-contest"),
                               QStringLiteral("ubuntu-report"), QStringLiteral("motd-news"), QStringLiteral("apt-news"), QStringLiteral("release-check")}));
    QCOMPARE(entry(b, QStringLiteral("user-feedback")).value(QStringLiteral("name")).toString(), QStringLiteral("KDE usage feedback (KUserFeedback)"));
    QVERIFY(entry(b, QStringLiteral("apport")).value(QStringLiteral("needsAdmin")).toBool());
    // Sem kreadconfig6, systemctl e dpkg legiveis, so a leitura por arquivo pode concluir algo; as por comando ficam desconhecidas.
    for (const char *id : {"user-feedback", "whoopsie", "ubuntu-report", "release-check"}) {
        QCOMPARE(stateOf(b, QString::fromLatin1(id)), QStringLiteral("unknown"));
    }
}

void TstPrivacyBackend::readsEachKindOfState()
{
    fakeState(QStringLiteral("kc-UserKey"), "2");
    fakeState(QStringLiteral("etc-fake"), "enabled=0");
    fakeState(QStringLiteral("unit-fake.timer"), "enabled");
    QVERIFY(writeFile(dir() + QStringLiteral("/uaclient.conf"), "contract_url: https://x\nua_config:\n  apt_news: false  # comentario\n"));
    fakeState(QStringLiteral("kc-Weird"), "banana");
    PrivacyBackend b(config(fakeEntries()));
    waitIdle(b);
    QCOMPARE(stateOf(b, QStringLiteral("fake-user")), QStringLiteral("on"));
    QCOMPARE(stateOf(b, QStringLiteral("fake-file")), QStringLiteral("off"));
    QCOMPARE(stateOf(b, QStringLiteral("fake-unit")), QStringLiteral("on"));
    // Sem saida e com o pacote fora do dpkg/status: ausente. (O "Package:" dentro de uma descricao nao conta.)
    QCOMPARE(stateOf(b, QStringLiteral("fake-absent")), QStringLiteral("absent"));
    QCOMPARE(stateOf(b, QStringLiteral("fake-colon")), QStringLiteral("off"));
    // Valor fora de on e off: desconhecido.
    QCOMPARE(stateOf(b, QStringLiteral("fake-weird")), QStringLiteral("unknown"));
}

// Leitura por arquivo como o popularity-contest de verdade: valor entre aspas, o arquivo de padroes quando o principal nao tem a
// chave (ou nao existe), o ultimo valor da chave e o `missing` quando nenhum arquivo existe.
void TstPrivacyBackend::fileReadingHandlesQuotesFallbackAndLastValue()
{
    const auto file = [this](const QString &name) { return m_env->path(name); };
    const QString disable = QStringLiteral(R"(["sed", "-i", "-e", "s/^PARTICIPATE=.*/PARTICIPATE=\"no\"/", "/etc/popularity-contest.conf"])");
    const auto entryFor = [&](const QString &id, const QString &main, const QString &fallback) {
        const QString read = QStringLiteral(R"({"file": "%1", "key": "PARTICIPATE", "fallbackFile": "%2", "on": ["yes"], "off": ["no"], "missing": "off"})")
                                 .arg(file(main), file(fallback));
        return collector(id, true, QStringLiteral("fakepkg"), read, disable);
    };
    QVERIFY(writeFile(file(QStringLiteral("aspas.conf")), "# popularity-contest\nPARTICIPATE=\"yes\" # sim\n"));
    QVERIFY(writeFile(file(QStringLiteral("semchave.conf")), "MY_HOSTID=\"abc\"\n"));
    QVERIFY(writeFile(file(QStringLiteral("padroes.conf")), "PARTICIPATE=\"no\"\n"));
    QVERIFY(writeFile(file(QStringLiteral("ultimo.conf")), "PARTICIPATE=\"no\"\nPARTICIPATE='yes'\n"));
    PrivacyBackend b(config({entryFor(QStringLiteral("aspas"), QStringLiteral("aspas.conf"), QStringLiteral("padroes.conf")),
                             entryFor(QStringLiteral("via-fallback"), QStringLiteral("semchave.conf"), QStringLiteral("padroes.conf")),
                             entryFor(QStringLiteral("sem-principal"), QStringLiteral("nao-existe.conf"), QStringLiteral("padroes.conf")),
                             entryFor(QStringLiteral("ultimo"), QStringLiteral("ultimo.conf"), QStringLiteral("padroes.conf")),
                             entryFor(QStringLiteral("nenhum"), QStringLiteral("nao-existe.conf"), QStringLiteral("tambem-nao.conf"))}));
    waitIdle(b);
    QCOMPARE(stateOf(b, QStringLiteral("aspas")), QStringLiteral("on"));
    QCOMPARE(stateOf(b, QStringLiteral("via-fallback")), QStringLiteral("off"));
    QCOMPARE(stateOf(b, QStringLiteral("sem-principal")), QStringLiteral("off"));
    QCOMPARE(stateOf(b, QStringLiteral("ultimo")), QStringLiteral("on"));
    QCOMPARE(stateOf(b, QStringLiteral("nenhum")), QStringLiteral("off"));
}
void TstPrivacyBackend::readingAgainFollowsTheSystem()
{
    fakeState(QStringLiteral("kc-UserKey"), "1");
    PrivacyBackend b(config(fakeEntries()));
    waitIdle(b);
    QCOMPARE(stateOf(b, QStringLiteral("fake-user")), QStringLiteral("on"));
    fakeState(QStringLiteral("kc-UserKey"), "0");
    b.refresh();
    QVERIFY(b.reading());
    waitIdle(b);
    QCOMPARE(stateOf(b, QStringLiteral("fake-user")), QStringLiteral("off"));
}

void TstPrivacyBackend::failedReadsAreUnknownNeverOff()
{
    // Programa que nao existe.
    QVERIFY(QFile::remove(dir() + QStringLiteral("/bin/kreadconfig6")));
    // systemctl que sai sem dizer nada (unidade que o pacote instalado nao tem): desconhecido, nao "off" nem "absent".
    PrivacyBackend missingProgram(config(fakeEntries()));
    waitIdle(missingProgram);
    QCOMPARE(stateOf(missingProgram, QStringLiteral("fake-user")), QStringLiteral("unknown"));
    QCOMPARE(stateOf(missingProgram, QStringLiteral("fake-unit")), QStringLiteral("unknown"));
    // Arquivo que existe e nao pode ser lido.
    const QString etc = dir() + QStringLiteral("/etc-fake");
    fakeState(QStringLiteral("etc-fake"), "enabled=0");
    QFile::setPermissions(etc, QFile::WriteOwner);
    if (!QFile(etc).open(QIODevice::ReadOnly)) {
        PrivacyBackend unreadable(config(fakeEntries()));
        waitIdle(unreadable);
        QCOMPARE(stateOf(unreadable, QStringLiteral("fake-file")), QStringLiteral("unknown"));
    }
    QFile::setPermissions(etc, QFile::ReadOwner | QFile::WriteOwner);
    // Leitura que trava: o tempo acaba, o processo morre e o estado fica desconhecido.
    QVERIFY(writeFile(dir() + QStringLiteral("/bin/kreadconfig6"), "#!/bin/sh\nexec /bin/sleep 20\n", true));
    PrivacyBackend hanging(config(fakeEntries(), 300));
    QVERIFY(hanging.reading());
    waitIdle(hanging);
    QCOMPARE(stateOf(hanging, QStringLiteral("fake-user")), QStringLiteral("unknown"));
    // Programa que falha sem saida.
    QVERIFY(writeFile(dir() + QStringLiteral("/bin/kreadconfig6"), "#!/bin/sh\nexit 3\n", true));
    PrivacyBackend failing(config(fakeEntries()));
    waitIdle(failing);
    QCOMPARE(stateOf(failing, QStringLiteral("fake-user")), QStringLiteral("unknown"));
}

void TstPrivacyBackend::unreadableStateOfThePackageIsNotAbsent()
{
    // Sem o dpkg/status nao ha como dizer "ausente": sem saida do programa o estado e desconhecido.
    PrivacyBackend::Config c = config(fakeEntries());
    c.dpkgStatus = dir() + QStringLiteral("/nao-existe");
    PrivacyBackend b(c);
    waitIdle(b);
    QCOMPARE(stateOf(b, QStringLiteral("fake-absent")), QStringLiteral("unknown"));
    // Arquivo ausente de pacote instalado: vale o `missing` do coletores.json; sem dpkg legivel, desconhecido.
    QCOMPARE(stateOf(b, QStringLiteral("fake-file")), QStringLiteral("unknown"));
    PrivacyBackend withDpkg(config(fakeEntries()));
    waitIdle(withDpkg);
    QCOMPARE(stateOf(withDpkg, QStringLiteral("fake-file")), QStringLiteral("on"));
}

// Cada argumento chega ao programa exatamente como esta no arquivo: nada passa por shell, entao `$(...)`, crase, `;` e `|` sao
// so texto.
void TstPrivacyBackend::argumentsAreNeverInterpretedByAShell()
{
    const QString mark = dir() + QStringLiteral("/PWNED");
    const QString evil = QStringLiteral("$(touch %1);`touch %1`|touch %1 && touch %1").arg(mark);
    QJsonArray readArgv;
    for (const QString &arg : {QStringLiteral("kreadconfig6"), QStringLiteral("--key"), evil}) {
        readArgv.append(arg);
    }
    const QString read = QStringLiteral(R"({"argv": %1, "on": ["1"], "off": ["0"]})").arg(QString::fromUtf8(QJsonDocument(readArgv).toJson(QJsonDocument::Compact)));
    PrivacyBackend b(config({collector(QStringLiteral("evil"), false, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["kwriteconfig6", "--key", "X", "0"])"))}));
    waitIdle(b);
    QVERIFY(!QFileInfo::exists(mark));
    QCOMPARE(QString::fromUtf8(readAll(dir() + QStringLiteral("/kc-args"))), QStringLiteral("--key\n%1\n").arg(evil));
}

void TstPrivacyBackend::invalidListMakesTheBackendUnavailable_data()
{
    QTest::addColumn<QString>("json");
    const QString read = QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "x.timer"], "on": ["enabled"], "off": ["disabled"]})");
    const QString ok = QStringLiteral(R"(["systemctl", "mask", "x.timer"])");
    QTest::newRow("not json") << QStringLiteral("nope");
    QTest::newRow("wrong version") << QStringLiteral(R"({"version": 2, "collectors": []})");
    QTest::newRow("empty list") << document({});
    QTest::newRow("program with a path") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"), read, QStringLiteral(R"(["/bin/sh", "-c", "x"])"))});
    QTest::newRow("read program with a path") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"),
                                                                    QStringLiteral(R"({"argv": ["./x"], "on": ["1"], "off": ["0"]})"), ok)});
    QTest::newRow("argument with a newline") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"), read, QStringLiteral(R"(["systemctl", "a\nb"])"))});
    QTest::newRow("disable is text") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"), read, QStringLiteral(R"("systemctl mask x")"))});
    QTest::newRow("no on states") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"),
                                                         QStringLiteral(R"({"argv": ["systemctl"], "on": [], "off": ["0"]})"), ok)});
    QTest::newRow("repeated id") << document({collector(QStringLiteral("a"), false, QStringLiteral("p"), read, ok), collector(QStringLiteral("a"), false, QStringLiteral("p"), read, ok)});
}

void TstPrivacyBackend::invalidListMakesTheBackendUnavailable()
{
    QFETCH(QString, json);
    PrivacyBackend::Config c = config({});
    QVERIFY(writeFile(c.collectorsFile, json.toUtf8()));
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: privacy")));
    PrivacyBackend b(c);
    QVERIFY(!b.available());
    QVERIFY(!b.reading());
    QVERIFY(b.collectors().isEmpty());
    // Lista ausente.
    c.collectorsFile = dir() + QStringLiteral("/nao-existe.json");
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: privacy")));
    PrivacyBackend missing(c);
    QVERIFY(!missing.available());
}

void TstPrivacyBackend::namesFollowTheLocale()
{
    PrivacyBackend en(config(fakeEntries()));
    QCOMPARE(entry(en, QStringLiteral("fake-user")).value(QStringLiteral("name")).toString(), QStringLiteral("Name fake-user"));
    QLocale::setDefault(QLocale(QLocale::Portuguese, QLocale::Brazil));
    QCOMPARE(entry(en, QStringLiteral("fake-user")).value(QStringLiteral("name")).toString(), QStringLiteral("Nome fake-user"));
    QCOMPARE(entry(en, QStringLiteral("fake-user")).value(QStringLiteral("sends")).toString(), QStringLiteral("Envia fake-user"));
    waitIdle(en);
}

void TstPrivacyBackend::destroyingWhileReadingIsSafe()
{
    QVERIFY(writeFile(dir() + QStringLiteral("/kc-hang"), "x"));
    auto b = std::make_unique<PrivacyBackend>(config(fakeEntries()));
    QVERIFY(b->reading());
    b.reset();
    QTest::qWait(100);
}

void TstPrivacyBackend::noNetworkLibraryIsLoadedAndNoShellIsUsed()
{
    const QString maps = QString::fromUtf8(readAll(QStringLiteral("/proc/self/maps")));
    if (maps.isEmpty()) {
        QSKIP("sem /proc/self/maps (so Linux)");
    }
    QVERIFY(!maps.contains(QStringLiteral("libQt6Network")));
    // O codigo do backend nao tem caminho para um shell: nada de `sh -c`, `bash`, startDetached nem execute.
    const QString source = QString::fromUtf8(readAll(QStringLiteral(BACKEND_SOURCE)));
    QVERIFY(!source.isEmpty());
    for (const char *forbidden : {"/bin/sh", "bash", "\"sh\"", "\"-c\"", "startDetached", "QProcess::execute", "system(", "popen("}) {
        QVERIFY2(!source.contains(QLatin1String(forbidden)), forbidden);
    }
}

QTEST_MAIN(TstPrivacyBackend)
#include "tst_privacybackend.moc"
