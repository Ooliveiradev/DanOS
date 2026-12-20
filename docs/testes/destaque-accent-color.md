<!-- SPDX-FileCopyrightText: 2026 DanOS contributors -->
<!-- SPDX-License-Identifier: MIT -->
# Cor de destaque: o que o CI provou e o roteiro para o dono (R10-3)

## O que acontecia

`danos-appearance` chamava `plasma-apply-colorscheme DanOSDark --accent-color '#hex'` numa só
chamada. No `plasma-apply-colorscheme` do Plasma 6.6 (`kcms/colors/plasma-apply-colorscheme.cpp`), quando
`--accent-color` está presente, o ramo do esquema não roda: o nome posicional é ignorado. O programa
reaplica o esquema ATUAL (`[General] ColorScheme` do `kdeglobals`) com a cor nova. Efeitos:

- Trocar claro/escuro com um destaque ativo não trocava o esquema.
- Sem `ColorScheme` no `kdeglobals`, o esquema atual é o BreezeLight (padrão), não o do DanOS.
- O `[General] AccentColor` não é gravado pelo `plasma-apply-colorscheme`, então o destaque se perdia na
  próxima troca de esquema feita por outra ferramenta.

Formato de `--accent-color`: o programa valida com `QColor::isValidColorName`; a ajuda dele documenta hex
`#RRGGBB` (entre aspas, por causa do shell) e nomes SVG. O motor passa sempre o hex do `tokens.json`. O destaque é aplicado a `DecorationFocus`,
`DecorationHover`, `ForegroundActive` e `ForegroundLink` (este clareado ou escurecido até contraste 5:1) de
todos os grupos `Colors:*`, e o fundo de `Colors:Selection` e `BackgroundAlternate` do botão são derivados dele.
Os esquemas gerados (`DanOSDark`, `DanOSLight`) não têm `TintFactor` nem `TitlebarIsAccentColored`, então fundos
e barra de título não mudam. Os esquemas já trazem o azul padrão; o gerador não precisou mudar e
`design/tokens.json` não foi tocado.

## O que o motor faz agora

Três chamadas, nesta ordem (`kwriteconfig6`, ou `kwriteconfig5` se for o único instalado):

1. `plasma-apply-colorscheme DanOSDark` (ou `DanOSLight`)
2. `kwriteconfig6 --file kdeglobals --group General --key AccentColor R,G,B`
3. `plasma-apply-colorscheme --accent-color '#hex'`

## O que o CI prova

O job `appearance-plasma` (`.github/workflows/appearance-plasma.yml`) roda `tests/appearance/plasma-real.sh`
num contentor `ubuntu:26.04` com o `plasma-workspace` 6.6.7 real, sob `dbus-run-session`, sem KWin e sem X11
(`QT_QPA_PLATFORM=offscreen`). O `plasma-apply-colorscheme` roda sem KWin: a chamada D-Bus de animação falha
em silêncio e o `xrdb` reclama do display, nada disso muda o código de saída. O job confere no `kdeglobals`,
para as 5 variantes nos dois modos:

- [V] `[General] ColorScheme` é DanOSDark ou DanOSLight conforme o modo.
- [V] `[General] AccentColor` é o RGB do `design/tokens.json`.
- [V] `DecorationFocus` de `Colors:View`, `Colors:Window`, `Colors:Button` e `Colors:Selection` é esse RGB.
- [V] `Colors:Window BackgroundNormal` continua igual ao token `surface-base`.
- [V] Trocar claro/escuro com um destaque ativo reaplica o esquema e o destaque do modo.
- [V] A forma antiga (esquema e `--accent-color` juntos) não troca o esquema (linha `INFO` do log).

Os testes bats (`tests/appearance/motor.bats`, stubs) conferem a sequência exata de chamadas.

## Roteiro para o dono (precisa de Plasma real, não provado no CI)

1. Em sessão Plasma 6.6, rode `danos-appearance accent pink`. Esperado: barra lateral, foco de campos e
   seleção do Dolphin ficam rosa na hora.
2. `danos-appearance light` e depois `danos-appearance dark`. Esperado: o esquema troca e o rosa
   acompanha (tom claro e escuro do `tokens.json`).
3. Repita para `violet`, `green`, `orange`, `blue`.
4. Confira `kreadconfig6 --file kdeglobals --group General --key AccentColor` e
   `--key ColorScheme`.
5. Abra Configurações do Sistema > Cores. Esperado: o seletor de destaque mostra a cor escolhida (o
   KCM de cores lê `[General] AccentColor`).
6. Reabra um app Qt e um app GTK já abertos: apps abertos podem exigir reinício para mostrar a cor nova
   (não provado).
7. Com Plasma anterior ao 6.1 (sem `--accent-color`), o motor avisa em pt-BR e o tema continua aplicado.
   Sem o `plasma-apply-colorscheme` no PATH, o motor para antes de mudar qualquer coisa e diz qual pacote instalar.
8. Se o `kdeglobals` não puder ser gravado, o motor avisa em pt-BR, ainda aplica o destaque e o resto do tema.

## Retorno do R17-1: janelas abertas e blur na sessão aberta

Defeitos D1 e D2 do teste real na VM com 3D (Plasma 6.6.6 Wayland), corrigidos no `danos-appearance`:

- **D1, janelas abertas com a cor anterior.** O `plasma-apply-colorscheme` avisa os apps com o sinal de D-Bus
  `org.kde.KGlobalSettings.notifyChange(int mudança, int arg)` em `/KGlobalSettings`, com `PaletteChanged` (0)
  (`kcms/kcms-common.cpp:9-15` e `kcms-common_p.h`, ramo Plasma/6.6). Causa no código: no ramo `--accent-color` o
  `plasma-apply-colorscheme` chama `applyScheme()` e `notifyKcmChange(PaletteChanged)` sem `settings->save()`
  (`plasma-apply-colorscheme.cpp:148-149`); o `kdeglobals` só vai ao disco ao encerrar o processo. Os apps
  (`plasma-integration`, `qt6/src/platformtheme/khintssettings.cpp:232-254`) fazem `reparseConfiguration()` ao receber o
  sinal e leem o arquivo ainda velho. Ao fim das 3 chamadas (esquema, `AccentColor`, `--accent-color`, nessa ordem, sem
  mudança), já com o `kdeglobals` gravado, o motor emite o mesmo sinal com `dbus-send --type=signal`.
  O reteste abaixo confirma na VM.
- **D2, blur só vale depois de reconfigurar.** Depois de gravar o `kwinrc` e do `org.kde.KWin.reconfigure` de
  antes, o motor chama a interface `org.kde.kwin.Effects` em `/Effects` (nomes e argumentos conferidos em `src/effect/effecthandler.h:1069-1073` e `org.kde.kwin.Effects.xml`, KWin v6.6.6; cada método recebe só o nome, tipo `s`):
  `loadEffect blur` e `reconfigureEffect blur` com o vidro ligado, `unloadEffect blur` com o vidro desligado. `loadEffect`
  num efeito já carregado não faz nada. Sem KWin, cada chamada só avisa em pt-BR e o comando termina com 0.

Roteiro curto de reteste na VM com 3D:

1. D1: abra Configurações do Sistema e o Dolphin. Rode `danos-appearance accent pink` (ou clique num círculo do
   KCM e em Manter). Esperado: a seleção da barra lateral e o destaque nas janelas **já abertas** ficam rosa sem reabri-las.
   Repita com `light`/`dark` e com o Reverter dos 10 s.
2. D2, intensidade: Konsole com fundo translúcido e blur; `danos-appearance blur-strength 4`, capture; `12`, capture.
   Esperado: as capturas diferem sem rodar `qdbus6 ... reconfigureEffect`.
3. D2, liga/desliga: `danos-appearance blur off`; `qdbus6 org.kde.KWin /Effects isEffectLoaded blur` devolve `false` e o
   fundo fica nítido. `danos-appearance blur on`: devolve `true` e o desfoque volta.

## Versão do Plasma (a confirmar)

O dono reproduziu o bug no Plasma 6.6.6 (VM). O job `appearance-plasma` roda o 6.6.7 (pacote do Ubuntu 26.04).
O código lido (`plasma-apply-colorscheme.cpp` e `colorsapplicator.cpp`, ramo Plasma/6.6) explica o
comportamento nas duas, mas a sequência de três chamadas ainda precisa ser conferida no 6.6.6 da VM
(passos 1 a 4 acima). Fica como [a confirmar] até o dono rodar.