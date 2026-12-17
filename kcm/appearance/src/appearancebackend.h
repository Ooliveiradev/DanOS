// SPDX-License-Identifier: MIT
// Motor do modulo de Aparencia: chama o CLI `danos-appearance` e nunca repete a
// logica dele (RF13). Depende so do Qt Core, para compilar e testar sem Plasma.
#pragma once

#include <QList>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>

class AppearanceBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool dark READ dark NOTIFY stateChanged)
    Q_PROPERTY(bool glass READ glass NOTIFY stateChanged)
    Q_PROPERTY(bool loaded READ loaded NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool undoAvailable READ undoAvailable NOTIFY undoChanged)
    Q_PROPERTY(int undoSecondsLeft READ undoSecondsLeft NOTIFY undoChanged)
    // Codigo do erro (a interface traduz): "", "cli-missing", "cli-failed", "bad-status".
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    // Texto cru do erro (stderr do CLI, ja em pt-BR) ou caminho que nao abriu.
    Q_PROPERTY(QString errorDetail READ errorDetail NOTIFY errorChanged)

public:
    struct State {
        bool dark = true;
        bool glass = true;
        bool operator==(const State &other) const = default;
    };

    explicit AppearanceBackend(QString program = QStringLiteral("danos-appearance"), int undoTimeoutMs = 10000, QObject *parent = nullptr);

    bool dark() const { return m_state.dark; }
    bool glass() const { return m_state.glass; }
    bool loaded() const { return m_loaded; }
    bool busy() const { return m_busy; }
    bool undoAvailable() const { return m_undoActive; }
    int undoSecondsLeft() const;
    QString error() const { return m_error; }
    QString errorDetail() const { return m_errorDetail; }

    // Le a configuracao atual com `danos-appearance status`.
    Q_INVOKABLE void refresh();
    // Aplicam na hora (`dark`/`light` e `blur on|off`) e abrem a janela de Desfazer.
    Q_INVOKABLE void setDark(bool dark);
    Q_INVOKABLE void setGlass(bool glass);
    // Volta ao estado de antes da primeira mudanca da janela de Desfazer.
    Q_INVOKABLE void undo();
    Q_INVOKABLE void clearError();

    // Interpreta a saida de `danos-appearance status`. Falso se faltar uma das linhas.
    static bool parseStatus(const QString &output, State &state);

Q_SIGNALS:
    void stateChanged();
    void busyChanged();
    void undoChanged();
    void errorChanged();

private:
    enum class Op { Refresh, Change, Undo };

    void run(Op op, const QList<QStringList> &commands, const State &target);
    void startNext();
    void onFinished(int exitCode, QProcess::ExitStatus status);
    void fail(const QString &kind, const QString &detail);
    void finishOk();
    void setBusy(bool busy);
    void setError(const QString &kind, const QString &detail);
    void startUndoWindow();
    void stopUndoWindow();
    void setState(const State &state);

    QString m_program;
    int m_undoTimeoutMs;
    State m_state;
    State m_snapshot;
    State m_target;
    bool m_loaded = false;
    bool m_busy = false;
    bool m_undoActive = false;
    Op m_op = Op::Refresh;
    QList<QStringList> m_queue;
    QProcess *m_process = nullptr;
    QString m_error;
    QString m_errorDetail;
    QTimer m_expire;
    QTimer m_tick;
};
