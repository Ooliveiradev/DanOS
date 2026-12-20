// SPDX-License-Identifier: MIT
// KCM de teste do shell (CF21, #148; CF22, #149). Tem Aplicar, Restaurar e Padroes de verdade para
// medir como o host reage a needsSave, save(), load() e defaults(). Nao vai para a ISO.
#include <KPluginFactory>
#include <KQuickConfigModule>

#include <QDir>
#include <QFile>
#include <QStandardPaths>

class ProbeKCM : public KQuickConfigModule
{
    Q_OBJECT
    Q_PROPERTY(int value READ value WRITE setValue NOTIFY valueChanged)
    Q_PROPERTY(int saved READ saved NOTIFY savedChanged)
    Q_PROPERTY(int loadCount READ loadCount CONSTANT)
    Q_PROPERTY(int saveCount READ saveCount CONSTANT)
    Q_PROPERTY(int defaultsCount READ defaultsCount CONSTANT)

public:
    ProbeKCM(QObject *parent, const KPluginMetaData &data)
        : KQuickConfigModule(parent, data)
    {
        // Sem load() aqui, como o kcm_kscreen: quem hospeda chama load() (D3).
        setButtons(KAbstractConfigModule::Apply | KAbstractConfigModule::Default);
    }

    int value() const { return m_value; }
    int saved() const { return m_saved; }
    int loadCount() const { return m_loadCount; }
    int saveCount() const { return m_saveCount; }
    int defaultsCount() const { return m_defaultsCount; }

    void setValue(int v)
    {
        if (v == m_value) {
            return;
        }
        m_value = v;
        Q_EMIT valueChanged();
        setNeedsSave(m_value != m_saved);
        setRepresentsDefaults(m_value == kDefault);
    }

    // Chamado pelo teste do host no lugar de um clique na pagina.
    Q_INVOKABLE void edit() { setValue(m_value + 1); }

    void load() override
    {
        ++m_loadCount;
        QFile f(path());
        m_saved = (f.open(QIODevice::ReadOnly) ? f.readAll().trimmed().toInt() : kDefault);
        m_value = m_saved;
        Q_EMIT valueChanged();
        Q_EMIT savedChanged();
        setNeedsSave(false);
        setRepresentsDefaults(m_value == kDefault);
    }

    void save() override
    {
        ++m_saveCount;
        QFile f(path());
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            f.write(QByteArray::number(m_value));
        }
        m_saved = m_value;
        Q_EMIT savedChanged();
        setNeedsSave(false);
    }

    void defaults() override
    {
        ++m_defaultsCount;
        setValue(kDefault);
    }

Q_SIGNALS:
    void valueChanged();
    void savedChanged();

private:
    static constexpr int kDefault = 5;
    static QString path()
    {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
        QDir().mkpath(dir);
        return dir + QStringLiteral("/spike-probe-value");
    }
    int m_value = kDefault;
    int m_saved = kDefault;
    int m_loadCount = 0;
    int m_saveCount = 0;
    int m_defaultsCount = 0;
};

K_PLUGIN_CLASS_WITH_JSON(ProbeKCM, "kcm_danos_spike_probe.json")

#include "probekcm.moc"