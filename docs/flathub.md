# Flathub e Discover com Flatpak

Issue #57 (RF24, T-DEV-04). A ISO traz o Flatpak com o **Flathub registrado no sistema** e o **Discover com o backend Flatpak**, sem Snap. Nenhum runtime ou app é baixado na build.

## O que a ISO faz

| Peça | Onde | Papel |
|---|---|---|
| `flatpak` (1.16.6) | `dev.list.chroot` | O comando e a biblioteca. |
| `plasma-discover-backend-flatpak` | `desktop.list.chroot` | Mostra, instala e atualiza apps do Flathub no Discover. |
| `xdg-desktop-portal-kde` | `desktop.list.chroot` (a base já o traz) | Portal do KDE: tema claro/escuro e seletores de arquivo para apps em sandbox (#35). |
| `/usr/share/danos/flathub.flatpakrepo` | `includes.chroot` | Arquivo oficial do Flathub, com a chave GPG embutida. |
| `danos-flathub.service` | `includes.chroot` | Unit de primeira execução: `flatpak remote-add --system --if-not-exists flathub /usr/share/danos/flathub.flatpakrepo`. |
| Hook `0200-flathub` | `iso/config/hooks/normal/` | Confere tudo e habilita a unit. Reprova a build se algo faltar. |
| `plasma-discover-backend-snap` | `purge.list` | Sai da ISO: ele traria a loja do Snap ao Discover (RF32). |

O hook `0100-flathub` foi removido. Ele rodava `flatpak remote-add ... || true` dentro do chroot e a falha sumia. A parte do Snap dele (`apt-get purge snapd`) já está coberta pelo `iso/config/purge.list` (linha `snapd`), pela preferência `nosnap.pref` e pela conferência do `scripts/build-iso.sh` (o `snapd` não pode estar instalado e o `apt` precisa recusá-lo), todas da #22.

## Como o remoto entra (decisão da #57)

A spec dava duas opções: arquivo em `/etc/flatpak/remotes.d/` ou unit de primeira execução. Ficou a **unit**, porque funciona em qualquer versão do Flatpak e eu não consegui confirmar o suporte a `.flatpakrepo` em `remotes.d` na 1.16.6 do Ubuntu 26.04.

- A unit roda no **live** e no **sistema instalado** (o Calamares copia o `multi-user.target.wants` do squashfs). Roda uma vez por sistema: o `ExecStartPost` grava `/var/lib/danos/flathub-registrado` só se o `remote-add` deu certo (a marca não está no squashfs, então o sistema instalado registra o remoto no próprio primeiro boot). Se falhar, a unit fica `failed` (o boot segue; `journalctl -u danos-flathub.service` mostra o motivo), não há marca e o boot seguinte tenta de novo; para tentar na hora: `sudo systemctl restart danos-flathub.service`. Quem remove o Flathub com `flatpak remote-delete` não o vê voltar. `--if-not-exists` só protege o caso de o remoto já existir.
- **Não depende de rede**: o `flatpak remote-add` lê o arquivo local, que já traz a URL (`https://dl.flathub.org/repo/`) e a chave GPG. A rede só é usada quando o Discover ou o `flatpak` listam ou baixam apps. A unit não tem `After=network-online.target`. O boot-test (QEMU) confere no boot real que o remoto existe e que a unit terminou com `Result=success`.
- Escopo `--system`, para o Discover e todos os usuários enxergarem.

## Origem e hash do `flathub.flatpakrepo`

- Origem: `https://dl.flathub.org/repo/flathub.flatpakrepo` (baixado em 2026-12-20).
- SHA-256: `3371dd250e61d9e1633630073fefda153cd4426f72f4afa0c3373ae2e8fea03a`.
- Chave GPG embutida: "Flathub Repo Signing Key", impressão digital `6E5C05D979C76DAF93C081354184DD4D907A7CAE` (subchave de assinatura `54A6CDDD8919FB204200D8AC562702E9E3ED7EE8`).

O hook e o teste `tests/iso/flathub.bats` comparam o hash e a impressão digital. Se o Flathub trocar o arquivo ou a chave, a build falha de propósito. Nesse caso: baixe o arquivo novo, confira a chave na página oficial (`https://flathub.org/setup`), e atualize o arquivo, o `SHA256_ESPERADO` do hook, o teste e este documento.

## Padrões que o dono pode mudar

Estas escolhas foram feitas na pergunta ao DanOSeiro e podem ser revistas:

1. **Flathub inteiro**, não só apps verificados (é o que o RF24 pede: "Flathub habilitado"). Para filtrar, o caminho é um arquivo de filtro aplicado ao remoto (`flatpak remote-modify --filter=<arquivo>`), mantido por nós.
2. **Prioridade entre `.deb` e Flatpak no Discover: nenhuma**. Quando o mesmo app existe nas duas origens (ex.: Firefox, que vem em `.deb` da Mozilla e existe como `org.mozilla.firefox`), o Discover lista as duas e o usuário escolhe. Nada é escondido nem rebaixado.

## Medição de tamanho e rede

- **Tamanho** na `main` e neste PR: a ISO sai com **3,38 GiB** nos dois (CI, job `build`), porque `flatpak` e o backend já estavam nas listas. Em relação à base do Kubuntu (índices do Ubuntu `resolute` e `resolute-updates`, pacotes que a ISO base do Kubuntu 26.04.1 não traz, `Installed-Size`): `flatpak` 6124 KiB, `libflatpak0` 820, `libostree-1-1` 944, `plasma-discover-backend-flatpak` 779, `libmalcontent-0-0` 136, `libmalcontent-common` 62, `libcomposefs1` 89, `xdg-dbus-proxy` 75. Total: **9029 KiB (cerca de 8,8 MiB, 0,009 GiB), 8 pacotes**, abaixo da folga de 0,12 GiB. A saída do `plasma-discover-backend-snap` devolve cerca de 0,3 MiB. O número real fica no resumo do job `build` do `build-iso`.
- **Portas de rede**: nenhuma. O Flatpak usa D-Bus (o `flatpak-system-helper` é ativado sob demanda) e conexões de saída HTTPS para `dl.flathub.org`. Nenhum serviço novo escuta TCP ou UDP; o firewall (`0175`) continua sem regra de entrada, e o boot-test continua reprovando porta aberta.
- **Telemetria**: nenhuma adicionada. O Flatpak e o Discover só falam com `dl.flathub.org` quando o usuário (ou a checagem de atualizações do Discover) pede.
- **Versões**: o `plasma-discover-backend-flatpak` do `resolute-updates` (6.6.7) exige o `plasma-discover` da mesma versão; o `apt` da build já escolhe o conjunto 6.6.7 (o `plasma-discover` está na `desktop.list.chroot`).

## Apps em sandbox como usuário comum (bwrap e AppArmor)

O Flatpak roda cada app dentro do `bwrap`, que cria um user namespace. A chave `kernel.apparmor_restrict_unprivileged_userns=1` o nega a quem não tem perfil do AppArmor com a regra `userns`.

**Medido no CI deste PR** (job `boot-test`, BIOS e UEFI, ISO da base atual, usuário uid 1000): `DANOS-FLATPAK ... bwrap=ok userns_restrito=0`. Ou seja, na base atual a chave vem em 0 e o `bwrap --unshare-user` funciona para o usuário comum: o Flatpak consegue criar a sandbox. Não rodei um app Flatpak de fato (não há rede nem app na ISO do CI; a prova é o `bwrap` que o Flatpak usa).

**Conflito com a #204 (hardening, aberto):** ela fixa a chave em 1 e mediu no CI `bwrap=negado` (`bwrap: Creating new namespace failed: Permission denied`, sem perfil `bwrap-userns-restrict` nem `flatpak` carregado). Com a #204 mesclada antes do perfil do AppArmor do `bwrap` (#54), **um app Flatpak instalado deixa de abrir para o usuário comum**. A ordem segura é o perfil (#54) entrar antes ou junto da #204. Este PR não cria o perfil, para não decidir a política de segurança aqui. O campo `bwrap=` da sonda fica só no log; depois da #54 ele deve continuar `ok` com `userns_restrito=1`, e pode virar critério do `boot-test`.
## Como adicionar outros remotos

Para todo o sistema (precisa de administrador, aparece no Discover):

```sh
sudo flatpak remote-add --system --if-not-exists <nome> <url-ou-arquivo.flatpakrepo>
flatpak remotes --system
```

Só para o seu usuário: `flatpak remote-add --user --if-not-exists <nome> <url>`. Remover: `sudo flatpak remote-delete --system <nome>`. Confie apenas em remotos cuja chave GPG você conferiu na página do projeto. Apps do Flathub são de terceiros, com licenças variadas (veja `THIRD-PARTY.md`).

## Testes no CI

- `tests/iso/flathub.bats` (job `tests`): o hook sobre um rootfs de mentira (passa e é idempotente; reprova sem `flatpak`, sem o backend Flatpak, com o backend Snap, sem o portal do KDE, sem o `.flatpakrepo`, com o `.flatpakrepo` alterado, sem a unit ou sem `--system`) e confere os arquivos reais: hash, impressão digital, unit sem rede, nenhum `remote-add` nem `|| true` nos hooks, listas e `purge.list`.
- Na build (`build-iso`): o hook `0200-flathub` roda no chroot e reprova a ISO se faltar o remoto (arquivo, hash, unit) ou o backend. O `check-packages.sh` confere que `xdg-desktop-portal-kde` existe no índice da base.
- No `boot-test` (BIOS e UEFI): a sonda escreve `DANOS-FLATPAK remoto=ok unit=success backend=ok portal=ok bwrap=<ok|negado|ausente|sem-usuario>`. O campo `bwrap` só vai para o log (ver "Apps em sandbox como usuário comum"). O teste reprova com `flatpak-sem-sonda`, `flatpak-incompleto` ou `flathub-ausente`.

## Roteiro de teste na VM (T-DEV-04 e critérios de aceite)

Não faz parte do CI, porque precisa de rede e de uma sessão real:

1. Boot do live e do sistema instalado: `flatpak remotes --system` lista `flathub`; `systemctl status danos-flathub.service` mostra `active (exited)`.
2. Discover: abra o Discover, busque um app pequeno (ex.: `org.gnome.Calculator`) e instale. O Discover deve oferecer a instalação do runtime junto. Depois, em "Atualizações", confira que o Flathub aparece como fonte.
3. Atualização: `flatpak update` (ou o Discover) conclui sem erro.
4. Tema (se o app não abrir com `bwrap: Creating new namespace failed`, a restrição de user namespaces da #204 está ativa sem o perfil da #54: registre): com o app aberto, troque o tema claro/escuro (`danos-appearance` ou Configurações). O app deve seguir (portal `org.freedesktop.appearance`). Se não seguir, abra uma issue com a captura; a integração depende do portal do KDE e do `xdg-desktop-portal` da base.
5. Sem rede: boot sem rede, `flatpak remotes --system` ainda lista `flathub`.
6. Sem Snap: nenhuma fonte "Snap" no Discover.

Os critérios de aceite "Discover instala e atualiza" e "o app respeita o tema" **dependem desse teste na VM** e ficam como pendentes até o dono rodar o roteiro; por isso o PR usa `Parte de #57`.
