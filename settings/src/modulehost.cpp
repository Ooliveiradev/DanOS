// SPDX-License-Identifier: MIT
#include "modulehost.h"

#include <KPluginMetaData>
#include <KQuickConfigModule>
#include <KQuickConfigModuleLoader>

#include <QDir>
#include <QFileInfo>
#include <QQmlEngine>

ModuleHost::ModuleHost(QQmlEngine *engine, QObject *parent)
    : QObject(parent)
    // O motor e do app. Um shared_ptr sem dono deixa o KCMUtils usar o mesmo motor.
    , m_engine(engine, [](QQmlEngine *) {})
{
}

ModuleHost::~ModuleHost()
{
    close();
}

KPluginMetaData ModuleHost::findMetaData(const QString &idOrPath)
{
    // Caminho so se for absoluto: um id como "kcm_x" nunca vira um arquivo da pasta atual.
    if (QDir::isAbsolutePath(idOrPath) && QFileInfo::exists(idOrPath)) {
        return KPluginMetaData(idOrPath);
    }
    KPluginMetaData meta = KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings"), idOrPath);
    if (!meta.isValid()) {
        meta = KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings_qwidgets"), idOrPath);
    }
    if (!meta.isValid()) {
        // Alguns modulos do KDE moram direto em plasma/kcms, fora das duas pastas do systemsettings (o kcm_energyinfo,
        // do kinfocenter). Por ultimo, para um id nunca cair num modulo de outro lugar se existir no systemsettings.
        meta = KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms"), idOrPath);
    }
    return meta;
}

bool ModuleHost::open(const QString &idOrPath)
{
    close();
    m_notQml = false;

    const KPluginMetaData meta = findMetaData(idOrPath);
    if (!meta.isValid()) {
        setError(QStringLiteral("not-found: %1").arg(idOrPath));
        return false;
    }

    const auto result = KQuickConfigModuleLoader::loadModule(meta, this, {}, m_engine);
    if (!result.plugin) {
        // Um plugin QtWidgets (KCModule) nao e KQuickConfigModule: a fabrica nao cria o objeto.
        static const char *const reasons[] = {"ok", "invalid-plugin", "invalid-factory", "not-a-qml-kcm"};
        const int reason = int(result.errorReason);
        m_notQml = (reason == 3); // "not-a-qml-kcm" na lista acima: modulo QtWidgets, que o app nao hospeda
        const QString text = result.errorString.isEmpty() ? result.errorText : result.errorString;
        setError(QStringLiteral("load-failed (%1)%2")
                     .arg(QLatin1String(reason >= 0 && reason < 4 ? reasons[reason] : "unknown"),
                          text.isEmpty() ? QString() : QStringLiteral(": ") + text));
        return false;
    }
    m_module = result.plugin;
    connect(m_module, &KAbstractConfigModule::needsSaveChanged, this, &ModuleHost::stateChanged);
    connect(m_module, &KAbstractConfigModule::representsDefaultsChanged, this, &ModuleHost::stateChanged);
    connect(m_module, &KAbstractConfigModule::buttonsChanged, this, &ModuleHost::stateChanged);
    connect(m_module, &KQuickConfigModule::pagePushed, this, [this](QQuickItem *page) {
        Q_EMIT subPagePushed(page);
        Q_EMIT subPagesChanged();
    });
    connect(m_module, &KQuickConfigModule::pageRemoved, this, [this] {
        Q_EMIT subPageRemoved();
        Q_EMIT subPagesChanged();
    });

    // mainUi() cria a pagina QML; se falhar, errorString() diz por que.
    if (!m_module->mainUi()) {
        // Nao deixa um modulo sem pagina carregado: botoes e estado do host seguiriam nele.
        const QString why = m_module->errorString();
        close();
        setError(QStringLiteral("no-main-ui: %1").arg(why));
        return false;
    }
    // O host chama load() depois do mainUi(), como o KCModuleQml do KCMUtils (systemsettings, kcmshell6):
    // o KQuickConfigModule nao carrega no construtor (o kcm_kscreen so cria o modelo das saidas em load();
    // sem a chamada a pagina Tela abria vazia na sessao real), e ha modulos que usam engine() em load()
    // (kcm_fonts), que so existe depois do mainUi().
    m_module->load();
    setError(QString());
    Q_EMIT moduleChanged();
    Q_EMIT stateChanged();
    return true;
}

void ModuleHost::close()
{
    if (!m_module) {
        return;
    }
    // A pagina morre com o modulo; o QML solta o mainUi ao receber moduleChanged.
    QObject *old = m_module;
    m_module = nullptr;
    Q_EMIT moduleChanged();
    Q_EMIT subPagesChanged();
    delete old;
}

void ModuleHost::setError(const QString &error)
{
    m_error = error;
    Q_EMIT moduleChanged();
}

QQuickItem *ModuleHost::mainUi() const
{
    return m_module ? m_module->mainUi() : nullptr;
}

int ModuleHost::depth() const
{
    return m_module ? m_module->depth() : 0;
}

QQuickItem *ModuleHost::subPage(int index) const
{
    if (!m_module || index < 0 || index >= m_module->depth() - 1) {
        return nullptr;
    }
    return m_module->subPage(index);
}

void ModuleHost::dropLastSubPage()
{
    if (!m_module || m_module->depth() < 2) {
        return;
    }
    if (QQuickItem *page = m_module->takeLast()) {
        page->deleteLater();
    }
}

bool ModuleHost::needsSave() const
{
    return m_module && m_module->needsSave();
}

bool ModuleHost::representsDefaults() const
{
    return !m_module || m_module->representsDefaults();
}

bool ModuleHost::showApply() const
{
    return m_module && (m_module->buttons() & KAbstractConfigModule::Apply);
}

bool ModuleHost::showDefaults() const
{
    return m_module && (m_module->buttons() & KAbstractConfigModule::Default);
}

void ModuleHost::apply()
{
    if (m_module) {
        m_module->save();
    }
}

void ModuleHost::reset()
{
    if (m_module) {
        m_module->load();
    }
}

void ModuleHost::restoreDefaults()
{
    if (m_module) {
        m_module->defaults();
    }
}