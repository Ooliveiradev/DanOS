// SPDX-License-Identifier: MIT
// Testes do UpdatesBackend (CF35, #162, RF35, RNF06): so Qt Core, sem janela. Confere que o aviso de reinicio so le o
// arquivo do sistema, que o Discover abre com `--mode update`, que nada na classe reinicia o sistema e que o processo
// de teste nao carrega Qt Network.
#include "updatesbackend.h"

#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QMetaMethod>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
// Programa de teste no lugar do Discover: grava os argumentos recebidos, um por linha, em $DANOS_TEST_ARGS.
QString writeFakeDiscover(const QString &dir, const QString &name = QStringLiteral("plasma-discover"), bool executable = true)
{
    const QString path = dir + QLatin1Char('/') + name;
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return {};
    }
    f.write("#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$DANOS_TEST_ARGS\"\n");
    f.close();
    QFile::setPermissions(path, executable ? (QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner) : (QFile::ReadOwner | QFile::WriteOwner));
    return path;
}

QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

bool writeFile(const QString &path, const QByteArray &data)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return false;
    }
    f.write(data);
    return true;
}
} // namespace

class TstUpdatesBackend : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void rebootRequiredFollowsTheFileAndOnlyReadsIt();
    void anExistingRebootFileIsNeverChanged();
    void discoverAvailableFollowsTheProgram();
    void discoverIsFoundInThePath();
    void openDiscoverStartsItInUpdateMode();
    void openDiscoverWithoutTheProgramFailsAndRecovers();
    void openingDiscoverDoesNotChangeTheRestartState();
    void theClassHasNoWayToRestartTheSystem();
    void noNetworkLibraryIsLoaded();

private:
    // Uma pasta nova por teste: os testes criam o "Discover" e o arquivo de reinicio, e nenhum herda o do anterior.
    std::unique_ptr<QTemporaryDir> m_dir;
    QByteArray m_savedPath;
    QByteArray m_savedArgs;
};

void TstUpdatesBackend::init()
{
    m_dir = std::make_unique<QTemporaryDir>();
    QVERIFY(m_dir->isValid());
    m_savedPath = qgetenv("PATH");
    m_savedArgs = qgetenv("DANOS_TEST_ARGS");
    qputenv("DANOS_TEST_ARGS", m_dir->filePath(QStringLiteral("args.txt")).toLocal8Bit());
}

void TstUpdatesBackend::cleanup()
{
    qputenv("PATH", m_savedPath);
    if (m_savedArgs.isEmpty()) {
        qunsetenv("DANOS_TEST_ARGS");
    } else {
        qputenv("DANOS_TEST_ARGS", m_savedArgs);
    }
}

void TstUpdatesBackend::rebootRequiredFollowsTheFileAndOnlyReadsIt()
{
    const QString file = m_dir->filePath(QStringLiteral("reboot-required"));
    UpdatesBackend backend(QStringLiteral("/nao/existe/plasma-discover"), file);
    QVERIFY(!backend.rebootRequired());
    QVERIFY(!QFileInfo::exists(file)); // ler nunca cria o arquivo

    QSignalSpy changed(&backend, &UpdatesBackend::changed);
    QVERIFY(writeFile(file, "*** System restart required ***\n"));
    backend.refresh();
    QVERIFY(backend.rebootRequired());
    QCOMPARE(changed.count(), 1);
    backend.refresh(); // sem mudanca, sem sinal
    QCOMPARE(changed.count(), 1);

    QVERIFY(QFile::remove(file));
    backend.refresh();
    QVERIFY(!backend.rebootRequired());
    QCOMPARE(changed.count(), 2);
    QVERIFY(!QFileInfo::exists(file));

    // Sem caminho, nunca ha pedido de reinicio.
    UpdatesBackend noFile(QStringLiteral("/nao/existe/plasma-discover"), QString());
    QVERIFY(!noFile.rebootRequired());
}

// O arquivo pode ter o conteudo e a data que o sistema deu: so a existencia importa e nada e escrito nele.
void TstUpdatesBackend::anExistingRebootFileIsNeverChanged()
{
    const QString file = m_dir->filePath(QStringLiteral("reboot-required"));
    const QByteArray content = "*** System restart required ***\n";
    QVERIFY(writeFile(file, content));
    const QDateTime before = QFileInfo(file).lastModified();
    UpdatesBackend backend(QStringLiteral("/nao/existe/plasma-discover"), file);
    QVERIFY(backend.rebootRequired());
    backend.refresh();
    backend.openDiscoverUpdates(); // falha de proposito (programa inexistente)
    QCOMPARE(readAll(file), content);
    QCOMPARE(QFileInfo(file).lastModified(), before);
}

void TstUpdatesBackend::discoverAvailableFollowsTheProgram()
{
    const QString rebootFile = m_dir->filePath(QStringLiteral("reboot-required"));
    UpdatesBackend missing(m_dir->filePath(QStringLiteral("nao-existe")), rebootFile);
    QVERIFY(!missing.discoverAvailable());
    UpdatesBackend empty(QString(), rebootFile);
    QVERIFY(!empty.discoverAvailable());
    // Um arquivo que nao e executavel nao e o Discover.
    const QString plain = writeFakeDiscover(m_dir->path(), QStringLiteral("sem-permissao"), false);
    QVERIFY(!plain.isEmpty());
    UpdatesBackend notExecutable(plain, rebootFile);
    QVERIFY(!notExecutable.discoverAvailable());
    // Uma pasta tambem nao.
    UpdatesBackend directory(m_dir->path(), rebootFile);
    QVERIFY(!directory.discoverAvailable());
    const QString ok = writeFakeDiscover(m_dir->path());
    QVERIFY(!ok.isEmpty());
    UpdatesBackend good(ok, rebootFile);
    QVERIFY(good.discoverAvailable());
    QVERIFY(!good.launchFailed());
}

// O nome simples (o padrao) e procurado no PATH, como o shell faria.
void TstUpdatesBackend::discoverIsFoundInThePath()
{
    const QString rebootFile = m_dir->filePath(QStringLiteral("reboot-required"));
    qputenv("PATH", m_dir->path().toLocal8Bit());
    UpdatesBackend before(QString::fromLatin1(UpdatesBackend::kDefaultProgram), rebootFile);
    QVERIFY(!before.discoverAvailable());
    QVERIFY(!writeFakeDiscover(m_dir->path()).isEmpty());
    UpdatesBackend after(QString::fromLatin1(UpdatesBackend::kDefaultProgram), rebootFile);
    QVERIFY(after.discoverAvailable());
    // O padrao de producao e o programa do Discover e o arquivo do update-notifier.
    QCOMPARE(QString::fromLatin1(UpdatesBackend::kDefaultProgram), QStringLiteral("plasma-discover"));
    QCOMPARE(QString::fromLatin1(UpdatesBackend::kDefaultRebootFile), QStringLiteral("/var/run/reboot-required"));
}

void TstUpdatesBackend::openDiscoverStartsItInUpdateMode()
{
    const QString program = writeFakeDiscover(m_dir->path());
    UpdatesBackend backend(program, m_dir->filePath(QStringLiteral("reboot-required")));
    QVERIFY(backend.discoverAvailable());
    QVERIFY(backend.openDiscoverUpdates());
    QVERIFY(!backend.launchFailed());
    // A secao Atualizacoes do Discover: `--mode update` (o Discover lista os modos com --listmodes: Update).
    const QString args = m_dir->filePath(QStringLiteral("args.txt"));
    QTRY_COMPARE_WITH_TIMEOUT(readAll(args), QByteArray("--mode\nupdate\n"), 10000);
}

void TstUpdatesBackend::openDiscoverWithoutTheProgramFailsAndRecovers()
{
    const QString program = m_dir->filePath(QStringLiteral("plasma-discover"));
    UpdatesBackend backend(program, m_dir->filePath(QStringLiteral("reboot-required")));
    QVERIFY(!backend.discoverAvailable());
    QSignalSpy changed(&backend, &UpdatesBackend::changed);
    QVERIFY(!backend.openDiscoverUpdates());
    QVERIFY(backend.launchFailed());
    QVERIFY(changed.count() >= 1);
    QVERIFY(!QFileInfo::exists(m_dir->filePath(QStringLiteral("args.txt"))));
    // O Discover aparece depois (instalado pela propria pagina de programas, por exemplo): a proxima tentativa limpa o erro.
    QVERIFY(!writeFakeDiscover(m_dir->path()).isEmpty());
    QVERIFY(backend.openDiscoverUpdates());
    QVERIFY(!backend.launchFailed());
    QVERIFY(backend.discoverAvailable());
    QTRY_COMPARE_WITH_TIMEOUT(readAll(m_dir->filePath(QStringLiteral("args.txt"))), QByteArray("--mode\nupdate\n"), 10000);
}

// RF35: abrir o Discover nunca mexe no estado de reinicio (a pagina so mostra o aviso).
void TstUpdatesBackend::openingDiscoverDoesNotChangeTheRestartState()
{
    const QString file = m_dir->filePath(QStringLiteral("reboot-required"));
    UpdatesBackend backend(writeFakeDiscover(m_dir->path()), file);
    QVERIFY(!backend.rebootRequired());
    QVERIFY(backend.openDiscoverUpdates());
    QVERIFY(!backend.rebootRequired());
    QVERIFY(!QFileInfo::exists(file));
    QVERIFY(writeFile(file, "x\n"));
    backend.refresh();
    QVERIFY(backend.rebootRequired());
    QVERIFY(backend.openDiscoverUpdates());
    QVERIFY(backend.rebootRequired());
    QVERIFY(QFileInfo::exists(file));
}

// RF35 (sem reinicio forcado): a classe so tem refresh() e openDiscoverUpdates(); nenhum metodo chamavel pela
// interface reinicia, desliga ou instala. Se alguem acrescentar um, este teste obriga a decidir de proposito.
void TstUpdatesBackend::theClassHasNoWayToRestartTheSystem()
{
    const QMetaObject *meta = &UpdatesBackend::staticMetaObject;
    QStringList methods;
    for (int i = meta->methodOffset(); i < meta->methodCount(); ++i) {
        methods << QString::fromLatin1(meta->method(i).name());
    }
    methods.sort();
    QCOMPARE(methods, (QStringList{"changed", "openDiscoverUpdates", "refresh"}));
    // As propriedades so leem.
    for (int i = meta->propertyOffset(); i < meta->propertyCount(); ++i) {
        QVERIFY2(!meta->property(i).isWritable(), meta->property(i).name());
    }
}

// RNF06: a pagina nao tem como abrir conexao: o processo deste teste so liga com Qt Core e o Qt Test.
void TstUpdatesBackend::noNetworkLibraryIsLoaded()
{
    const QString maps = QString::fromUtf8(readAll(QStringLiteral("/proc/self/maps")));
    if (maps.isEmpty()) {
        QSKIP("sem /proc/self/maps (so Linux)");
    }
    QVERIFY(!maps.contains(QStringLiteral("libQt6Network")));
}

QTEST_MAIN(TstUpdatesBackend)
#include "tst_updatesbackend.moc"
