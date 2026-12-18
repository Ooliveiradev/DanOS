// SPDX-License-Identifier: MIT
// Testes do motor do KCM contra um duble do `danos-appearance` (sem Plasma).
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

#include <memory>

#include "appearancebackend.h"

namespace
{
constexpr int kTimeoutMs = 5000;
}

class TestAppearanceBackend : public QObject
{
    Q_OBJECT

private:
    QTemporaryDir m_dir;

    QString fake() const { return QStringLiteral(FAKE_CLI); }
    QString confPath() const { return m_dir.filePath(QStringLiteral("appearance.conf")); }

    QStringList calls() const
    {
        QFile f(m_dir.filePath(QStringLiteral("calls")));
        if (!f.open(QIODevice::ReadOnly)) {
            return {};
        }
        return QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    }

    void writeConf(const QString &text)
    {
        QFile f(confPath());
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(text.toUtf8());
    }

    void writeState(const QString &theme, const QString &blur, const QString &accent = QStringLiteral("blue"), int strength = 8,
                    bool autoDisabled = false)
    {
        writeConf(QStringLiteral("THEME=%1\nBLUR=%2\nACCENT=%3\nBLUR_STRENGTH=%4\n").arg(theme, blur, accent).arg(strength)
                  + (autoDisabled ? QStringLiteral("AUTO_BLUR_DISABLED=true\n") : QString()));
    }

    bool waitIdle(AppearanceBackend &b) { return QTest::qWaitFor([&b] { return !b.busy(); }, kTimeoutMs); }

    // Motor ja com o estado lido do duble.
    std::unique_ptr<AppearanceBackend> make(int undoMs = 5000)
    {
        auto b = std::make_unique<AppearanceBackend>(fake(), undoMs);
        b->setTokensPath(QStringLiteral(TOKENS_JSON));
        b->refresh();
        if (!waitIdle(*b)) {
            QTest::qFail("o refresh nao terminou", __FILE__, __LINE__);
        }
        return b;
    }

private Q_SLOTS:
    void init()
    {
        QVERIFY(m_dir.isValid());
        QFile::remove(m_dir.filePath(QStringLiteral("calls")));
        QFile::remove(confPath());
        qputenv("FAKE_DIR", m_dir.path().toUtf8());
        qunsetenv("FAKE_FAIL");
        qunsetenv("FAKE_BAD_STATUS");
        qunsetenv("FAKE_SLOW");
        qunsetenv("FAKE_FAIL_AFTER");
    }

    void parseStatus_data()
    {
        QTest::addColumn<QString>("output");
        QTest::addColumn<bool>("ok");
        QTest::addColumn<bool>("dark");
        QTest::addColumn<bool>("glass");
        QTest::addColumn<QString>("accent");
        QTest::addColumn<int>("strength");
        QTest::newRow("escuro e vidro") << R"({"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":8})" << true << true << true
                                        << "blue" << 8;
        QTest::newRow("claro sem vidro") << "{\"version\":1,\"theme\":\"light\",\"blur\":\"off\",\"accent\":\"pink\",\"blur_strength\":12}\n" << true
                                         << false << false << "pink" << 12;
        QTest::newRow("texto antigo") << "Tema: dark\nVidro fosco: on\n" << false << true << true << "blue" << 8;
        QTest::newRow("versao 2") << R"({"version":2,"theme":"dark","blur":"on","accent":"blue","blur_strength":8})" << false << true << true << "blue" << 8;
        QTest::newRow("sem accent") << R"({"version":1,"theme":"dark","blur":"on","blur_strength":8})" << false << true << true << "blue" << 8;
        QTest::newRow("tema invalido") << R"({"version":1,"theme":"roxo","blur":"on","accent":"blue","blur_strength":8})" << false << true << true << "blue" << 8;
        QTest::newRow("intensidade fora") << R"({"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":16})" << false << true << true
                                          << "blue" << 8;
        QTest::newRow("vazio") << "" << false << true << true << "blue" << 8;
    }

    void parseStatus()
    {
        QFETCH(QString, output);
        QFETCH(bool, ok);
        QFETCH(bool, dark);
        QFETCH(bool, glass);
        QFETCH(QString, accent);
        QFETCH(int, strength);
        AppearanceBackend::State state;
        QCOMPARE(AppearanceBackend::parseStatus(output, state), ok);
        if (ok) {
            QCOMPARE(state.dark, dark);
            QCOMPARE(state.glass, glass);
            QCOMPARE(state.accent, accent);
            QCOMPARE(state.blurStrength, strength);
        }
    }

    void parseStatusReadsAutoBlurDisabled()
    {
        AppearanceBackend::State state;
        bool autoDisabled = false;
        const QString base = QStringLiteral("{\"version\":1,\"theme\":\"dark\",\"blur\":\"off\",\"accent\":\"blue\",\"blur_strength\":8%1}");
        QVERIFY(AppearanceBackend::parseStatus(base.arg(QStringLiteral(",\"auto_blur_disabled\":true")), state, &autoDisabled));
        QVERIFY(autoDisabled);
        QVERIFY(AppearanceBackend::parseStatus(base.arg(QStringLiteral(",\"auto_blur_disabled\":false")), state, &autoDisabled));
        QVERIFY(!autoDisabled);
        // CLI sem o campo: false, e o resto continua valido.
        autoDisabled = true;
        QVERIFY(AppearanceBackend::parseStatus(base.arg(QString()), state, &autoDisabled));
        QVERIFY(!autoDisabled);
    }

    void commandsForListsOnlyDifferences()
    {
        AppearanceBackend::State a;
        AppearanceBackend::State b = a;
        QVERIFY(AppearanceBackend::commandsFor(a, b).isEmpty());
        b.dark = false;
        b.glass = false;
        b.accent = QStringLiteral("green");
        b.blurStrength = 12;
        const QList<QStringList> expected = {{QStringLiteral("light")},
                                             {QStringLiteral("blur"), QStringLiteral("off")},
                                             {QStringLiteral("accent"), QStringLiteral("green")},
                                             {QStringLiteral("blur-strength"), QStringLiteral("12")}};
        QCOMPARE(AppearanceBackend::commandsFor(a, b), expected);
    }

    void blurLevelsMatchTokens()
    {
        // Padrao (nivel 1) e o glass.blur-strength de design/tokens.json.
        QFile f(QStringLiteral(TOKENS_JSON));
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QJsonObject glass = QJsonDocument::fromJson(f.readAll()).object().value(QLatin1String("glass")).toObject();
        QCOMPARE(AppearanceBackend::kBlurLevels[1], glass.value(QLatin1String("blur-strength")).toInt());
        QCOMPARE(AppearanceBackend::kBlurLevels[0], 4);
        QCOMPARE(AppearanceBackend::kBlurLevels[2], 12);
    }

    void tokensGiveAccentsAndColors()
    {
        auto b = make();
        QCOMPARE(b->accents(), (QStringList{QStringLiteral("blue"), QStringLiteral("violet"), QStringLiteral("pink"), QStringLiteral("green"),
                                            QStringLiteral("orange")}));
        QCOMPARE(b->accentColor(QStringLiteral("blue"), true), QColor(QStringLiteral("#6C8EF5")));
        QCOMPARE(b->accentColor(QStringLiteral("blue"), false), QColor(QStringLiteral("#3F63D8")));
        QCOMPARE(b->tokenColor(QStringLiteral("surface-base"), true), QColor(QStringLiteral("#14161C")));
        QCOMPARE(b->tokenColor(QStringLiteral("surface-base"), false), QColor(QStringLiteral("#F4F6FA")));
        QCOMPARE(b->tokenRadius(QStringLiteral("window")), 12);
        QVERIFY(!b->accentColor(QStringLiteral("roxo"), true).isValid());
    }

    void missingTokensGiveNoAccents()
    {
        AppearanceBackend b(fake());
        b.setTokensPath(QStringLiteral("/nao/existe/tokens.json"));
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(b.accents().isEmpty());
        b.setAccent(QStringLiteral("blue")); // sem a lista de nomes nao ha como validar
        QVERIFY(!b.busy());
    }

    void refreshReadsState()
    {
        writeState(QStringLiteral("light"), QStringLiteral("off"), QStringLiteral("pink"), 12);
        AppearanceBackend b(fake());
        b.setTokensPath(QStringLiteral(TOKENS_JSON));
        QVERIFY(!b.loaded());
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(b.loaded());
        QVERIFY(!b.dark());
        QVERIFY(!b.glass());
        QCOMPARE(b.accent(), QStringLiteral("pink"));
        QCOMPARE(b.blurStrength(), 12);
        QCOMPARE(b.blurLevel(), 2);
        QVERIFY(!b.undoAvailable());
        QVERIFY(!b.glassBlocked());
        QCOMPARE(calls(), QStringList{QStringLiteral("status --json")});
    }

    void blurLevelIsNearestMark()
    {
        writeState(QStringLiteral("dark"), QStringLiteral("on"), QStringLiteral("blue"), 5);
        auto b = make();
        QCOMPARE(b->blurLevel(), 0);
        writeState(QStringLiteral("dark"), QStringLiteral("on"), QStringLiteral("blue"), 11);
        b->refresh();
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->blurLevel(), 2);
    }

    void changesBeforeLoadAreIgnored()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        QVERIFY(!b.busy());
        QVERIFY(calls().isEmpty());
    }

    void setDarkCallsCliAndOpensWindow()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(b->busy());
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->dark());
        QVERIFY(b->undoAvailable());
        QVERIFY(b->undoSecondsLeft() > 0);
        QCOMPARE(calls(), (QStringList{QStringLiteral("status --json"), QStringLiteral("light")}));
    }

    void setGlassAccentAndLevelCallCli()
    {
        auto b = make();
        b->setGlass(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->glass());
        b->setGlass(true);
        QVERIFY(waitIdle(*b));
        b->setAccent(QStringLiteral("violet"));
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->accent(), QStringLiteral("violet"));
        b->setBlurLevel(2);
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->blurStrength(), 12);
        QCOMPARE(b->blurLevel(), 2);
        b->setBlurLevel(0);
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->blurStrength(), 4);
        const QStringList c = calls();
        QCOMPARE(c.mid(1),
                 (QStringList{QStringLiteral("blur off"), QStringLiteral("blur on"), QStringLiteral("accent violet"),
                              QStringLiteral("blur-strength 12"), QStringLiteral("blur-strength 4")}));
    }

    void onlyThreeBlurValuesReachTheCli()
    {
        auto b = make();
        for (const int level : {-1, 3, 15, 100}) {
            b->setBlurLevel(level);
        }
        QVERIFY(!b->busy());
        QCOMPARE(calls().size(), 1); // so o status do refresh
        for (const int level : {0, 1, 2, 0}) {
            b->setBlurLevel(level);
            QVERIFY(waitIdle(*b));
            b->keep();
        }
        for (const QString &call : calls()) {
            if (call.startsWith(QLatin1String("blur-strength "))) {
                const QString value = call.mid(14);
                QVERIFY2(value == QLatin1String("4") || value == QLatin1String("8") || value == QLatin1String("12"), qPrintable(call));
            }
        }
    }

    void unknownAccentIsIgnored()
    {
        auto b = make();
        b->setAccent(QStringLiteral("roxo"));
        b->setAccent(QStringLiteral("blue; rm -rf /"));
        QVERIFY(!b->busy());
        QCOMPARE(calls().size(), 1);
    }

    void blurLevelIsIgnoredWithGlassOff()
    {
        writeState(QStringLiteral("dark"), QStringLiteral("off"));
        auto b = make();
        b->setBlurLevel(2);
        QVERIFY(!b->busy());
        QCOMPARE(calls().size(), 1);
    }

    void sameValueIsNoOp()
    {
        auto b = make();
        b->setDark(true);
        b->setGlass(true);
        b->setAccent(QStringLiteral("blue"));
        b->setBlurLevel(1);
        QVERIFY(!b->busy());
        QVERIFY(!b->undoAvailable());
        QCOMPARE(calls().size(), 1);
    }

    void noThreeDBlocksGlass()
    {
        writeState(QStringLiteral("dark"), QStringLiteral("off"), QStringLiteral("blue"), 8, true);
        auto b = make();
        QVERIFY(b->glassBlocked());
        b->setGlass(true);
        b->setBlurLevel(2);
        QVERIFY(!b->busy());
        QVERIFY(!b->glass());
        QCOMPARE(calls().size(), 1);
        // Tema e destaque continuam livres.
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->dark());
    }

    void autoFlagWithGlassOnIsNotBlocked()
    {
        // O usuario religou o vidro depois da deteccao: a chave fica no arquivo, mas nao bloqueia.
        writeState(QStringLiteral("dark"), QStringLiteral("on"), QStringLiteral("blue"), 8, true);
        auto b = make();
        QVERIFY(!b->glassBlocked());
        b->setGlass(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->glassBlocked()); // desligar por escolha nao prende o interruptor
        b->setGlass(true);
        QVERIFY(waitIdle(*b));
        QVERIFY(b->glass());
    }

    void revertRestoresAllFourFields()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        b->setAccent(QStringLiteral("orange"));
        QVERIFY(waitIdle(*b));
        b->setBlurLevel(2);
        QVERIFY(waitIdle(*b));
        b->setGlass(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(b->undoAvailable());
        b->revert();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->dark());
        QVERIFY(b->glass());
        QCOMPARE(b->accent(), QStringLiteral("blue"));
        QCOMPARE(b->blurStrength(), 8);
        QVERIFY(!b->undoAvailable());
        // Estado real do duble (e nao so o do motor).
        QFile f(confPath());
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QString conf = QString::fromUtf8(f.readAll());
        QVERIFY(conf.contains(QStringLiteral("THEME=dark")));
        QVERIFY(conf.contains(QStringLiteral("BLUR=on")));
        QVERIFY(conf.contains(QStringLiteral("ACCENT=blue")));
        QVERIFY(conf.contains(QStringLiteral("BLUR_STRENGTH=8")));
    }

    void keepConfirmsAndClosesWindow()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        b->keep();
        QVERIFY(!b->undoAvailable());
        b->revert(); // sem janela, nao faz nada
        QVERIFY(!b->busy());
        QVERIFY(!b->dark());
        QCOMPARE(calls().last(), QStringLiteral("light"));
    }

    void windowExpiresWithoutChoiceAndReverts()
    {
        // Relogio acelerado: a janela de 10 s do KCM vira 300 ms aqui (mesmo caminho do codigo).
        auto b = make(300);
        QSignalSpy undoSpy(b.get(), &AppearanceBackend::undoChanged);
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(b->undoAvailable());
        QVERIFY(!b->dark());
        QVERIFY(QTest::qWaitFor([&b] { return !b->undoAvailable() && !b->busy(); }, kTimeoutMs));
        QVERIFY(b->dark()); // reverteu sozinho
        QCOMPARE(calls().mid(1), (QStringList{QStringLiteral("light"), QStringLiteral("dark")}));
        QVERIFY(undoSpy.count() >= 2);
    }

    void defaultWindowIsTenSeconds()
    {
        QCOMPARE(AppearanceBackend::kUndoTimeoutMs, 10000);
        auto b = make(AppearanceBackend::kUndoTimeoutMs);
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->undoSecondsLeft(), 10);
        b->keep();
    }

    void sequenceRestartsWindowAndRevertsToFirstState()
    {
        auto b = make(1500);
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QTest::qWait(1000);
        b->setAccent(QStringLiteral("green")); // reinicia a contagem de 1500 ms
        QVERIFY(waitIdle(*b));
        QTest::qWait(1000); // 2 s desde a primeira: sem o reinicio ja teria revertido
        QVERIFY(b->undoAvailable());
        QVERIFY(!b->dark());
        QVERIFY(QTest::qWaitFor([&b] { return !b->undoAvailable() && !b->busy(); }, kTimeoutMs));
        QVERIFY(b->dark());
        QCOMPARE(b->accent(), QStringLiteral("blue"));
    }

    void rapidChangesAreSerializedDroppingIntermediates()
    {
        auto b = make();
        qputenv("FAKE_SLOW", "0.3");
        b->setAccent(QStringLiteral("violet")); // roda
        b->setAccent(QStringLiteral("pink"));   // intermediarias: descartadas
        b->setAccent(QStringLiteral("orange"));
        b->setDark(false);
        b->setAccent(QStringLiteral("green"));
        b->setBlurLevel(2);
        b->setBlurLevel(0);
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->dark());
        QCOMPARE(b->accent(), QStringLiteral("green"));
        QCOMPARE(b->blurStrength(), 4);
        QCOMPARE(calls().mid(1),
                 (QStringList{QStringLiteral("accent violet"), QStringLiteral("light"), QStringLiteral("accent green"),
                              QStringLiteral("blur-strength 4")}));
        // Reverter volta ao estado de antes da primeira mudanca da sequencia.
        qunsetenv("FAKE_SLOW");
        b->revert();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->dark());
        QCOMPARE(b->accent(), QStringLiteral("blue"));
        QCOMPARE(b->blurStrength(), 8);
    }

    void pendingBackToCurrentStateRunsNothingExtra()
    {
        auto b = make();
        qputenv("FAKE_SLOW", "0.2");
        b->setAccent(QStringLiteral("violet"));
        b->setAccent(QStringLiteral("pink"));
        b->setAccent(QStringLiteral("violet")); // igual ao que ja esta rodando
        QVERIFY(waitIdle(*b));
        QCOMPARE(calls().mid(1), QStringList{QStringLiteral("accent violet")});
    }

    void failedChangeKeepsStateAndReportsError()
    {
        auto b = make();
        qputenv("FAKE_FAIL", "1");
        QSignalSpy stateSpy(b.get(), &AppearanceBackend::stateChanged);
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(b->dark());
        QVERIFY(!b->undoAvailable()); // nada mudou: nao ha o que reverter
        QCOMPARE(b->error(), QStringLiteral("cli-failed"));
        QVERIFY(b->errorDetail().contains(QStringLiteral("falha simulada")));
        QVERIFY(stateSpy.count() >= 1); // a interface volta ao valor real
        b->clearError();
        QVERIFY(b->error().isEmpty());
    }

    void failureInSecondChangeKeepsWindow()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        qputenv("FAKE_FAIL", "1");
        b->setAccent(QStringLiteral("pink"));
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->error(), QStringLiteral("cli-failed"));
        QVERIFY(b->undoAvailable()); // o tema claro ainda esta em teste
        QVERIFY(!b->dark());
        qunsetenv("FAKE_FAIL");
        b->revert();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->dark());
    }

    void partialFailureResyncsAndKeepsWindow()
    {
        auto b = make();
        qputenv("FAKE_SLOW", "0.2");
        b->setAccent(QStringLiteral("violet")); // chamada 2: aplica
        b->setDark(false);                      // juntadas na fila: "light" (3) aplica, "accent green" (4) falha
        b->setAccent(QStringLiteral("green"));
        qputenv("FAKE_FAIL_AFTER", "3");
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->error(), QStringLiteral("cli-failed"));
        // O motor releu o estado real: o tema claro e o violeta foram aplicados.
        QVERIFY(!b->dark());
        QCOMPARE(b->accent(), QStringLiteral("violet"));
        QVERIFY(b->undoAvailable());
        qunsetenv("FAKE_FAIL_AFTER");
        qunsetenv("FAKE_SLOW");
        b->revert();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->dark());
        QCOMPARE(b->accent(), QStringLiteral("blue"));
        QVERIFY(!b->undoAvailable());
    }

    void revertRestoresExactPreviousStrengthEvenOffTheMarks()
    {
        // Valor escrito a mao (5): o Reverter devolve exatamente ele, e so a barra limita o que o KCM oferece.
        writeState(QStringLiteral("dark"), QStringLiteral("on"), QStringLiteral("blue"), 5);
        auto b = make();
        b->setBlurLevel(2);
        QVERIFY(waitIdle(*b));
        b->revert();
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->blurStrength(), 5);
        QCOMPARE(calls().mid(1), (QStringList{QStringLiteral("blur-strength 12"), QStringLiteral("blur-strength 5")}));
    }

    void hungCliTimesOutAndResyncs()
    {
        auto b = make();
        b->setCliTimeoutMs(300);
        qputenv("FAKE_SLOW", "3");
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->error(), QStringLiteral("cli-timeout"));
        // Estado real relido (o CLI morto nao gravou nada) e janela fechada: nada a reverter.
        QVERIFY(b->dark());
        QVERIFY(!b->undoAvailable());
    }

    void closingDuringWindowReverts()
    {
        auto b = make();
        b->setDark(false);
        b->setAccent(QStringLiteral("pink"));
        QVERIFY(waitIdle(*b));
        QVERIFY(b->undoAvailable());
        b.reset(); // pagina fechada sem Manter nem Reverter
        QFile f(confPath());
        QVERIFY(f.open(QIODevice::ReadOnly));
        const QString conf = QString::fromUtf8(f.readAll());
        QVERIFY(conf.contains(QStringLiteral("THEME=dark")));
        QVERIFY(conf.contains(QStringLiteral("ACCENT=blue")));
    }

    void closingAfterKeepKeepsChanges()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        b->keep();
        b.reset();
        QFile f(confPath());
        QVERIFY(f.open(QIODevice::ReadOnly));
        QVERIFY(QString::fromUtf8(f.readAll()).contains(QStringLiteral("THEME=light")));
    }

    void missingCliReportsError()
    {
        AppearanceBackend b(QStringLiteral("/nao/existe/danos-appearance"));
        b.setTokensPath(QStringLiteral(TOKENS_JSON));
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(!b.loaded());
        QCOMPARE(b.error(), QStringLiteral("cli-missing"));
        QCOMPARE(b.errorDetail(), QStringLiteral("/nao/existe/danos-appearance"));
    }

    void unreadableStatusReportsError()
    {
        qputenv("FAKE_BAD_STATUS", "1");
        AppearanceBackend b(fake());
        b.setTokensPath(QStringLiteral(TOKENS_JSON));
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(!b.loaded());
        QCOMPARE(b.error(), QStringLiteral("bad-status"));
    }

    void newActionClearsPreviousError()
    {
        auto b = make();
        qputenv("FAKE_FAIL", "1");
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(!b->error().isEmpty());
        qunsetenv("FAKE_FAIL");
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        QVERIFY(b->error().isEmpty());
        QVERIFY(!b->dark());
    }

    void keepAndRevertWhileBusyAreIgnored()
    {
        auto b = make();
        qputenv("FAKE_SLOW", "0.2");
        b->setDark(false);
        b->keep();
        b->revert();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->undoAvailable());
        QVERIFY(!b->dark());
        QCOMPARE(calls().mid(1), QStringList{QStringLiteral("light")});
    }

    void failedRevertResyncsWithRealState()
    {
        auto b = make();
        b->setDark(false);
        QVERIFY(waitIdle(*b));
        qputenv("FAKE_FAIL", "1");
        b->revert();
        QVERIFY(waitIdle(*b));
        QCOMPARE(b->error(), QStringLiteral("cli-failed"));
        QVERIFY(!b->undoAvailable());
        // O motor releu o estado (status) depois da falha, pois o Reverter pode ter ficado pela metade.
        QVERIFY(calls().count(QStringLiteral("status --json")) >= 2);
        qunsetenv("FAKE_FAIL");
        b->refresh();
        QVERIFY(waitIdle(*b));
        QVERIFY(b->loaded());
        QVERIFY(!b->dark());
    }
};

QTEST_GUILESS_MAIN(TestAppearanceBackend)
#include "tst_appearancebackend.moc"
