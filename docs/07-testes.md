# DanOS: Plano de testes

## Ambientes
| Sigla | Ambiente | Uso |
|---|---|---|
| VM-UEFI | QEMU/KVM com OVMF, 2 vCPU, 4 GiB RAM, GPU virtio | Teste padrão de cada build. |
| VM-BIOS | QEMU com BIOS legada | Compatibilidade. |
| VM-SB | QEMU com OVMF Secure Boot | RF05 (v0.2). |
| VM-NOGPU | QEMU com GPU sem 3D (`-vga std`) | RF14. |
| HW-INTEL | Notebook com Intel 10ª geração ou mais nova, SSD | Desempenho (RNF03, RNF04). |
| HW-AMD | Máquina com GPU AMD | Compatibilidade de drivers. |
| HW-NVIDIA | Máquina com GPU NVIDIA | RF06. |

Cada release roda a matriz completa. Cada PR roda ao menos VM-UEFI.

## Casos de teste

### Build e boot
| ID | Caso | Requisito | Esperado |
|---|---|---|---|
| T-BLD-01 | `scripts/build-iso.sh` em ambiente limpo | RF01 | Gera ISO, código 0. |
| T-BLD-02 | Tamanho da ISO | RNF02 | Menor que 3,5 GiB. |
| T-BLD-03 | Boot da ISO em UEFI e BIOS | RF02 | Chega ao desktop live. |
| T-BLD-04 | `snap` não instalado (#22: na build, `apt-get install --dry-run snapd` é recusado com "no installation candidate"; no `boot-test`, a sonda `DANOS-NAVEGADOR`) | RF32 | `command -v snap` vazio, pacote `snapd` ausente e `snap=ausente snapd=ausente` no log serial. |
| T-BLD-08 | Firefox sem Snap (`tests/iso/firefox-mozilla.bats` e `mozilla-key.bats`, T-FFMOZ-01 a 22 e T-MOZKEY-01 a 09; hook `0105-firefox-mozilla`; `boot-test`) | RF31, RF32 | A chave da Mozilla só entra com a impressão digital registrada; o `firefox` instalado vem de `packages.mozilla.org`; políticas sem telemetria; navegador padrão `firefox.desktop`. No `boot-test`: `DANOS-NAVEGADOR firefox=<versão> mantenedor=Mozilla snap=ausente snapd=ausente padrao=firefox.desktop politicas=ok abre=ok`, e a versão do Firefox vai para a linha `RESULT`. |
| T-BLD-09 | Medição no CI (`tests/iso/measure.bats`, T-MEASURE-01 a 18; job `measure` do `build-iso`; `docs/medicao.md`) | RNF01, RNF02, RNF03 | Reprova se a ISO tiver 3,5 GiB ou mais ou se a RAM em repouso subir mais de 5% sobre a `main`; boot só avisa. Resumo do job com tabela, variação e top 10 por RSS; artefato `danos-measure`. Valores de RAM e boot da VM são tendência, não as metas de hardware real. |
| T-BLD-05 | `scripts/check-packages.sh` (`tests/iso/`, T-ISO-01 a T-ISO-06) | RF01 | Reprova pacote ausente na base, proibido (`firefox`, `discover`) ou lista vazia. |
| T-BLD-06 | Job `boot-test` do `build-iso` (`scripts/boot-test.sh`) | RF02 | Em BIOS e UEFI, log serial com `graphical.target`, `DANOS-BOOT-MARKER`, `Welcome to DanOS` e `DANOS-SESSION plasmashell=1 prompt=0`, e captura de tela não vazia. |
| T-BLD-07 | Marca em texto (`tests/iso/marca.bats`, T-MARCA-01 a T-MARCA-18; `scripts/check-brand.sh` na build e na ISO final; `Welcome to DanOS` no `boot-test`) | RF01 | Sem Ubuntu/Kubuntu em texto no menu de boot, rótulo, `.disk/`, `os-release`, `lsb-release`, `issue`, motd, nome de máquina, sessão live, Calamares e texto dos atalhos `.desktop`; `ID_LIKE` mantém `ubuntu`; licenças e `TRADEMARKS.md` preservados. Arte com Ubuntu no nome é só listada (PENDENTE, #40). No `boot-test`, a sonda `DANOS-SESSION` confirma o Plasma no ar sem a tela Try/Install do Kubuntu (`kubuntu-installer-prompt` removido). |
| T-BLD-10 | Idiomas e teclados (`tests/iso/idiomas.bats`, T-IDIOMA-01 a 38; hook `0270-idiomas`; `scripts/locale-tree.sh`; sonda `DANOS-IDIOMA` no `boot-test`; `docs/idiomas-teclados.md`) | RNF07 | Reprova a build sem o locale pt_BR ou en_US, sem tradução pt_BR do KDE, sem dicionário hunspell, sem Firefox pt-BR ou sem os layouts `br` (com `ç`) e `us` (`intl`). O menu de boot tem Português (Brasil), ABNT2 (padrão) e English (US); o `boot-test` exige `LANG=pt_BR.UTF-8` e layout `br` na entrada padrão. |

### Instalador
| ID | Caso | Requisito | Esperado |
|---|---|---|---|
| T-INS-01 | Instalação apagando o disco (UEFI) | RF03 | Sistema instalado reinicia no DanOS. No CI: configuração própria conferida (`tests/iso/instalador-calamares.bats`, T-CAL-01 a 30, e hook `0300`); a instalação inteira é na VM, roteiro em `instalador-calamares.md`. |
| T-INS-02 | Instalação em BIOS | RF03 | Idem. |
| T-INS-03 | Instalação com LUKS | RF04 | Pede senha no boot. |
| T-INS-04 | Instalação com Secure Boot ligado | RF05 | Boot funciona, `mokutil --sb-state` = enabled. |
| T-INS-05 | Detecção de NVIDIA | RF06 | Driver proprietário carregado (`nvidia-smi`). Automático no CI sem GPU: detecção por `lspci` (`tests/iso/nvidia-driver.bats`, hook `0290`), `ubuntu-drivers list` com NVIDIA simulada no chroot da build, etapa do Calamares conferida. Com NVIDIA real (com e sem Secure Boot): roteiro em `docs/nvidia.md` (#212). |
| T-INS-06 | Sem senha padrão | RNF06 | Login só com a senha criada na instalação. No CI: `users.conf` sem login automático, sem senha de root, senha mínima de 8 e sem senha padrão (T-CAL-14 e 15, hook `0300`); o login real é na VM. |
| T-INS-06 | Sem senha padrão | RNF06 | Login só com a senha criada na instalação. |
| T-INS-07 | Sem usuário live, login automático do live, Calamares e `casper` no instalado (#28) | RF03, RNF06 | Roteiro em `instalador-limpeza.md`; no CI, `tests/iso/limpeza-live.bats` (T-LIMP-*) e a simulação do hook `0260`. |

### Aparência
| ID | Caso | Requisito | Esperado |
|---|---|---|---|
| T-APP-01 | `danos-appearance dark` e `light` | RF11 | Troca imediata, sem logout. |
| T-APP-02 | `danos-appearance blur off` | RF12 | Painel e menus opacos, plugin de blur desativado. |
| T-APP-03 | `danos-appearance blur on` | RF10 | Blur visível sobre o papel de parede. |
| T-APP-04 | Persistência após reiniciar | RF11, RF12 | Estado preservado (`~/.config/danos/appearance.conf`). |
| T-APP-05 | VM sem 3D | RF14 | Inicia com blur desligado. |
| T-APP-06 | Contraste | Design | Pares de texto com razão maior ou igual a 4,5:1. |
| T-KCM-01 | Motor do KCM contra um dublê do CLI (`ctest`, sem Plasma) | RF13 | Lê `status`, chama `dark`/`light`/`blur`, Desfazer restaura, janela expira, erros do CLI aparecem. |
| T-KCM-02 | Módulo em Configurações do Sistema (manual, Plasma real) | RF13 | Roteiro em `kcm/appearance/README.md`. |

### Ambiente de desenvolvimento
| ID | Caso | Requisito | Esperado |
|---|---|---|---|
| T-DEV-01 | Ferramentas presentes | RF20 | `git cmake python3 rg fdfind jq tmux nvim zsh` existem. Automático: o hook `0280-dev-base` reprova a build se faltar qualquer executável da base (inclui `batcat`, `fzf`, `zoxide`, `pipx`, `ssh`, `gpg`), se existir `sshd`, e cria `fd` e `bat`; `tests/iso/dev-base.bats` (T-DEV-01a a T-DEV-01l) cobre o hook e a lista. Detalhes em `docs/dev-base.md` (#53). |
| T-DEV-02 | Contêiner | RF21 | `podman run --rm docker.io/library/hello-world` funciona. Automático: contêiner mínimo sem rede e `podman build` sem `buildah` como usuário comum (`tests/iso/containers.bats`, hook `0250`, sonda `DANOS-CONTAINERS`); com imagem baixada e rede, roteiro em `docs/containers.md` (#212). |
| T-DEV-03 | Distrobox | RF21 | `distrobox create` e `enter` funcionam (automático: comando presente e `distrobox list`; criar e entrar baixam imagem: roteiro em `docs/containers.md`, #212). |
| T-DEV-04 | Flatpak | RF24 | `flatpak remotes` lista flathub no primeiro boot (automático: `tests/iso/flathub.bats`, hook `0200` e sonda do `boot-test`); instalar e atualizar um app pelo Discover e conferir o tema (manual, roteiro em `docs/flathub.md`). |
| T-DEV-05 | Terminal | RF22 | Konsole translúcido, JetBrains Mono. |
| T-DEV-07 | Stacks sob demanda (danos-dev) | RF23 | `danos-dev install node` e `remove node` deixam o sistema como estava; pacote ou stack fora do catálogo é recusado; só o `apt` e o `rustup` usam a rede. Automático: `tests/danos-dev/danos-dev.bats` (dublês, sem root e sem rede) e o hook `0330`; medir tempo e espaço em máquina real: roteiro em docs/danos-dev.md. |
| T-DEV-06 | Git, SSH e GPG | RF20 | Roteiro de docs/git-ssh-gpg.md: clone por SSH sem redigitar a senha, commit assinado verificável, nenhuma chave sem senha. |
| T-DEV-07 | Compatibilidade com Docker | RF21 | `docker run --rm hello-world` funciona no modo A (Podman) em usuário novo; a troca para o Docker Engine é reversível e avisa do grupo `docker` antes. Automático: `tests/iso/docker.bats` (T-DOCKER-01 a 29), hook `0340` e sonda `DANOS-CONTAINERS` (`docker=ok compose=ok`: contêiner mínimo sem rede e `docker compose version`); com internet, a troca real e o `hello-world` ficam no roteiro de `docs/docker.md` (#212).

### Sistema
| ID | Caso | Requisito | Esperado |
|---|---|---|---|
| T-SYS-01 | Wi-Fi, Ethernet, VPN | RF30 | Conecta pelo applet de rede. |
| T-SYS-02 | Áudio e Bluetooth | RF34 | Reproduz som, pareia um dispositivo. |
| T-SYS-03 | Atualização | RF35 | Discover aplica sem reinício forçado. Configuração conferida no CI (`tests/iso/atualizacoes.bats`, sonda `DANOS-ATUALIZACOES` no boot-test); roteiro na VM em [atualizacoes.md](atualizacoes.md). |
| T-SYS-04 | Rede sem telemetria | RNF06 | Em 10 min ocioso, tráfego só para repositórios apt e verificações de rede padrão. Capturar com `tcpdump`. |

## Medições de desempenho

### RAM em repouso (RNF01)
1. Instalar em VM-UEFI ou HW-INTEL, 1080p, Wayland, blur ligado.
2. Logar e esperar 2 minutos sem abrir apps.
3. Rodar `free -m` e registrar a coluna `used`. Repetir 3 vezes e usar a mediana.
4. Meta: menor que 700 MiB. O zram (#27) conta como ligado; o roteiro de medição com 2 GiB está em `docs/zram.md`.

### Boot (RNF03)
`systemd-analyze` em HW-INTEL com SSD SATA. Meta: `Startup finished` até a tela de login em menos de 20 s. Mediana de 5 boots.

### Fluidez com blur (RNF04)
No HW-INTEL, arrastar janelas sobre o painel translúcido por 30 s e medir o tempo de quadro. Meta: 60 fps estáveis (percentil 95 do tempo de quadro abaixo de 16,7 ms). **A ferramenta de medição ainda não foi validada** no Plasma 6.6 (o efeito "Mostrar FPS" do KWin não foi confirmado). O método final é definido na issue H3 (`docs/issues/desempenho/04-h3-fluidez.md`).

## Registro
Resultados de cada release ficam em `docs/testes/<versão>.md`, com ambiente, data e resultado de cada ID. Use o modelo [`docs/testes/_modelo.md`](testes/_modelo.md). Builds noturnas importantes podem usar o mesmo modelo, marcadas como "não é release".

## Automação
- CI: `reuse lint`, `shellcheck`, build da ISO.
- Planejado: boot em QEMU no CI, com verificação de login e de `danos-appearance` por script (a partir da v0.2).
