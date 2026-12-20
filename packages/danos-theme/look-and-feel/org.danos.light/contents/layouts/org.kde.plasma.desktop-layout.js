// SPDX-FileCopyrightText: 2026 DanOS contributors
// SPDX-License-Identifier: MIT
//
// Layout padrao do painel do DanOS (RF17, C4 #32): barra flutuante e translucida, icones
// centralizados e bandeja do sistema a direita. Os outros 2 layouts sao da CF17.
// Altura: design/tokens.json (panel.height = 44), conferida por tests/lookandfeel. A margem de
// 8 px do tokens.json (panel.margin) e a do Plasma para paineis flutuantes: o script nao a define.
//
// Este arquivo e igual em org.danos.dark e org.danos.light (um teste confere).
/*global Panel, getApiVersion, desktopsForActivity, currentActivity */

getApiVersion(1);

// Papel de parede: o mesmo de antes (pendente da #38). Plugin de imagem, sem modo dinamico.
function definirPapelDeParede() {
  const desktops = desktopsForActivity(currentActivity());
  for (let i = 0; i < desktops.length; i++) {
    desktops[i].wallpaperPlugin = 'org.kde.image';
    desktops[i].currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];
    desktops[i].writeConfig('Image', 'file:///usr/share/wallpapers/Kubuntu');
    desktops[i].writeConfig('DynamicMode', 0);
  }
}

function criarPainel() {
  const painel = new Panel();
  painel.screen = 0;
  painel.location = 'bottom';
  painel.height = 44;
  painel.floating = true;
  painel.opacity = 'translucent';
  painel.hiding = 'normal';
  painel.lengthMode = 'fill';
  painel.alignment = 'center';

  // Espacador, lancador e tarefas, espacador: os icones ficam no centro do espaco livre.
  painel.addWidget('org.kde.plasma.panelspacer');

  const lancador = painel.addWidget('org.kde.plasma.kickoff');
  lancador.currentConfigGroup = ['Shortcuts'];
  lancador.writeConfig('global', 'Alt+F1');
  lancador.currentConfigGroup = ['General'];
  lancador.writeConfig('showAppsByName', 'true');
  // Icone generico do Breeze: o do DanOS e da #40. Sem esta chave o Plasma troca o icone
  // pelo do Kubuntu em kicker-kickoff-icon.js.
  lancador.writeConfig('icon', 'start-here-kde-symbolic');

  const tarefas = painel.addWidget('org.kde.plasma.icontasks');
  tarefas.writeConfig('launchers', [
    'applications:systemsettings.desktop',
    'applications:org.kde.discover.desktop',
    'applications:org.kde.dolphin.desktop',
    'applications:org.kde.konsole.desktop',
    'preferred://browser'
  ]);

  painel.addWidget('org.kde.plasma.panelspacer');

  // Bandeja e relogio a direita.
  painel.addWidget('org.kde.plasma.systemtray');
  const relogio = painel.addWidget('org.kde.plasma.digitalclock');
  relogio.currentConfigGroup = ['Appearance'];
  relogio.writeConfig('showDate', 'true');
  relogio.writeConfig('showSeconds', 'false');
}

criarPainel();
definirPapelDeParede();
