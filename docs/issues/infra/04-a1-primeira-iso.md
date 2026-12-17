---
key: A1
size: L
---
**Épico:** {{EA}}
**Requisitos:** RF01, RF02, RNF05
**Dependências:** {{A11}}, {{A2}}

## Problema
O esqueleto de `iso/` nunca produziu uma ISO. O primeiro CI (PR #90) falhou no `lb config` e a inspeção do índice de pacotes mostrou outros defeitos que o build revelaria um por um.

## Defeitos já confirmados (corrigir antes de rodar o build)
| Onde | Problema | Correção |
|---|---|---|
| `iso/auto/config` | `--bootloaders` e `--updates` não existem no `live-build` 3.x. | Depende da ferramenta escolhida em {{A11}}. |
| `desktop.list.chroot` | `discover` é **outro pacote** (detecção de hardware, v2.1.2), não o Discover do KDE. | Usar `plasma-discover`. |
| `desktop.list.chroot` | `spectacle` não existe. | Usar `kde-spectacle`. |
| `desktop.list.chroot` | `calamares-settings-ubuntu` não existe em 24.04 nem em 26.04. | Criar configurações próprias do Calamares ({{D1}}, {{D2}}). Existe `calamares-settings-kubuntu`, mas tem a marca Kubuntu. |
| `desktop.list.chroot` | `firefox` é um pacote que instala o Snap. | Resolver em {{B2}}. Não incluir `firefox` até lá. |
| `build-iso.sh` | O script instala `live-build` do Ubuntu 24.04 do contêiner, e não está provado que o layout de `iso/` funcione nessa série. | Decidido em {{A11}}. |

Pacotes **confirmados no índice do 24.04** (os de `desktop` e `dev` listados no esqueleto, exceto os da tabela acima): `kde-plasma-desktop`, `sddm`, `plasma-nm`, `plasma-pa`, `pipewire`, `pipewire-pulse`, `wireplumber`, `bluez`, `network-manager`, `konsole`, `dolphin`, `kate`, `ark`, `plasma-discover-backend-flatpak`, `fonts-inter`, `fonts-jetbrains-mono`, `distrobox`, `podman`, `neovim`, `fd-find`, `ripgrep`, `tmux`, `zsh`, `jq`, `flatpak`. No 26.04 foram conferidos: `kde-plasma-desktop`, `sddm`, `plasma-discover`, `kde-spectacle`, `fonts-inter`, `distrobox`, `podman`, `neovim`, `fd-find`, `ripgrep`, `flatpak`. **Os demais precisam ser revalidados contra a base escolhida** (tarefa abaixo).

## Escopo
Fazer o workflow `build-iso` terminar com sucesso e produzir uma ISO que inicia no QEMU. Não inclui otimizar tamanho ou tempo.

## Tarefas
- [ ] Aplicar as correções da tabela e as definidas em {{A11}}
- [ ] Criar `scripts/check-packages.sh`, que baixa o índice `Packages.gz` da base escolhida e falha se algum pacote das listas de `iso/config/package-lists/` não existir (roda no CI)
- [ ] Rodar o build no CI e registrar cada erro e correção em um comentário da issue
- [ ] Anexar a ISO como artefato (retenção de 14 dias). Ao fazer isso, **reavaliar `actions/upload-artifact`**: hoje está na v4 (runtime Node 20, que o runner força para Node 24) e a v7 foi avaliada e fechada como desnecessária enquanto o build não chega ao upload
- [ ] **Reativar o gatilho de `pull_request` no `build-iso`** com `paths` restritos a `iso/**`, `scripts/build-iso.sh` e o próprio workflow (hoje o workflow é só manual)
- [ ] Iniciar a ISO no QEMU em UEFI (OVMF) e em BIOS, registrando capturas de tela
- [ ] Registrar o tamanho da ISO, o tempo de build e o espaço em disco usado
- [ ] Abrir issues para cada problema que não caiba nesta (tamanho, RAM, boot)

## Critérios de aceite
- [ ] Workflow `build-iso` verde em `main`
- [ ] ISO inicia em QEMU UEFI e BIOS até a tela do desktop live
- [ ] Números de tamanho e tempo registrados na issue

## Riscos
- O build pode exceder o disco do runner. Medir (`df -h`) e registrar em {{A4}}.
- Pode ser necessário dividir esta issue depois do spike: se a ferramenta escolhida mudar o escopo, quebrar em "pipeline" e "conteúdo".
