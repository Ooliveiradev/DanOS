# Roteiro: Acessibilidade com leitor de tela real (CF33, #160)

Roteiro **para o dono**, com hardware e sessão Plasma reais. **Nada abaixo foi executado**: o CI roda em contêiner sem tela, sem KWin e sem Orca (o teste `accesshost` usa um `orca` falso). Marque cada passo "não executado" até haver o aparelho. Abra as páginas com `danos-settings --page <id>`.

## Preparação
1. ISO ou sessão do DanOS com `orca` instalado. Sessão Wayland e, depois, X11, se houver ambas.
2. Anotar a versão do Plasma (6.6.x) e do Orca.

## 1. Leitor de tela (RF26-29)
1. `--page accessibility`, seção **Leitor de tela**. Com o Orca instalado: o interruptor "Ativar leitor de tela" e o botão de configuração do Orca aparecem. Sem o Orca (desinstale o pacote para testar): a seção mostra "O leitor de tela Orca não está instalado" e esconde os dois.
2. Ligar o interruptor e **Aplicar**. Conferir em `~/.config/kaccessrc` o grupo `[ScreenReader]` com `Enabled=true` (grupo exato **[a confirmar]**). Encerrar a sessão e entrar de novo: o Orca fala? **[a confirmar]** em Wayland.
3. Botão de configuração do Orca: abre o `orca --setup`.
4. Anotar: o Orca inicia sozinho no login? Quem o inicia (o módulo só grava a configuração e o `gsettings`)?

## 2. Teclado só (critério da Fase 1)
Com o Orca ligado e **sem mouse**:
1. Abrir o app. Tab até a barra lateral; setas movem a seleção; Enter abre a página; Ctrl+F vai à busca; Esc volta à barra.
2. Em cada página (`accessibility`, `text-size`, `cursor-size`, `contrast`, `reduce-motion`, `on-screen-keyboard`): Tab entra no módulo, chega a todos os controles e **sai** dele (sem armadilha de foco); Aplicar, Restaurar e Padrões são alcançáveis.
3. O Orca lê, em cada controle, um nome e o estado (marcado, valor, posição). Anotar controle, página e o que foi lido para cada controle **mudo ou com nome genérico**. O log do teste `accesshost` (linhas `a11y <página> ... candidatos sem nome:`) lista só candidatos (heurística, pode superestimar; não é defeito confirmado); os que o leitor de tela real confirmar e forem do módulo do KDE vão em issue ao KDE, não ao app.
4. Busca: digitar "leitor de tela", "teclas de aderência", "tamanho do cursor" e conferir que o Orca lê o resultado e a página onde ele abre.

## 3. Visão
1. `accessibility`, **Zoom e lupa**: ligar o zoom, usar Meta com + e -; a lupa segue o ponteiro? (KWin real, **[a confirmar]**.)
2. `text-size`: aumentar a fonte geral e ver se a janela segue legível. `cursor-size`: trocar o tamanho do cursor e conferir após sair e entrar da sessão (o cursor só muda em aplicativos novos **[NV]**).
3. `contrast`: aplicar um esquema de maior contraste do sistema. **Não existe esquema de alto contraste do DanOS** (decisão de design do dono).
4. `reduce-motion`: desligar as animações; conferir janelas e troca de área de trabalho.
5. `accessibility`: daltonismo e inverter cores (precisam do KWin; **[a confirmar]**).

## 4. Audição e interação
1. Aviso visual: ligar o "alerta visual" e provocar o sino do sistema (por exemplo, Backspace num campo vazio do Kate): a tela pisca?
2. Teclas de aderência: ligar, **Aplicar**, fechar o app, abrir de novo: continua ligado. Conferir `kaccessrc`, grupo `[Keyboard]`, `StickyKeys=true`. Usar Shift, depois a outra tecla, sem segurar.
3. Teclas lentas e filtro de repetição; mouse pelo teclado (teclado numérico).
4. `on-screen-keyboard`: escolher o teclado de tela e abri-lo num campo de texto (precisa de tela de toque ou de um teclado instalado, **[a confirmar]**).

## 5. Nada é instalado sem confirmação
Com a sessão em uso, conferir que nenhuma página abre instalador nem baixa pacote, e que sem o Orca a página só informa.

## Pendências para o dono
- Esquema de alto contraste do DanOS (cores: decisão de design).
- Aparência da prévia do texto e critério "100% navegável" (pergunta 12 do épico).
- Escala de texto em % com Manter/Reverter (RF26-28): ver abaixo.

## Escala de texto em porcentagem (RF26-28): o que o PR seguinte precisa
O `kcm_fonts` do Plasma 6.6 não tem escala global em %. O critério da issue ("125% grava a escala global e a leitura independente mostra o mesmo valor" e Manter/Reverter) exige página própria:
- **Backend C++** no app (classe com `QObject`, sem rede), exposto ao QML da página; o app hoje não oferece contexto a páginas QML próprias (`PageSource::Qml` só carrega o componente), então o contrato de página com backend entra no mesmo PR.
- **Chaves de configuração candidatas** (todas **[NV]**, a medir no contêiner e no Plasma real): `forceFontDPI` e `forceFontDPIWayland` no grupo `[General]` de `kdeglobals` (onde o `kcm_fonts` grava cada uma, a confirmar na fonte do 6.6.x instalado), ou a escala por papel (`font`, `fixed`, `smallestReadableFont`, `toolBarFont`, `menuFont`, `activeFont`), ou `ScaleFactor` do `kwinrc` (escala da tela inteira, que é outra coisa: é a escala do `kcm_kscreen`).
- **Aplicar:** `kdeglobals` e o sinal `org.kde.KGlobalSettings.notifyChange` (D-Bus de sessão). **Leitura independente** no teste: ler o arquivo, sem passar do backend.
- **Manter/Reverter:** diálogo com contagem regressiva e reversão automática (padrão 10 s, a decidir pelo dono), como a Aparência.
- **[NV] no Wayland:** `forceFontDPIWayland` só vale para aplicativos que a leem; Qt e GTK podem ignorá-la, e o Xwayland usa `Xft.dpi`. É preciso provar, num Plasma Wayland real, quais aplicativos mudam.
- **Decisões de design do dono:** aparência da prévia, passos da escala (100, 125, 150, 200 %?).