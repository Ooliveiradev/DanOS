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
2. `text-size`: ver a seção "Escala de texto em porcentagem" abaixo (reteste no Plasma Wayland real). `cursor-size`: trocar o tamanho do cursor e conferir após sair e entrar da sessão (o cursor só muda em aplicativos novos **[NV]**).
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
- Escala de texto em % com Manter/Reverter (RF26-28): entregue no R18-1; valores decididos pelo dono, prévia ainda provisória (seção abaixo).

## Escala de texto em porcentagem (RF26-28): entregue no R18-1
A página `text-size` é própria do app (QML com backend C++, ADR 0006, adendo CF33): barra deslizante de porcentagem, prévia do texto, Aplicar e o diálogo Manter/Reverter da Aparência (sem escolha em 10 s, ao fechar a página, ao trocar de página e ao fechar a janela, reverte). O `kcm_fonts` do Plasma 6.6 não tem escala em %, então ele deixou de ser a fonte da página; **quem quiser família ou tamanho por papel continua tendo o módulo no `systemsettings`**, e o dono decide se a página ganha um atalho para ele.

### Onde grava no Plasma 6.6 (verificado no código do ramo `Plasma/6.6`, 2026-12-19)
As chaves candidatas do #182 (`forceFontDPI` no `kdeglobals` e `forceFontDPIWayland`) **não valem** no Wayland:

| Fato | Fonte |
|---|---|
| `forceFontDPI` mora no arquivo `kcmfonts` (não no `kdeglobals`), grupo `[General]`, rótulo "Force font DPI on X11" | `plasma-workspace/kcms/fonts/fontsaasettingsbase.kcfg:6-9` |
| O `kcm_fonts` só mostra o campo no X11 (`Qt.platform.pluginName === "xcb"`); o comentário diz que no Wayland "they should always be using the global scaling system instead" | `kcms/fonts/ui/main.qml:424-426` (e o texto de ajuda, `:459`) |
| `forceFontDPIWayland` foi **removido no Plasma 6.0**: o `kconf_update` `plasma6.0-remove-dpi-settings` apaga a chave do `kcmfonts` ("scaling is completely managed by the global scaling settings, both in Wayland and X11") | `kcms/fonts/kconf_update/plasma6.0-remove-dpi-settings.cpp:14-15` (comentário) e `:22-25` (`deleteEntry("forceFontDPIWayland")`); `.upd:6-7` |
| O `xrdb -remove Xft.dpi` do `KFonts::save()` só roda no X11 | `kcms/fonts/fonts.cpp:134` (`isPlatformX11()`), `:151-160` (`xrdb`) |
| O que vale no Wayland são as fontes por papel: `font`, `fixed`, `smallestReadableFont`, `toolBarFont`, `menuFont` em `[General]` e `activeFont` em `[WM]` do `kdeglobals` (`taskbarFont`, se o tema a define); padrões Noto Sans 10 (fixa: Hack 10, pequena: 8) | `kcms/fonts/fontssettings.kcfg:8-53` (`font`, `fixed`, `smallestReadableFont`, `toolBarFont`, `menuFont` em `[General]`, `activeFont` em `[WM]`), `plasma-integration/qt6/src/platformtheme/kfontsettingsdata.cpp:47-53` (os mesmos papéis e `taskbarFont`) |
| Aplicativos Qt com o `plasma-integration` relêem as fontes ao receber o sinal D-Bus de sessão `/KDEPlatformTheme org.kde.KDEPlatformTheme refreshFonts` (o `KFonts::save()` o envia). O `KGlobalSettings notifyChange` do `KHintsSettings` trata paleta, estilo, ícone, cursor e barra de ferramentas, **não fontes** | `kfontsettingsdata.cpp:118-123` (assina `refreshFonts` e descarta o cache das fontes), `khintssettings.cpp:197-199` e `:232-322` (o `notifyChange` só trata paleta, configurações, barra de ferramentas, ícone, cursor e estilo), `kcms/fonts/fonts.cpp:164-167` (envia `refreshFonts`) |
| O `KConfig` só emite `org.kde.kconfig.notify.ConfigChanged` para entradas gravadas com `KConfig::Notify` | `kconfig/src/core/kconfig.cpp:190-191` e `:527-546` (ramo `master`) |
| O KWin não lê `forceFontDPI` nem escreve `Xft.dpi` (`git grep` no ramo `Plasma/6.6` de `KDE/kwin`: nenhuma ocorrência de `forceFontDPI` nem de `Xft.dpi`). O KWin assina `refreshFonts` e reconfigura (decorações e título) | `kwin/src/workspace.cpp:318-324` |

**Diferença para o `kcm_fonts` (não fechada):** ao salvar, o módulo ainda chama `runRdb(KRdbExportXftSettings | KRdbExportGtkTheme)` (`kcms/fonts/fonts.cpp:169`), que exporta Xft e o tema GTK. A página não tem esse equivalente; se aplicativos GTK ou clientes X11 não seguirem a mudança, é aqui que está a lacuna. **[NV]:** o reteste (passo 4) registra quais seguem.

**Decisão tomada pela evidência e aceita pelo dono (2026-12-20):** a página escala o **tamanho de cada fonte por papel** (`font`, `fixed`, `smallestReadableFont`, `toolBarFont`, `menuFont` em `[General]`; `activeFont` em `[WM]`; `taskbarFont` só se já existir) pela porcentagem escolhida, sobre a **base** de cada papel: o tamanho que o usuário tinha antes da primeira mudança (guardado em `~/.config/danos-settings-textscalerc`) ou, se ele nunca mexeu na fonte, o padrão do Plasma (10, 10, 8, 10, 10, 10 pt). A escala é sempre base x porcentagem, nunca sobre o que já foi escalado (125% duas vezes dá 125%, não 156%), o resultado é arredondado ao meio ponto (para cima no empate; 100% devolve a base exata) e Reverter restaura o `kdeglobals` e a base. Fonte em pixels (ou sem tamanho legível) não é tocada. Preserva a família e os demais campos do texto da fonte, grava só o arquivo do usuário com `KConfig::Notify` e envia `refreshFonts`. É a única via que vale no Wayland e no X11 sem o `forceFontDPI` (só X11, desencorajada pelo próprio KCM). A escala global da tela é outra coisa e fica no `kcm_kscreen`. A porcentagem lida vem do estado guardado, enquanto cada fonte ainda está no tamanho que a página aplicou; ou, sem estado, da razão tamanho/padrão quando todas concordam. Se o usuário muda uma fonte fora da página (fontes ajustadas à mão), a página mostra um aviso e o tamanho de cada fonte naquele momento passa a valer 100%: nada que ele escolheu é trocado pelo padrão. Fonte travada por administrador (`chave[$i]`): o app não grava e diz por quê.

### Provado no CI e o que não é
- **CI (`tst_textscale`):** 125% grava 12,5 pt (8 → 10 pt na fonte pequena) em todas as fontes e a leitura independente do arquivo (um leitor de INI próprio do teste, sem KConfig nem o backend) mostra o mesmo valor; família e demais campos ficam; Manter, Reverter, fim da contagem, fechar e trocar de página; os dois sinais D-Bus saem (`refreshFonts` e `ConfigChanged` em `/kdeglobals`); a página na janela real (offscreen): barra, prévia, Aplicar, diálogo, teclado, nomes acessíveis, busca.
- **[NV], só em Plasma Wayland real:** tudo o que depende de um aplicativo ou do compositor reagir.

### Reteste no Plasma 6.6 Wayland (worker de VM)
Preparação: sessão `plasmawayland`; o app (`danos-settings`) instalado; um aplicativo Qt (Kate ou Dolphin), um GTK (o que houver), um Electron ou Flatpak (se houver) e um cliente X11 (`xterm`) já abertos; guardar `cp ~/.config/kdeglobals /tmp/kdeglobals.antes`. Anotar a versão do Plasma e quem mudou.
1. `danos-settings --page text-size`: a barra mostra 100% (ou o valor gravado), a prévia aparece e Aplicar está desabilitado.
2. Mover a barra para 125%: a prévia cresce (12,5 pt) e **nada** é gravado ainda (`diff ~/.config/kdeglobals /tmp/kdeglobals.antes`).
3. Aplicar: abre o diálogo com a contagem de 10 s. Conferir `kreadconfig6 --file kdeglobals --group General --key font` (tamanho 12,5) e `--group WM --key activeFont`. Em outro terminal, `dbus-monitor "interface='org.kde.KDEPlatformTheme'"` e `dbus-monitor "path='/kdeglobals'"` mostram `refreshFonts` e `ConfigChanged`. **[NV]**
4. Em até 1 s, **sem reiniciar nada**, anotar para cada um se o texto mudou na hora, só ao reabrir ou não mudou: o aplicativo Qt aberto, o GTK, o Electron ou Flatpak, o painel e o menu do Plasma, a fonte da barra de título (KWin), o cliente X11 (Xwayland não usa o `Xft.dpi` aqui). **[NV]**
5. Manter: o diálogo fecha; reabrir o app mostra 125%.
6. Repetir e escolher Reverter: o tamanho volta, o `kdeglobals` fica como em `/tmp/kdeglobals.antes` e os aplicativos voltam ao tamanho anterior (anotar quais, **[NV]**).
7. Aplicar e não escolher nada: depois de 10 s o diálogo fecha sozinho e reverte.
8. Aplicar e, com o diálogo aberto: (a) trocar de página; (b) fechar a janela. Os dois revertem. Aplicar e matar o processo (`kill -9`): o valor fica aplicado (limite conhecido, igual à Aparência).
9. Escolher 225% e Manter: a janela do app e o diálogo continuam legíveis e alcançáveis (nada fora da tela). **[NV]**
10. No `systemsettings` > Fontes, mudar só a fonte geral para 11 pt e abrir a página: aparece o aviso de tamanhos ajustados um a um e a prévia a 100% mostra 11 pt; Aplicar 100% adota esses tamanhos (nada muda na tela); Aplicar 150% leva a fonte geral a 16,5 pt e, com Manter, Aplicar 100% volta a 11 pt exatos.
11. Com o Orca ligado, só pelo teclado: a barra anuncia o nome "Text size" e o valor; as setas movem de 25 em 25; Aplicar abre o diálogo e o Orca o anuncia. Anotar o que foi lido. **[NV]**
12. A escala global da tela (`kcm_kscreen`) não muda com a página.

### Pendências do dono
- **Decisões do dono (2026-12-20), fechadas:** (1) o tamanho do texto vai de **100% a 225% em passos de 25%** (100, 125, 150, 175, 200, 225), igual ao app Configurações do Windows (`TextScaleBackend::kMinPercent`, `kMaxPercent`, `kStepPercent`); (2) o jeito de escalar é **aumentar o tamanho de cada fonte do sistema** (as fontes por papel do `kdeglobals`), e não `forceFontDPI` nem a escala global da tela.
- **Prévia do texto (PROVISÓRIA):** uma frase em um cartão simples, na fonte do Plasma a 100% (10 pt) vezes a porcentagem. Aparência e texto são decisão de design do dono.
- **Tamanho a 100% de cada papel:** o que o usuário tinha; sem ajuste dele, os padrões do Plasma (10, 10, 8, 10, 10, 10 pt). Se o tema do DanOS definir outros, a base padrão muda em uma tabela (`kRoles`). Limite: fonte que o usuário ajusta no `systemsettings` depois de escalar vira o novo 100% de todas (a escala anterior se perde).
- **Equivalente do `runRdb`** (Xft e GTK, `fonts.cpp:169`): decidir se a página precisa dele, conforme o reteste mostrar quais aplicativos GTK e X11 não seguem.
- **Reverter e mudanças de fora:** se outro programa grava uma fonte durante os 10 s do diálogo, Reverter a sobrescreve com o que a página guardou (limite conhecido, igual à Aparência).
- **Atalho para o `kcm_fonts`** (família e tamanho por papel): hoje a página não o oferece.
- **Diálogo Manter/Reverter:** cópia do da Aparência; mover para um módulo comum.
