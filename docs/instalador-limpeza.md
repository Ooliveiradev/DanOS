# Limpeza pós-instalação (#28)

O sistema instalado não pode herdar o que só serve na sessão live: usuário sem senha, login automático, atalho do instalador e os pacotes do Calamares e do `casper` (RF03, RNF06, T-INS-06).

## O que a base já faz e o que falta

O `calamares-settings-kubuntu` 26.04.12 (leitura feita no `.deb`, só como referência; GPL-3+, nada foi copiado) traz no `settings.conf` o módulo `packages`, e o `packages.conf` dele remove `^live-*`, `calamares-settings-kubuntu`, `calamares-settings-ubuntu-common`, `calamares-settings-ubuntu-common-data`, `calamares`, `calamares-data`, `libcalamaresui3.3`, `cifs-utils` e `kubuntu-installer-prompt`. O `users.conf` da base tem `doAutologin: false` e `setRootPassword: false`.

| Item da spec | Situação na base | O que o DanOS faz |
|---|---|---|
| Usuário live | Nunca chega ao instalado: o `casper` o cria só na inicialização do live, fora do `squashfs`, e o `unpackfs` copia o `squashfs` | Confere no fim que nenhuma conta com shell tem senha vazia e que não há `NOPASSWD` no sudo. **Não apaga usuário por nome** (poderia apagar a conta que a pessoa escolheu com o mesmo nome) |
| Login automático do SDDM | O do live é escrito pelo `casper` em tempo de boot, também fora do `squashfs` | Tira o `[Autologin]` que aponte para usuário que não existe no sistema instalado. O login automático que a pessoa escolher na instalação (conta existente) fica |
| Atalho "Instalar DanOS" | O hook `0130-marca` desvia (`dpkg-divert --local`) o `kubuntu-calamares.desktop` do pacote e grava a cópia com a marca do DanOS, que nenhum pacote possui: o purge do pacote leva o original e deixa a cópia e o desvio, e o atalho ficava no menu do instalado (defeito D4 do teste na VM, R28-1). A cópia em `~/Desktop` (vinda do skel) e a entrada em `launchers=` do painel também ficam | Remove os `.desktop` do instalador de `/usr/share/applications` (nome com `calamares` ou `Exec` que chama o Calamares), de `/etc/skel` e de `/home/*/Desktop`, a entrada da lista `launchers=` do painel e o desvio local do dpkg (`dpkg-divert --local --remove`); desvio que não sai só gera aviso |
| Pacotes | O `packages.conf` do DanOS (#46) remove `calamares`, `calamares-data`, `libcalamaresui3.3`, os `calamares-settings-*` e `cifs-utils`, **não o `casper`**. Só nomes instalados na imagem: o `kubuntu-installer-prompt` da lista da base já sai da ISO pela `purge.list` e o `apt-get remove` dele abortava a instalação (defeito D1, R28-1); o hook `0300` reprova a build se um nome não estiver instalado. O módulo roda `apt-get autoremove` depois | `apt-get purge` de `casper`, `calamares*`, `libcalamares*` e `live-*` (a tela de boas-vindas da base já sai pela `purge.list` da ISO) (também os que ficaram só com configuração, estado `rc`), **sem `autoremove` no `limpar-live`** |
| Configuração do instalador | Os `modules/*.conf` do DanOS sem arquivo de mesmo caminho na base (`keyboard.conf`, `shellprocess_danos-*.conf`, `contextualprocess_danos-efi.conf`) não pertencem a pacote e ficavam em `/etc/calamares` (teste na VM, R28-1) | Remove de `/etc/calamares` o que tem a marca do DanOS (`settings.conf` com o cabeçalho próprio, `modules/*.conf` com o identificador SPDX da licença MIT na primeira linha), o autostart `danos-teclado-xwayland.desktop` e os scripts `teclado-xwayland`, `ajustar-formatos` e `herdar-modelo-teclado`, que só servem ao instalador |
| Ajustes de energia e bloqueio do live | Não há arquivo desses na imagem do DanOS (a sessão live ainda é a da base, #21) | Nada a remover hoje |
| Histórico, logs e temporários | O `casper` grava `casper.log` só no live | Remove `casper.log`, `.bash_history` do skel e de `/root`, `/tmp/danos` e `*.crash`. **Não mexe em `/home/*`** (uma `/home` reaproveitada por particionamento manual é da pessoa; o histórico do live nunca chega lá) |
| `storage.conf` do Podman do live (#54, PR #216) | A unidade `danos-containers-live.service` só copia o arquivo no live (`ConditionPathExists=/rofs/etc`) e o grava em `/etc` em tempo de boot, fora do `squashfs`: ele não chega ao instalado | Remove, se existirem, a unidade, o link em `multi-user.target.wants` e o modelo `/usr/share/danos/containers-storage-live.conf`. O `/etc/containers/storage.conf` só sai se for **idêntico** ao modelo do live; um escrito à mão fica |
| `/etc/sysctl.d/20-apparmor.conf` | Vem da base, não pertence a pacote | **Não removido.** `docs/hardening.md` deixa a decisão para a #54 (ligar a restrição de user namespaces só no instalado). Remover agora mudaria o comportamento de `bwrap` e `podman` sem prova |

## Como funciona

1. **Módulo do Calamares** `iso/config/includes.chroot/etc/calamares/modules/shellprocess_danos-limpeza.conf`: `shellprocess` com `dontChroot: false` (roda no sistema instalado) que chama `/usr/lib/danos/instalador/limpar-live`.
2. **Hook `0260-instalador-limpeza`** (faixa 0260 a 0269 desta rodada): confere que o `settings.conf` próprio do DanOS (#46) declara a instância `danos-limpeza` e tem `shellprocess@danos-limpeza` uma única vez na sequência `exec`, **logo depois de `packages`** (depois de `users`, antes de `umount`). O hook não escreve no `settings.conf` (a sequência tem um único dono). Imprime no log da build o `settings.conf` e os `modules/*.conf`, e reprova a build se: a instância ou a linha faltar ou repetir, a ordem ficar errada, ou o `users.conf` perder `doAutologin: false` ou `setRootPassword: false`.
3. **Simulação na imagem:** o hook roda o script com `DANOS_LIMPEZA_SIMULAR=1` (`apt-get -s purge`). Se o apt levasse junto qualquer pacote que não seja do live (um metapacote que dependa do `casper`, por exemplo), a build reprova. É o teste de "nada essencial depende deles" feito na própria imagem do CI.
4. **Script `limpar-live`:** faz a simulação de novo no sistema instalado antes de remover (se aparecer pacote de fora, para sem remover nada), remove, e confere. Pacote ausente não é erro. Qualquer outra falha (apt, conta sem senha, `NOPASSWD`, pacote que ficou, `/etc/casper.conf` que sobrou) **para a instalação** com a mensagem no log do Calamares. No fim o script apaga a si mesmo e a configuração do Calamares do DanOS.

O `settings.conf` próprio (#46) já liga o passo, antes do `danos-gpu` e do `initramfs` (o initramfs do sistema novo nasce sem o `casper`). O `limpar-live` não roda `autoremove` (arriscado num sistema recém-instalado); o módulo `packages`, que roda antes, já roda o dele (comportamento do Calamares).

## Testes

- **CI (`tests/iso/limpeza-live.bats`, T-LIMP-01 a 35):** o hook sobre um `settings.conf` de teste (inserção, idempotência, ordem, base que mudou, `doAutologin` ligado, simulação que reprova) e o script sobre um rootfs de mentira com `dpkg-query` e `apt-get` de mentira (purge, `rc`, pacote ausente, apt que falha, pacote que fica, atalho, painel, menu de aplicativos e desvio do dpkg (T-LIMP-33, 34), configuração do Calamares do DanOS (T-LIMP-35), autologin, conta sem senha, `/etc/shadow` ilegível, `NOPASSWD`, `storage.conf` do Podman, `/home` intocada).
- **CI (build da ISO):** o hook `0260` roda na imagem real: imprime a configuração da base e simula a remoção.
- **Fora do CI (VM, #13/#212 e a lista única de hardware real):** a instalação de ponta a ponta. Roteiro:
  1. Instale a ISO numa VM UEFI e noutra BIOS, apagando o disco, com usuário `ana` e senha.
  2. No log da sessão do Calamares (`/root/.cache/calamares/session.log` no live, antes de reiniciar: o Calamares roda como root; no instalado, `/var/log/danos-installer/calamares-session.log`), confira `limpar-live: limpeza concluida`.
  3. Reinicie. A tela de login (SDDM) **pede senha** e não entra sozinha (T-INS-06).
  4. `getent passwd | awk -F: '$3>=1000'` lista só `ana`. `sudo awk -F: '$2==""' /etc/shadow` não lista nada.
  5. `dpkg -l | grep -E 'calamares|casper|^ii +live-'` não lista nada. Não há "Instalar DanOS" no desktop, no painel nem no menu de aplicativos (`dpkg-divert --list '*calamares*'` não lista nada), e `/etc/calamares` não existe.
  6. `sudo apt update && sudo apt full-upgrade` roda sem erro e o sistema reinicia (o `initramfs` foi refeito sem o `casper`).
  7. Repita com "login automático" marcado na tela de usuário: entra como `ana` (a limpeza não pode tirar a escolha da pessoa).

## Riscos e o que não foi verificado

- O settings.conf e os módulos da base foram lidos no `.deb`; a ordem real e o painel do live (onde o atalho aparece) só se confirmam na VM. O log do hook `0260` na build mostra a configuração da imagem.
- A entrada do instalador no painel só é removida se vier na lista `launchers=` do `appletsrc`. Se o live a puser em outro lugar, a entrada aponta para um `.desktop` que não existe mais e some sozinha, mas fica registrada para a VM.
- O `settings.conf` da base (impresso no log da build) ainda tem os módulos de seleção de pacotes do Ubuntu, com `snap-seed-glue-emb` num `contextualprocess`. Não é desta issue: a configuração própria da #46 os tira (RF32).
- O `casper` sai do `initramfs`: `update-initramfs` roda pelo gatilho do dpkg e pode levar alguns segundos a mais na instalação.
