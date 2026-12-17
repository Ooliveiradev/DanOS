# ADR 0003: Base do Ubuntu e versão do Plasma

- **Status:** aceito
- **Data da proposta:** 2026-12-17
- **Data da decisão:** 2026-12-17
- **Decisão:** **B1, Kubuntu 26.04.1 LTS com Plasma 6.6.6**, como base da v0.1 e da v0.2. A sessão é **somente Wayland**, sem X11. Decidido pelo coordenador do projeto, com autorização do mantenedor.
- **Issue:** #12. Depende da decisão do ADR 0002 (PR #123: **O3**, remasterizar a ISO oficial do Kubuntu).

## Contexto
Com a O3, a base do DanOS é **a versão da ISO do Kubuntu usada como origem**. Não existe combinação "Ubuntu 24.04 com Plasma 6" sem uma fonte extra de pacotes. A escolha é, então, entre duas ISOs oficiais:

| | Kubuntu 24.04 LTS (noble) | Kubuntu 26.04 LTS (resolute) |
|---|---|---|
| ISO mais recente | `kubuntu-24.04.5-desktop-amd64.iso`, 5,08 GiB | `kubuntu-26.04.1-desktop-amd64.iso`, 4,72 GiB |
| SHA-256 (do `SHA256SUMS` oficial, abreviado: 8 primeiros e 5 últimos caracteres) | `ae59e59c…5c1d6` | `831e4d4b…3090b8` |
| Pacotes na ISO (manifesto) | 2139 | 2283 |

## Dados verificados
Fontes: manifestos das ISOs em `cdimage.ubuntu.com/kubuntu/releases/<versão>/release/`, índice `Packages.gz` dos repositórios `noble*` e `resolute*` do arquivo do Ubuntu, notas oficiais do Kubuntu 26.04 e página de download do kubuntu.org.

### Desktop e sistema
| Componente | 24.04 (na ISO) | 26.04 (na ISO) |
|---|---|---|
| `plasma-desktop` / `plasma-workspace` | **5.27.12** | **6.6.6** (6.6.7 em `resolute-updates`) |
| `kwin-wayland` | 5.27.11 | 6.6.6 |
| Sessão X11 | `kwin-x11` e `xserver-xorg-core` na ISO | **sem sessão X11 na ISO**: `plasma-session-x11` está no arquivo, mas não é instalado nem suportado pela equipe do Kubuntu (notas oficiais) |
| Qt / KDE Frameworks | Qt 5 / KF 5.115 (arquivo: `extra-cmake-modules` 5.115) | Qt 6.10.2 / KF 6.24 (notas oficiais; arquivo: `libkf6config-bin` 6.24). Qt 5 e KF5 ainda no arquivo para apps não portados |
| `sddm` | 0.20.0 | 0.21.0 |
| `calamares` | 3.3.5 | 3.3.14 |
| Kernel na ISO | 7.0.0-31 (HWE) | 7.0.0-30 |
| `linux-firmware` (arquivo) | 20240318 | 20260319 |
| `shim-signed` / `grub-efi-amd64-signed` | 1.58 / 2.12 | 1.59 / 2.14 |
| `sudo` e utilitários base | tradicionais | `sudo-rs` e `rust-coreutils` por padrão (notas oficiais) |

### Ferramentas de desenvolvimento (arquivo)
| Pacote | 24.04 | 26.04 |
|---|---|---|
| Python | 3.12 | 3.14 |
| Node.js | 18 (fim de vida em 30/04/2025) | 22 (fim de vida em 30/04/2027) |
| Go | 1.22 | 1.26 |
| Rust | 1.75 | 1.93 |
| Podman / Distrobox | 4.9.3 / 1.7.0 | 5.7.0 / 1.8.2.4 |
| Neovim | 0.9.5 | 0.11.6 |

### Pacotes que só existem em uma das bases
| Só no 24.04 | Só no 26.04 |
|---|---|
| `touchegg`, `plasma-workspace-wayland`, `nvidia-driver-550` | `libplasma-dev`, `qt6-style-kvantum`, `libkirigami-dev`, `qml6-module-org-kde-kirigami`, `btrfs-assistant`, `starship`, `plasma-session-wayland` |

### Suporte
| | Kubuntu 24.04 | Kubuntu 26.04 |
|---|---|---|
| Fim do suporte do *flavour* (KDE, Calamares, configs) | **abril de 2027** | **abril de 2029** |
| Base Ubuntu (pacotes de `main`) | 5 anos de suporte padrão da LTS | 5 anos de suporte padrão da LTS |

Os *flavours* do Ubuntu têm **3 anos** de suporte (**a confirmar** em `wiki.ubuntu.com/Releases`, que lista o fim de suporte de cada *flavour*; esta revisão não conseguiu abrir a página). O calendário do Node.js vem de `github.com/nodejs/Release` (`schedule.json`). A página de download do kubuntu.org dá o suporte do 24.04 até abril de 2027 e o do 26.04 até abril de 2029. Os pacotes do Plasma estão em `universe` (componente visto no `Packages.gz` do arquivo; **a confirmar** na política em `wiki.ubuntu.com/Kubuntu` ou nas notas do Kubuntu quanto à manutenção pela comunidade), então o desktop segue o prazo do *flavour*, e não o de 5 anos da base. **Em dezembro de 2026, o 24.04 tem cerca de 4 meses de suporte de desktop pela frente.**

## Impacto no trabalho do tema
- **#30 e #31 (Plasma Style vidro e sólido) e #32 (Look and Feel):** a especificação foi escrita e verificada contra a documentação do Plasma 6 (`metadata.json` com `X-Plasma-API`, pasta `translucent/`, `plasmarc`, efeito de blur do KWin 6). Não verifiquei o quanto do formato vale igual no 5.27. Escolher o 24.04 obriga a refazer o teste de decisão da #30 no Plasma 5, e a refazê-lo de novo na migração para o 6. `libplasma-dev` (para quem desenvolve widgets e efeitos) só existe no 26.04.
- **#35 (`danos-appearance`, já mesclado):** usa `kwriteconfig6` e cai para `kwriteconfig5` se faltar. Funciona nas duas bases, mas só foi pensado e testado para o Plasma 6.
- **#29 (esquemas de cores):** o formato `.colors` é o mesmo nas duas.
- **#2 (épico desktop):** no 26.04 a sessão é só Wayland. As promessas de "sessão X11 disponível" foram revistas neste PR.
- **Guia `docs/git-ssh-gpg.md`:** o roteiro de teste pede verificar "em Wayland **e** em X11". Como o DanOS é somente Wayland, o passo em X11 sai do roteiro (consequência abaixo).

## Alternativas
| ID | Alternativa | Observação |
|---|---|---|
| B1 | **Kubuntu 26.04 (Plasma 6.6)** | Base atual da O3 no spike (comprovada no CI). |
| B2 | Kubuntu 24.04 (Plasma 5.27) | Suporte do desktop termina em abril de 2027. O tema teria de ser testado e ajustado para o Plasma 5, e de novo na migração para o 6. |
| B3 | Ubuntu 24.04 com Plasma 6 de PPA de backports | Não verificada. Adiciona uma fonte externa à cadeia de confiança e conflita com a O3, que parte de uma ISO oficial. Fora do escopo. |

## Matriz de decisão (0 = ruim, 3 = ótimo)
| Critério | B1: 26.04 / Plasma 6.6 | B2: 24.04 / Plasma 5.27 |
|---|---|---|
| 1. Tempo de suporte do desktop | **3** (até abril de 2029) | 0 (até abril de 2027) |
| 2. Adequação ao tema já especificado (#29 a #32, #35) | **3** | 1 (exige reescrita para Plasma 5 e depois de volta) |
| 3. Suporte a hardware recente (kernel e firmware) | **3** (firmware de 2026) | 2 (kernel HWE 7.0, firmware de 2024) |
| 4. Ferramentas de desenvolvimento | **2** (Python 3.14, Go 1.26, Rust 1.93; o Node 22 do arquivo também chega ao fim de vida em abril de 2027) | 1 (Node 18 já fora do ciclo de suporte do projeto Node.js) |
| 5. Maturidade e relatos de problemas | 2 (série nova; as notas do Kubuntu alertam para falhas visuais ao **atualizar** de versões anteriores, não em instalação limpa) | **3** (série com 5 *point releases*) |
| 6. Compatibilidade com o legado (X11, apps Qt 5) | 1 (sem sessão X11 suportada; Qt 5 ainda no arquivo) | **3** |
| 7. Comprovação no nosso CI | **3** (BIOS, UEFI e Secure Boot no spike da O3) | 0 (não testada) |
| **Total** | **17** | **10** |

## Recomendação
**B1: Kubuntu 26.04.1 LTS com Plasma 6.6** como base da v0.1 e da v0.2.

Motivos, em ordem de peso:
1. O desktop do 24.04 perde suporte em **abril de 2027**, antes de o DanOS ter uma v1.0. Uma distro nova não deveria nascer com 4 meses de suporte restantes.
2. Todo o tema especificado e o `danos-appearance` já mesclado assumem Plasma 6.
3. É a base já comprovada no CI pela O3.

Contrapartidas a assumir:
- **Node.js do arquivo** chega ao fim de vida antes da base (abril de 2027). Versões de Node para desenvolvimento devem vir do `danos-dev` (#56), não do `apt`.
- **Sem sessão X11.** Decidido: o DanOS é **somente Wayland**. O pacote `plasma-session-x11` não é instalado nem oferecido. Aplicativos X11 continuam rodando via XWayland.
- **`sudo-rs` e `rust-coreutils`** são padrão no 26.04. Os scripts do DanOS devem usar só opções POSIX e GNU comuns e ser testados na base. Qualquer incompatibilidade encontrada vira issue.

## Consequências da decisão (B1 aceita)
- **Feito neste PR:** `docs/01-visao.md` e `docs/10-glossario.md` passam a dizer que a sessão é somente Wayland, sem X11, com apps X11 via XWayland. `docs/01-visao.md` também registra a base Kubuntu 26.04 LTS.
- **`sudo-rs` e `rust-coreutils`:** são padrão no 26.04. Os scripts do DanOS usam só opções POSIX e GNU comuns e precisam ser testados na base. Qualquer incompatibilidade com `sudo` ou com os utilitários base vira issue, com o comando exato que falhou.
- **Node.js via `danos-dev` (#56):** o Node 22 do arquivo chega ao fim de vida em 30/04/2027, antes da base. O guia do usuário e o `danos-dev` devem instalar o Node de desenvolvimento pelo `danos-dev`, e não pelo `apt`.
- **A fazer em PRs seguintes:**
  - Remover o aviso do Plasma 5.27 em `docs/03-arquitetura.md` (seção "Pontos de atenção").
  - O roteiro de teste de `docs/git-ssh-gpg.md` deixa de pedir verificação em X11.
  - Trocar `ubuntu:24.04` por `ubuntu:26.04` no exemplo do Distrobox em `docs/09-guia-usuario.md`.
  - A política de suporte em `docs/08-releases.md` passa a citar o ciclo de 3 anos do *flavour* (até abril de 2029) e prever a migração para a próxima LTS do Kubuntu (28.04) dentro desse prazo.
  - Revisar as menções a X11 que restam nas especificações de issues: C7 (`danos-appearance` "em Wayland e X11"), C13 (SDDM "Plasma X11 listado"), G5 (HiDPI, onde XWayland continua válido) e os épicos de tema e hardware.
- `docs/02-requisitos.md`: nenhum requisito muda.

## Pontos em aberto
- O comportamento do vidro fosco (#30) no Plasma 6.6 ainda precisa do teste de decisão em VM.
- A data exata de fim de suporte de cada *flavour* deve ser conferida de novo no momento de cada release do DanOS.
