// SPDX-License-Identifier: MIT
// Hospeda um KCM QML (KQuickConfigModule) dentro do app, sem o systemsettings (CF21, #148; shell CF22, #149).
// So API publica do KCMUtils: KQuickConfigModuleLoader e KAbstractConfigModule.
#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QString>
#include <memory>

class KQuickConfigModule;
class KPluginMetaData;
class QQmlEngine;

class ModuleHost : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QQuickItem *mainUi READ mainUi NOTIFY moduleChanged)
    Q_PROPERTY(QString error READ error NOTIFY moduleChanged)
    Q_PROPERTY(bool needsSave READ needsSave NOTIFY stateChanged)
    Q_PROPERTY(bool representsDefaults READ representsDefaults NOTIFY stateChanged)
    Q_PROPERTY(bool showApply READ showApply NOTIFY stateChanged)
    Q_PROPERTY(bool showDefaults READ showDefaults NOTIFY stateChanged)

public:
    explicit ModuleHost(QQmlEngine *engine, QObject *parent = nullptr);
    ~ModuleHost() override;

    // Metadados do plugin (id ou caminho absoluto de .so), sem carregar o modulo. Invalido se nao achar.
    static KPluginMetaData findMetaData(const QString &idOrPath);

    // `idOrPath`: caminho de um .so ou id de plugin em plasma/kcms/systemsettings[_qwidgets] ou direto em plasma/kcms
    // (onde mora o kcm_energyinfo, do kinfocenter).
    Q_INVOKABLE bool open(const QString &idOrPath);
    Q_INVOKABLE void close();
    // O que o systemsettings chama nos botoes Aplicar, Restaurar e Padroes.
    Q_INVOKABLE void apply();
    Q_INVOKABLE void reset();
    Q_INVOKABLE void restoreDefaults();

    KQuickConfigModule *module() const { return m_module; }
    QQuickItem *mainUi() const;
    QString error() const { return m_error; }
    // A ultima abertura falhou porque o plugin nao e um KCM QML (QtWidgets, ADR 0006): o app nao o hospeda.
    bool notQml() const { return m_notQml; }
    bool needsSave() const;
    bool representsDefaults() const;
    bool showApply() const;
    bool showDefaults() const;

Q_SIGNALS:
    void moduleChanged();
    void stateChanged();

private:
    void setError(const QString &error);

    std::shared_ptr<QQmlEngine> m_engine; // nao e dono: o app guarda o motor
    KQuickConfigModule *m_module = nullptr;
    QString m_error;
    bool m_notQml = false;
};