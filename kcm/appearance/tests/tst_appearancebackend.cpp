// SPDX-License-Identifier: MIT
// Testes do motor do KCM contra um dublê do `danos-appearance` (sem Plasma).
#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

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

    QStringList calls() const
    {
        QFile f(m_dir.filePath(QStringLiteral("calls")));
        if (!f.open(QIODevice::ReadOnly)) {
            return {};
        }
        return QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    }

    void writeState(const QString &theme, const QString &blur)
    {
        QFile f(m_dir.filePath(QStringLiteral("state")));
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(QStringLiteral("THEME=%1\nBLUR=%2\n").arg(theme, blur).toUtf8());
    }

    bool waitIdle(AppearanceBackend &b) { return QTest::qWaitFor([&b] { return !b.busy(); }, kTimeoutMs); }

private Q_SLOTS:
    void init()
    {
        QVERIFY(m_dir.isValid());
        QFile::remove(m_dir.filePath(QStringLiteral("calls")));
        QFile::remove(m_dir.filePath(QStringLiteral("state")));
        qputenv("FAKE_DIR", m_dir.path().toUtf8());
        qunsetenv("FAKE_FAIL");
        qunsetenv("FAKE_BAD_STATUS");
    }

    void parseStatus_data()
    {
        QTest::addColumn<QString>("output");
        QTest::addColumn<bool>("ok");
        QTest::addColumn<bool>("dark");
        QTest::addColumn<bool>("glass");
        QTest::newRow("escuro e vidro") << "Tema: dark\nVidro fosco: on\n" << true << true << true;
        QTest::newRow("claro sem vidro") << "Tema: light\nVidro fosco: off\n" << true << false << false;
        QTest::newRow("aviso extra") << "Tema: light\nVidro fosco: off\nVidro fosco desligado automaticamente\n" << true << false << false;
        QTest::newRow("sem vidro") << "Tema: dark\n" << false << true << true;
        QTest::newRow("valor invalido") << "Tema: roxo\nVidro fosco: on\n" << false << true << true;
        QTest::newRow("vazio") << "" << false << true << true;
    }

    void parseStatus()
    {
        QFETCH(QString, output);
        QFETCH(bool, ok);
        QFETCH(bool, dark);
        QFETCH(bool, glass);
        AppearanceBackend::State state;
        QCOMPARE(AppearanceBackend::parseStatus(output, state), ok);
        if (ok) {
            QCOMPARE(state.dark, dark);
            QCOMPARE(state.glass, glass);
        }
    }

    void refreshReadsState()
    {
        writeState(QStringLiteral("light"), QStringLiteral("off"));
        AppearanceBackend b(fake());
        QVERIFY(!b.loaded());
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(b.loaded());
        QVERIFY(!b.dark());
        QVERIFY(!b.glass());
        QVERIFY(!b.undoAvailable());
        QCOMPARE(calls(), QStringList{QStringLiteral("status")});
    }

    void setDarkCallsCliAndOpensUndo()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        QVERIFY(b.busy());
        QVERIFY(waitIdle(b));
        QVERIFY(!b.dark());
        QVERIFY(b.undoAvailable());
        QVERIFY(b.undoSecondsLeft() > 0);
        QCOMPARE(calls(), QStringList{QStringLiteral("light")});
    }

    void setGlassCallsCli()
    {
        AppearanceBackend b(fake());
        b.setGlass(false);
        QVERIFY(waitIdle(b));
        QVERIFY(!b.glass());
        QCOMPARE(calls(), QStringList{QStringLiteral("blur off")});
    }

    void sameValueIsNoOp()
    {
        AppearanceBackend b(fake());
        b.setDark(true);
        b.setGlass(true);
        QVERIFY(!b.busy());
        QVERIFY(!b.undoAvailable());
        QVERIFY(calls().isEmpty());
    }

    void undoRestoresPreviousState()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        QVERIFY(waitIdle(b));
        b.undo();
        QVERIFY(waitIdle(b));
        QVERIFY(b.dark());
        QVERIFY(!b.undoAvailable());
        QCOMPARE(calls(), (QStringList{QStringLiteral("light"), QStringLiteral("dark")}));
    }

    void undoAfterTwoChangesRestoresOriginal()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        QVERIFY(waitIdle(b));
        b.setGlass(false);
        QVERIFY(waitIdle(b));
        QVERIFY(b.undoAvailable());
        b.undo();
        QVERIFY(waitIdle(b));
        QVERIFY(b.dark());
        QVERIFY(b.glass());
        QVERIFY(!b.undoAvailable());
        // Os dois comandos do Desfazer: tema e vidro.
        QCOMPARE(calls(),
                 (QStringList{QStringLiteral("light"), QStringLiteral("blur off"), QStringLiteral("dark"), QStringLiteral("blur on")}));
    }

    void undoWindowExpires()
    {
        AppearanceBackend b(fake(), 50);
        b.setDark(false);
        QVERIFY(waitIdle(b));
        QVERIFY(b.undoAvailable());
        QVERIFY(QTest::qWaitFor([&b] { return !b.undoAvailable(); }, kTimeoutMs));
        b.undo(); // sem janela aberta, nao faz nada
        QVERIFY(!b.busy());
        QVERIFY(!b.dark());
        QCOMPARE(calls(), QStringList{QStringLiteral("light")});
    }

    void failedChangeKeepsStateAndReportsError()
    {
        AppearanceBackend b(fake());
        qputenv("FAKE_FAIL", "1");
        QSignalSpy stateSpy(&b, &AppearanceBackend::stateChanged);
        b.setDark(false);
        QVERIFY(waitIdle(b));
        QVERIFY(b.dark());
        QVERIFY(!b.undoAvailable());
        QCOMPARE(b.error(), QStringLiteral("cli-failed"));
        QVERIFY(b.errorDetail().contains(QStringLiteral("falha simulada")));
        QVERIFY(stateSpy.count() >= 1); // a interface volta ao valor real
        b.clearError();
        QVERIFY(b.error().isEmpty());
    }

    void missingCliReportsError()
    {
        AppearanceBackend b(QStringLiteral("/nao/existe/danos-appearance"));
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
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(!b.loaded());
        QCOMPARE(b.error(), QStringLiteral("bad-status"));
    }

    void newActionClearsPreviousError()
    {
        AppearanceBackend b(fake());
        qputenv("FAKE_FAIL", "1");
        b.setDark(false);
        QVERIFY(waitIdle(b));
        QVERIFY(!b.error().isEmpty());
        qunsetenv("FAKE_FAIL");
        b.setDark(false);
        QVERIFY(waitIdle(b));
        QVERIFY(b.error().isEmpty());
        QVERIFY(!b.dark());
    }

    void actionsWhileBusyAreIgnored()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        b.setGlass(false); // o CLI ainda esta rodando: ignorado
        b.undo();
        QVERIFY(waitIdle(b));
        QVERIFY(!b.dark());
        QVERIFY(b.glass());
        QCOMPARE(calls(), QStringList{QStringLiteral("light")});
    }

    void failedUndoResyncsWithRealState()
    {
        AppearanceBackend b(fake());
        b.setDark(false);
        QVERIFY(waitIdle(b));
        qputenv("FAKE_FAIL", "1");
        b.undo();
        QVERIFY(waitIdle(b));
        QCOMPARE(b.error(), QStringLiteral("cli-failed"));
        QVERIFY(!b.undoAvailable());
        // O motor releu o estado (status) depois da falha, pois o Desfazer pode ter ficado pela metade.
        QVERIFY(calls().contains(QStringLiteral("status")));
        // Com o CLI de volta, o refresh le o estado real.
        qunsetenv("FAKE_FAIL");
        b.refresh();
        QVERIFY(waitIdle(b));
        QVERIFY(b.loaded());
        QVERIFY(!b.dark());
    }
};

QTEST_GUILESS_MAIN(TestAppearanceBackend)
#include "tst_appearancebackend.moc"
