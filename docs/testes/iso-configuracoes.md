# Roteiro: Configurações e módulo de Aparência na ISO (#138, CF14)

Roteiro para a VM com 3D (o CI só tem a captura offscreen e o boot sem aceleração). O que o CI já prova e o que falta provar em Plasma real.

## O que o CI prova

| Prova | Onde |
|---|---|
| `danos-appearance-kcm` e `danos-settings` instalados na ISO, sem pacote `-dev` novo e sem unidade de sistema `.socket` com porta de rede | `scripts/build-iso.sh` (etapa dos `.deb`, no chroot) com o portão `scripts/gate-debs-proprios.sh`, testado em `tests/iso/gate-debs.bats` |
| ISO final abaixo de 3,5 GiB (RNF02) | `scripts/build-iso.sh`; o tamanho vai ao `build-report.md` |
| `.deb` do mesmo commit da ISO, com testes e lintian | job `debs` do workflow `build-iso` |
| Pacotes (`dpkg-query`, a base do `dpkg -l`), `.desktop` do app, plugin e `.desktop` do módulo presentes na ISO iniciada | `scripts/boot-test.sh`, linha `DANOS-PACOTES` do log serial |
| Entrada de menu aponta para executável existente | hook `0160-configuracoes-painel`, testado em `tests/iso/painel.bats` |

## O que o dono (ou a VM) confere

1. Iniciar a ISO e abrir o menu: **Configurações do DanOS** (nome provisório) aparece com o ícone de controles deslizantes (`adjustlevels`) e abre o app.
2. No painel padrão, o atalho do app aparece ao lado dos outros lançadores. O hook `0160-configuracoes-painel` é seguro para os dois estados da main. **Sem** o Look and Feel do DanOS (PR #189) ele acrescenta o item à lista `launchers` do gerenciador de tarefas por um trecho no fim do layout do painel do Kubuntu; o resultado foi visto na captura do boot-test sem 3D (veja o corpo do PR #194), não em Plasma com 3D. **Com** o Look and Feel do DanOS (`org.danos.*`) ele não altera nenhum layout: o atalho `applications:org.danos.settings.desktop` precisa constar na lista `launchers` do layout do #189 (pendente, PR seguinte ao #189).
3. `danos-settings --page appearance` abre a página de Aparência. Anexar captura.
4. As Configurações do Sistema (`systemsettings`) continuam instaladas e listam o módulo "DanOS Appearance" em Aparência. Anexar captura.
5. `kcmshell6 --list | grep danos` mostra `kcm_danos_appearance` (o boot-test registra o resultado como informação, sem reprovar).
6. `dpkg -l | grep -E 'danos-(settings|appearance-kcm)'` e `ss -tulpn` sem porta nova.

## Ícones provisórios (pendência do dono: #39, #40)

| Onde | Ícone | Ponto de troca |
|---|---|---|
| App de Configurações (menu, painel, janela) | `adjustlevels` (Breeze, controles deslizantes) | `DANOS_SETTINGS_APP_ICON` em `settings/CMakeLists.txt` |
| Módulo de Aparência (Configurações do Sistema) | `adjustlevels` (era `preferences-desktop-theme-global`) | `Icon` em `kcm/appearance/kcm_danos_appearance.json` |
