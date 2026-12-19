// SPDX-License-Identifier: MIT
// Modulo das Configuracoes do Sistema (KCM, Plasma 6). So expoe o motor ao QML;
// toda a logica de aparencia fica no CLI `danos-appearance`.
#include <KPluginFactory>
#include <KQuickConfigModule>

#include "appearancebackend.h"

class DanosAppearanceKCM : public KQuickConfigModule
{
    Q_OBJECT
    Q_PROPERTY(AppearanceBackend *backend READ backend CONSTANT)

public:
    DanosAppearanceKCM(QObject *parent, const KPluginMetaData &data)
        : KQuickConfigModule(parent, data)
        , m_backend(new AppearanceBackend(QStringLiteral("danos-appearance"), AppearanceBackend::kUndoTimeoutMs, this))
    {
        // As mudancas valem na hora (previa ao vivo); nao ha Aplicar nem Padroes.
        setButtons(KAbstractConfigModule::NoAdditionalButton);
        m_backend->refresh();
    }

    AppearanceBackend *backend() const { return m_backend; }

private:
    AppearanceBackend *m_backend;
};

K_PLUGIN_CLASS_WITH_JSON(DanosAppearanceKCM, "kcm_danos_appearance.json")

#include "danosappearancekcm.moc"
