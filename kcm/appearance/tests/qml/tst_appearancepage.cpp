// SPDX-License-Identifier: MIT
// Teste QML da pagina de Aparencia (offscreen, sem Plasma): roda a pagina real contra o
// motor real e o duble do CLI. O QML so ve o `host`, que prepara o duble e le as chamadas.
#include <KLocalizedContext>
#include <QFile>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>
#include <QtQuickTest>

#include <memory>

#include "appearancebackend.h"

namespace
{
// Estilo Basic: nao depende do tema do Plasma nem de um estilo instalado no runner.
[[maybe_unused]] const bool kStyleSet = [] {
    qputenv("QT_QUICK_CONTROLS_STYLE", "Basic");
    return true;
}();
} // namespace

class Host : public QObject
{
    Q_OBJECT

public:
    // Novo diretorio do duble e estado inicial padrao para cada teste.
    Q_INVOKABLE void reset()
    {
        qDeleteAll(m_backends);
        m_backends.clear();
        m_dir = std::make_unique<QTemporaryDir>();
        qputenv("FAKE_DIR", m_dir->path().toUtf8());
        qunsetenv("FAKE_FAIL");
        qunsetenv("FAKE_BAD_STATUS");
        qunsetenv("FAKE_SLOW");
    }

    Q_INVOKABLE void writeConf(const QString &text)
    {
        QFile f(confPath());
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            f.write(text.toUtf8());
        }
    }

    Q_INVOKABLE void setEnv(const QString &name, const QString &value) { qputenv(name.toUtf8().constData(), value.toUtf8()); }

    // Janela padrao do KCM (a mesma constante que o plugin usa).
    Q_INVOKABLE int defaultUndoMs() const { return AppearanceBackend::kUndoTimeoutMs; }

    Q_INVOKABLE QStringList calls() const
    {
        QFile f(m_dir->filePath(QStringLiteral("calls")));
        if (!f.open(QIODevice::ReadOnly)) {
            return {};
        }
        return QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    }

    // Motor de verdade, apontado para o duble; a janela de Manter/Reverter dura `undoMs`.
    Q_INVOKABLE QObject *makeBackend(int undoMs)
    {
        auto *backend = new AppearanceBackend(QStringLiteral(FAKE_CLI), undoMs, this);
        backend->setConfigPath(confPath());
        backend->setTokensPath(QStringLiteral(TOKENS_JSON));
        m_backends.append(backend);
        backend->refresh();
        return backend;
    }

private:
    QString confPath() const { return m_dir->filePath(QStringLiteral("appearance.conf")); }

    std::unique_ptr<QTemporaryDir> m_dir;
    QList<AppearanceBackend *> m_backends;
};

class Setup : public QObject
{
    Q_OBJECT

public Q_SLOTS:
    void qmlEngineAvailable(QQmlEngine *engine)
    {
        // i18nd e i18ndp, como no KCM.
        engine->rootContext()->setContextObject(new KLocalizedContext(engine));
        engine->rootContext()->setContextProperty(QStringLiteral("host"), &m_host);
    }

private:
    Host m_host;
};

QUICK_TEST_MAIN_WITH_SETUP(appearancepage, Setup)

#include "tst_appearancepage.moc"