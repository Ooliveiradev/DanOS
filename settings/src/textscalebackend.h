// SPDX-License-Identifier: MIT
// Backend da pagina Tamanho do texto (RF26-28, CF33, #160): escala o tamanho de cada fonte do Plasma (as
// fontes por papel do kdeglobals) por uma porcentagem unica, com Manter/Reverter. Sem rede.
//
// Por que fontes por papel e nao `forceFontDPI` (verificado no codigo do Plasma 6.6, ADR 0006, adendo CF33):
//  - `forceFontDPI` mora no arquivo `kcmfonts` (nao no kdeglobals), o kcm_fonts so o mostra no X11 (plataforma
//    xcb) e o proprio KCM manda usar a escala global da tela.
//  - `forceFontDPIWayland` foi REMOVIDO no Plasma 6.0 (kconf_update `plasma6.0-remove-dpi-settings` apaga a
//    chave do `kcmfonts`): no Wayland a escala e so a global da tela.
//  - O que vale no Wayland e o tamanho das fontes (`font`, `fixed`, `smallestReadableFont`, `toolBarFont`,
//    `menuFont` em [General] e `activeFont` em [WM] do kdeglobals), lidas pelo plasma-integration.
#pragma once

#include <QList>
#include <QObject>
#include <QString>
#include <QTimer>
#include <optional>

class TextScaleBackend : public QObject
{
    Q_OBJECT
    // Escala atual em %, lida do kdeglobals; 0 quando as fontes nao seguem uma unica escala (ajustadas uma a uma).
    Q_PROPERTY(int percent READ percent NOTIFY percentChanged)
    // Valores PROVISORIOS (referencia: app Configuracoes do Windows, 100 a 225% em passos de 25%); o dono decide.
    Q_PROPERTY(int minPercent READ minPercent CONSTANT)
    Q_PROPERTY(int maxPercent READ maxPercent CONSTANT)
    Q_PROPERTY(int stepPercent READ stepPercent CONSTANT)
    // Tamanho em pontos da fonte geral a 100% (padrao do Plasma), base da previa.
    Q_PROPERTY(double basePointSize READ basePointSize CONSTANT)
    // Janela Manter/Reverter aberta e segundos que faltam para reverter sozinha.
    Q_PROPERTY(bool keepActive READ keepActive NOTIFY keepChanged)
    Q_PROPERTY(int secondsLeft READ secondsLeft NOTIFY keepChanged)
    // Ultimo erro, ja traduzido; vazio se a ultima acao deu certo.
    Q_PROPERTY(QString errorText READ errorText NOTIFY errorChanged)

public:
    static constexpr int kMinPercent = 100;
    static constexpr int kMaxPercent = 225;
    static constexpr int kStepPercent = 25;
    // Sem escolha em 10 s, reverte (decisao do dono, ADR 0005).
    static constexpr int kKeepSeconds = 10;
    static constexpr double kBasePointSize = 10.0;

    explicit TextScaleBackend(QObject *parent = nullptr);
    // Pagina fechada, trocada ou app encerrado sem Manter nem Reverter: reverte (decisao do dono), de forma sincrona.
    ~TextScaleBackend() override;

    int percent() const { return m_percent; }
    int minPercent() const { return kMinPercent; }
    int maxPercent() const { return kMaxPercent; }
    int stepPercent() const { return kStepPercent; }
    double basePointSize() const { return kBasePointSize; }
    bool keepActive() const { return m_pending; }
    int secondsLeft() const { return m_secondsLeft; }
    QString errorText() const { return m_error; }

    // So para os testes: encurta a contagem (padrao kKeepSeconds).
    void setKeepSeconds(int seconds);

    // Grava a escala em todas as fontes, avisa os aplicativos e abre (ou reinicia) a janela Manter/Reverter.
    // Devolve false, sem gravar, se o valor nao e um passo valido ou se uma fonte esta travada por administrador.
    Q_INVOKABLE bool apply(int percent);
    // Manter confirma a escala atual. Reverter (ou o fim da contagem sem escolha) volta ao estado de antes da
    // primeira mudanca da sequencia.
    Q_INVOKABLE void keep();
    Q_INVOKABLE void revert();
    // Le de novo o kdeglobals.
    Q_INVOKABLE void reload();

    // Passo valido: dentro de [min, max] e multiplo do passo a partir do minimo.
    static bool isValidPercent(int percent);

Q_SIGNALS:
    void percentChanged();
    void keepChanged();
    void errorChanged();

private:
    void tick();
    void startCountdown();
    void stopCountdown();
    void setError(const QString &text);
    void restore();
    void notifyApplications();
    int readPercent() const;
    void refreshPercent();

    int m_percent = 0;
    int m_keepSeconds = kKeepSeconds;
    int m_secondsLeft = 0;
    bool m_pending = false;
    QString m_error;
    QTimer m_ticker;
    QList<std::optional<QString>> m_snapshot;
};
