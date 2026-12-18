// SPDX-License-Identifier: MIT
// Motor do modulo de Aparencia: chama o CLI `danos-appearance` e nunca repete a
// logica dele (RF13). Depende so do Qt Core e do Qt Gui (QColor), para compilar e
// testar sem Plasma.
#pragma once

#include <QColor>
#include <QHash>
#include <QList>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>

#include <functional>

class AppearanceBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool dark READ dark NOTIFY stateChanged)
    Q_PROPERTY(bool glass READ glass NOTIFY stateChanged)
    Q_PROPERTY(QString accent READ accent NOTIFY stateChanged)
    // Intensidade real lida do CLI (1 a 15) e o nivel mais proximo (0 Suave, 1 Padrao, 2 Intenso).
    Q_PROPERTY(int blurStrength READ blurStrength NOTIFY stateChanged)
    Q_PROPERTY(int blurLevel READ blurLevel NOTIFY stateChanged)
    // Vidro desligado pelo danos-detect-3d por falta de aceleracao 3D (RF14), campo do status --json.
    Q_PROPERTY(bool glassBlocked READ glassBlocked NOTIFY stateChanged)
    Q_PROPERTY(bool loaded READ loaded NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // Janela Manter/Reverter aberta, e segundos que faltam para reverter sozinha.
    Q_PROPERTY(bool undoAvailable READ undoAvailable NOTIFY undoChanged)
    Q_PROPERTY(int undoSecondsLeft READ undoSecondsLeft NOTIFY undoChanged)
    // Nomes das cores de destaque (ordem de exibicao) presentes em design/tokens.json.
    Q_PROPERTY(QStringList accents READ accents NOTIFY tokensChanged)
    // Codigo do erro (a interface traduz): "", "cli-missing", "cli-failed", "cli-timeout", "bad-status".
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    // Texto cru do erro (stderr do CLI, ja em pt-BR) ou caminho que nao abriu.
    Q_PROPERTY(QString errorDetail READ errorDetail NOTIFY errorChanged)

public:
    struct State {
        bool dark = true;
        bool glass = true;
        QString accent = QStringLiteral("blue");
        int blurStrength = 8;
        bool operator==(const State &other) const = default;
    };

    // Niveis da barra deslizante na escala BlurStrength do KWin (1 a 15): Suave, Padrao
    // (igual a glass.blur-strength de design/tokens.json) e Intenso. Fonte unica no KCM.
    static constexpr int kBlurLevels[3] = {4, 8, 12};
    static constexpr int kUndoTimeoutMs = 10000;
    // Tempo maximo de cada chamada do CLI; passado disso o processo e encerrado ("cli-timeout").
    static constexpr int kCliTimeoutMs = 15000;
    // Ao destruir o motor com a janela Manter/Reverter aberta, cada comando do Reverter espera no maximo isto.
    static constexpr int kShutdownRevertMs = 3000;

    explicit AppearanceBackend(QString program = QStringLiteral("danos-appearance"), int undoTimeoutMs = kUndoTimeoutMs, QObject *parent = nullptr);

    // Fecha a pagina sem escolha: reverte (decisao do dono), de forma sincrona e com limite de tempo.
    ~AppearanceBackend() override;

    bool dark() const { return m_state.dark; }
    bool glass() const { return m_state.glass; }
    QString accent() const { return m_state.accent; }
    int blurStrength() const { return m_state.blurStrength; }
    int blurLevel() const;
    bool glassBlocked() const { return m_glassBlocked; }
    bool loaded() const { return m_loaded; }
    bool busy() const { return m_busy; }
    bool undoAvailable() const { return m_undoActive; }
    int undoSecondsLeft() const;
    QStringList accents() const { return m_accents; }
    QString error() const { return m_error; }
    QString errorDetail() const { return m_errorDetail; }

    // Arquivo so de leitura com as cores (padrao como o CLI: $DANOS_TOKENS ou
    // /usr/share/danos/tokens.json). Chame antes de refresh().
    void setTokensPath(const QString &path) { m_tokensPath = path; }
    // Tempo maximo de cada chamada do CLI (os testes usam um valor curto).
    void setCliTimeoutMs(int ms) { m_cliTimeoutMs = ms; }

    // Le a configuracao atual com `danos-appearance status --json`.
    Q_INVOKABLE void refresh();
    // Aplicam na hora e abrem (ou reiniciam) a janela Manter/Reverter. Mudancas pedidas
    // com o CLI ocupado sao serializadas: vale o ultimo valor de cada campo.
    Q_INVOKABLE void setDark(bool dark);
    Q_INVOKABLE void setGlass(bool glass);
    Q_INVOKABLE void setAccent(const QString &name);
    // `level` e 0 (Suave 4), 1 (Padrao 8) ou 2 (Intenso 12). Outro valor e ignorado.
    Q_INVOKABLE void setBlurLevel(int level);
    // Manter confirma o estado atual. Reverter (ou o fim dos 10 s sem escolha) volta ao
    // estado de antes da primeira mudanca da janela.
    Q_INVOKABLE void keep();
    Q_INVOKABLE void revert();
    Q_INVOKABLE void clearError();

    // Cores de design/tokens.json (invalidas se o arquivo faltar ou a chave nao existir).
    Q_INVOKABLE QColor tokenColor(const QString &name, bool dark) const;
    Q_INVOKABLE QColor accentColor(const QString &name, bool dark) const;
    // Raios de design/tokens.json ("window" ou "control"); 0 se faltar.
    Q_INVOKABLE int tokenRadius(const QString &name) const;

    // Interpreta a saida de `danos-appearance status --json`. Falso se o formato nao bater.
    // `autoBlurDisabled` recebe o campo aditivo auto_blur_disabled (false se o CLI nao o trouxer).
    static bool parseStatus(const QString &output, State &state, bool *autoBlurDisabled = nullptr);
    // Comandos do CLI que levam `from` a `to`.
    static QList<QStringList> commandsFor(const State &from, const State &to);

Q_SIGNALS:
    void stateChanged();
    void busyChanged();
    void undoChanged();
    void errorChanged();
    void tokensChanged();

private:
    enum class Op { Refresh, Change, Revert };

    void change(const std::function<void(State &)> &edit);
    void run(Op op, const QList<QStringList> &commands, const State &target);
    void startNext();
    void onFinished(int exitCode, QProcess::ExitStatus status);
    void onCliTimeout();
    // Comandos que levam o CLI ao estado `to` sem saber o estado real (todos os campos).
    static QList<QStringList> allCommandsFor(const State &to);
    void fail(const QString &kind, const QString &detail);
    void finishOk();
    void setBusy(bool busy);
    void setError(const QString &kind, const QString &detail);
    void startUndoWindow();
    // Depois de uma falha ou leitura: retoma a contagem, ou fecha a janela se nada difere do ponto de partida.
    void resumeOrCloseUndoWindow();
    void pauseUndoWindow();
    void stopUndoWindow();
    void setState(const State &state);
    void loadTokens();

    QString m_program;
    int m_undoTimeoutMs;
    int m_cliTimeoutMs = kCliTimeoutMs;
    QString m_tokensPath;
    State m_state;
    State m_snapshot;
    State m_target;
    // Alvo das mudancas pedidas enquanto o CLI estava ocupado (so o ultimo valor de cada campo).
    bool m_hasPending = false;
    State m_pending;
    // Vale desde a ultima leitura: auto_blur_disabled=true no status --json com o vidro desligado. Ligar o vidro
    // por outro caminho (ou desligar depois) nao o prende de novo ate a proxima leitura.
    bool m_glassBlocked = false;
    bool m_loaded = false;
    bool m_busy = false;
    bool m_undoActive = false;
    Op m_op = Op::Refresh;
    QList<QStringList> m_queue;
    int m_commandsDone = 0; // comandos do CLI ja concluidos na operacao atual
    QProcess *m_process = nullptr;
    QString m_error;
    QString m_errorDetail;
    QStringList m_accents;
    QHash<QString, QColor> m_colors; // "dark/surface-base", "light/accent:blue"
    QHash<QString, int> m_radius;
    QTimer m_cliTimer;
    QTimer m_expire;
    QTimer m_tick;
};
