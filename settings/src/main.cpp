// SPDX-License-Identifier: MIT
// Prototipo do shell das Configuracoes (CF21, #148).
//   danos-settings-spike [--module ID|CAMINHO] [--extra ID|CAMINHO]
//   danos-settings-spike --probe ID|CAMINHO [--exercise]
// Com --probe, abre a janela, mede, imprime uma linha `SPIKE_RESULT {json}` e sai.
#include <KQuickConfigModule>

#include <QCoreApplication>
#include <cstdio>
#include <memory>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFont>
#include <QPalette>
#include <QProcess>
#include <QQmlExpression>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTimer>
#include <QVariant>
#include <functional>

#include "modulehost.h"

#ifndef DANOS_SETTINGS_APP_NAME
#define DANOS_SETTINGS_APP_NAME "Configuracoes do DanOS"
#endif

// Espera da sonda entre a janela vazia e a abertura do modulo (separa as duas medidas).
static constexpr int kSettleMs = 500;
static QElapsedTimer g_clock;
static QStringList g_messages;
static int g_qmlErrors = 0;
static int g_warnings = 0;

static void messageHandler(QtMsgType type, const QMessageLogContext &, const QString &msg)
{
    if (type == QtDebugMsg || type == QtInfoMsg) {
        return;
    }
    ++g_warnings;
    if (msg.contains(QLatin1String(".qml")) || msg.contains(QLatin1String("qrc:")) || msg.contains(QLatin1String("TypeError"))
        || msg.contains(QLatin1String("ReferenceError"))) {
        ++g_qmlErrors;
    }
    if (g_messages.size() < 15) {
        g_messages << msg.left(300);
    }
}

static qint64 kbFromProc(const char *key)
{
    QFile f(QStringLiteral("/proc/self/status"));
    if (!f.open(QIODevice::ReadOnly)) {
        return -1;
    }
    for (const QByteArray &line : f.readAll().split('\n')) {
        if (line.startsWith(key)) {
            return line.mid(int(qstrlen(key)) + 1).trimmed().split(' ').first().toLongLong();
        }
    }
    return -1;
}

static bool waitFor(const std::function<bool()> &cond, int ms)
{
    QEventLoop loop;
    QTimer poll;
    QTimer limit;
    limit.setSingleShot(true);
    QObject::connect(&poll, &QTimer::timeout, &loop, [&] {
        if (cond()) {
            loop.quit();
        }
    });
    QObject::connect(&limit, &QTimer::timeout, &loop, &QEventLoop::quit);
    poll.start(20);
    limit.start(ms);
    loop.exec();
    return cond();
}

static QString cliStatus()
{
    QProcess p;
    p.start(QStringLiteral("danos-appearance"), {QStringLiteral("status")});
    p.waitForFinished(5000);
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
}

// Botoes Aplicar, Restaurar e Padroes, como o host (systemsettings) os aciona.
static QJsonObject exerciseButtons(ModuleHost &h)
{
    QJsonObject o;
    KQuickConfigModule *m = h.module();
    o["kind"] = "buttons";
    o["start_needsSave"] = m->needsSave();
    QMetaObject::invokeMethod(m, "edit");
    o["edit_needsSave"] = m->needsSave();
    const int edited = m->property("value").toInt();
    h.apply();
    o["apply_needsSave"] = m->needsSave();
    o["apply_saved_equals_edited"] = (m->property("saved").toInt() == edited);
    QMetaObject::invokeMethod(m, "edit");
    h.reset();
    o["reset_needsSave"] = m->needsSave();
    o["reset_value_back_to_saved"] = (m->property("value").toInt() == m->property("saved").toInt());
    h.restoreDefaults();
    o["defaults_representsDefaults"] = m->representsDefaults();
    o["defaults_needsSave"] = m->needsSave();
    return o;
}

// Aparencia: nao tem Aplicar (muda na hora). Confere o efeito pelo CLI e o Desfazer.
static QJsonObject exerciseAppearance(ModuleHost &h)
{
    QJsonObject o;
    KQuickConfigModule *m = h.module();
    auto *backend = m->property("backend").value<QObject *>();
    o["kind"] = "appearance";
    if (!backend) {
        o["error"] = "no-backend";
        return o;
    }
    auto settled = [&] {
        return backend->property("loaded").toBool() && !backend->property("busy").toBool();
    };
    waitFor(settled, 5000);
    const bool dark = backend->property("dark").toBool();
    o["status_before"] = cliStatus();
    QMetaObject::invokeMethod(backend, "setDark", Q_ARG(bool, !dark));
    waitFor([&] { return backend->property("busy").toBool() || backend->property("dark").toBool() != dark; }, 2000);
    waitFor(settled, 5000);
    o["status_after_change"] = cliStatus();
    o["undo_available"] = backend->property("undoAvailable").toBool();
    QMetaObject::invokeMethod(backend, "undo");
    waitFor(settled, 5000);
    o["status_after_undo"] = cliStatus();
    o["needsSave_after"] = m->needsSave();
    return o;
}

static QJsonObject inherited(ModuleHost &h)
{
    QJsonObject o;
    QQuickItem *ui = h.mainUi();
    if (!ui) {
        return o;
    }
    o["app_font"] = QGuiApplication::font().family();
    o["page_font"] = ui->property("font").value<QFont>().family();
    o["palette_window_equals_app"] = (ui->property("palette").value<QPalette>().window().color() == QGuiApplication::palette().window().color());
    // Texto traduzido: o dominio kcm_danos_appearance precisa achar o catalogo do idioma.
    QQmlExpression expr(qmlContext(ui), ui, QStringLiteral("i18nd(\"kcm_danos_appearance\", \"Light\")"));
    const QVariant tr = expr.evaluate();
    o["translated_light"] = expr.hasError() ? QStringLiteral("erro: ") + expr.error().description() : tr.toString();
    return o;
}

int main(int argc, char **argv)
{
    g_clock.start();
    qInstallMessageHandler(messageHandler);
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("danos-settings-spike"));

    QString probe;
    QString module = QStringLiteral("kcm_danos_appearance");
    QString extra;
    bool exercise = false;
    const QStringList args = app.arguments();
    for (int i = 1; i < args.size(); ++i) {
        if (args[i] == QLatin1String("--probe") && i + 1 < args.size()) {
            probe = args[++i];
        } else if (args[i] == QLatin1String("--module") && i + 1 < args.size()) {
            module = args[++i];
        } else if (args[i] == QLatin1String("--extra") && i + 1 < args.size()) {
            extra = args[++i];
        } else if (args[i] == QLatin1String("--exercise")) {
            exercise = true;
        }
    }

    QQmlApplicationEngine engine;
    ModuleHost host(&engine);
    const QString appName = QString::fromUtf8(DANOS_SETTINGS_APP_NAME);
    engine.rootContext()->setContextProperty(QStringLiteral("host"), &host);
    engine.rootContext()->setContextProperty(QStringLiteral("appName"), appName);
    QVariantList sidebar;
    auto item = [](const QString &title, const QString &id) {
        return QVariantMap{{QStringLiteral("title"), title}, {QStringLiteral("module"), id}};
    };
    sidebar << item(QStringLiteral("Aparência"), QStringLiteral("kcm_danos_appearance"))
            << item(QStringLiteral("Sonda de botões"), QStringLiteral("kcm_danos_spike_probe"))
            << item(QStringLiteral("Módulo extra"), extra);
    engine.setInitialProperties({{QStringLiteral("sidebar"), sidebar}});

    qint64 tWindow = -1;   // janela pronta, sem pagina
    qint64 tOpen = -1;     // inicio da abertura do modulo
    qint64 tPageShown = -1; // pagina empilhada
    qint64 tFrame = -1;    // primeira imagem com a pagina
    qint64 rssBase = -1;
    bool done = false;
    QObject::connect(&host, &ModuleHost::pageShown, &app, [&] {
        tPageShown = g_clock.elapsed();
    });

    auto emitResult = [&](bool loaded) {
        if (done) {
            return;
        }
        done = true;
        QJsonObject r;
        r["module"] = probe;
        r["loaded"] = loaded;
        r["error"] = host.error();
        r["buttons"] = host.module() ? int(host.module()->buttons()) : -1;
        r["time_window_ms"] = tWindow;
        r["time_page_ready_ms"] = tPageShown;
        r["time_first_frame_ms"] = tFrame;
        r["open_to_frame_ms"] = (tFrame >= 0 && tOpen >= 0) ? tFrame - tOpen : -1;
        // Inicio do processo ate a primeira imagem com a pagina, sem a espera da sonda.
        r["estimated_first_frame_ms"] = (tFrame >= 0 && tOpen >= 0) ? tWindow + (tFrame - tOpen) : -1;
        r["rss_before_page_kib"] = rssBase;
        r["rss_kib"] = kbFromProc("VmRSS:");
        r["rss_peak_kib"] = kbFromProc("VmHWM:");
        r["qml_errors"] = g_qmlErrors;
        r["warnings"] = g_warnings;
        r["messages"] = QJsonArray::fromStringList(g_messages);
        r["platform"] = QGuiApplication::platformName();
        if (loaded) {
            r["inherited"] = inherited(host);
            if (exercise) {
                r["exercise"] = host.module()->property("backend").isValid() ? exerciseAppearance(host) : exerciseButtons(host);
            }
        }
        std::printf("SPIKE_RESULT %s\n", QJsonDocument(r).toJson(QJsonDocument::Compact).constData());
        std::fflush(stdout);
        QCoreApplication::exit(0);
    };

    if (!probe.isEmpty()) {
        QObject::connect(&engine, &QQmlApplicationEngine::objectCreated, &app, [&](QObject *obj, const QUrl &) {
            auto *win = qobject_cast<QQuickWindow *>(obj);
            if (!win) {
                // Fila: objectCreated pode vir antes de app.exec(), quando exit() nao vale.
                QTimer::singleShot(0, &app, [&] { emitResult(false); });
                return;
            }
            tWindow = g_clock.elapsed();
            // Primeira imagem depois de empilhar a pagina.
            QObject::connect(win, &QQuickWindow::frameSwapped, &app, [&] {
                if (tPageShown < 0 || tFrame >= 0) {
                    return;
                }
                tFrame = g_clock.elapsed();
                // Deixa a animacao de entrada da pagina acabar antes de medir a memoria.
                QTimer::singleShot(1500, &app, [&] { emitResult(true); });
            });
            // Abre o modulo ja dentro do laco de eventos, com a janela vazia desenhada.
            QTimer::singleShot(kSettleMs, &app, [&, win] {
                rssBase = kbFromProc("VmRSS:");
                tOpen = g_clock.elapsed();
                QMetaObject::invokeMethod(win, "openModule", Q_ARG(QVariant, probe));
                if (!host.mainUi()) {
                    emitResult(false);
                    return;
                }
                win->update();
            });
            // Plano B: sem imagem em 20 s, registra o que houver.
            QTimer::singleShot(20000, &app, [&] {
                emitResult(host.mainUi() != nullptr);
            });
        });
    }

    engine.loadFromModule(QStringLiteral("Danos.SettingsSpike"), QStringLiteral("Main"));
    return app.exec();
}