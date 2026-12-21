# DanOS: Requisitos

Prioridade: **M** = obrigatório na v0.1, **S** = v0.2 a v0.3, **C** = depois. Exceção: o **RF26** tem prioridade **M** por decisão do dono (2026-12-17), mas é cumulativo: cada página entra no marco do seu requisito e a cobertura total da lista de tarefas é exigida na **v1.0** (`docs/04-roadmap.md`).

## Requisitos funcionais

### Sistema e instalação
| ID | Requisito | Prio. | Verificação |
|---|---|---|---|
| RF01 | O projeto deve gerar uma ISO live bootável (BIOS e UEFI) com um comando. | M | `scripts/build-iso.sh` gera `danos-*.iso`. |
| RF02 | A ISO deve iniciar em sessão live, sem instalar. | M | Boot no QEMU/VirtualBox chega ao desktop. |
| RF03 | A ISO deve oferecer instalação gráfica (Calamares) com particionamento automático e manual. | M | Instalação completa em VM. |
| RF04 | O instalador deve permitir criptografia de disco (LUKS). | S | Opção visível e disco cifrado após instalar. |
| RF05 | O sistema deve instalar com Secure Boot ativado (shim assinado). | S | Boot em VM UEFI com Secure Boot. |
| RF06 | O sistema deve instalar drivers NVIDIA proprietários automaticamente quando detectar a GPU. | S | `ubuntu-drivers` aplicado na instalação (com rede) ou no primeiro boot com rede (`docs/nvidia.md`). |

### Aparência
| ID | Requisito | Prio. | Verificação |
|---|---|---|---|
| RF10 | O tema padrão deve usar vidro fosco: painel, menus, janelas do sistema e terminal translúcidos com blur. | M | Inspeção visual; efeito de blur do KWin ativo. |
| RF11 | O usuário deve poder alternar tema claro e escuro, em um clique, nas Configurações. | M | `danos-appearance dark|light` altera o tema sem logout. |
| RF12 | O usuário deve poder desativar o efeito de vidro fosco, mantendo o tema. | M | `danos-appearance blur off` remove blur e translucidez. |
| RF13 | O sistema deve ter um app de Aparência do DanOS que reúne RF11 e RF12 mais cor de destaque. | S | App abre e altera as opções. |
| RF14 | O sistema deve iniciar com o blur desligado em hardware sem aceleração 3D. | S | VM sem GPU inicia sem blur. |
| RF15 | O sistema deve incluir papéis de parede, ícones e fonte próprios. | S | Pacote `danos-theme`. |
| RF16 | A sessão deve seguir o tema claro/escuro do horário (opcional, desligado por padrão). | C | |

### Configurações
| ID | Requisito | Prio. | Verificação |
|---|---|---|---|
| RF17 | O usuário deve poder escolher o lado do painel e do dock (embaixo, topo, esquerda ou direita), mudar posição, tamanho e modo flutuante, e aplicar um de 3 layouts predefinidos, pelas Configurações, com prévia e opção de reverter. O layout padrão é uma barra flutuante translúcida, com ícones centralizados e bandeja de sistema à direita. O lado pode ser trocado depois de aplicar qualquer layout. | S | Página "Painel e Dock" move o painel para cada um dos 4 lados sem logout; os 3 layouts podem ser aplicados e revertidos; Desfazer em 10 s restaura o estado. |
| RF18 | As Configurações devem ter uma página de Privacidade que mostra o estado real de cada coletor de dados conhecido e oferece a ação "Desligar tudo", sem acessar a rede. | S | Coletor simulado ligado aparece como "ligado" e passa a "desligado" em "Desligar tudo"; nenhuma conexão de saída da página. |
| RF19 | As Configurações devem ter uma página "Sobre o DanOS" somente leitura, com versão, base, licenças e informações de marca, lidas localmente. | S | Versão igual à de `/etc/os-release`; "Copiar informações" sem identificadores únicos. |
| RF26 | Nenhuma tarefa comum de configuração deve exigir terminal: cada tarefa da lista fixa em `docs/configuracoes-paginas.md` (seção "Tarefas comuns do RF26") deve poder ser feita pelo app de Configurações do DanOS, com ações privilegiadas pedidas por `polkit`. | M | Roteiro da lista executado em VM sem emulador de terminal instalado: 100% das tarefas concluídas só pelo app (nenhuma abre terminal nem mostra comando para copiar); qualquer tarefa que exija terminal reprova. Cobertura total exigida na v1.0; antes disso, cada página cumpre as tarefas do seu marco. |

### Ambiente de desenvolvimento
| ID | Requisito | Prio. | Verificação |
|---|---|---|---|
| RF20 | A instalação deve incluir git, build-essential, cmake, Python 3 (pip e venv), curl, jq, ripgrep, fd, tmux, neovim e zsh. | M | `which` de cada item. |
| RF21 | O sistema deve incluir Podman e Distrobox para contêineres e ambientes isolados. | M | `podman run hello-world`. |
| RF22 | O sistema deve incluir Konsole configurado com fonte monoespaçada com ligaduras e transparência. | M | Visual e perfil padrão. |
| RF23 | O sistema deve oferecer o comando `danos-dev` para instalar stacks sob demanda (node, rust, go, java, docker, etc.) sem sujar o sistema base. | S | `danos-dev install rust`. |
| RF24 | O sistema deve incluir suporte a Flatpak com Flathub habilitado. | M | `flatpak remotes`. |
| RF25 | O sistema deve incluir suporte a WSL-like: abrir projetos em contêiner pelo gerenciador de arquivos. | C | |

### Sistema base
| ID | Requisito | Prio. | Verificação |
|---|---|---|---|
| RF30 | Rede (Wi-Fi, Ethernet, VPN) deve ser gerenciada pelo NetworkManager. | M | |
| RF31 | O sistema deve incluir Firefox como navegador padrão, instalado via deb (sem Snap) ou Flatpak. | M | |
| RF32 | O sistema deve vir sem Snap por padrão. | M | `snap` ausente. |
| RF33 | O sistema deve oferecer snapshots do sistema (Btrfs + Timeshift ou Snapper) antes de atualizações. | S | Rollback funciona. |
| RF34 | O sistema deve tocar áudio (PipeWire) e permitir Bluetooth. | M | |
| RF35 | Atualizações devem ser aplicadas por Discover, com aviso e sem reinício forçado. | M | |

### Futuro
| ID | Requisito | Prio. |
|---|---|---|
| RF90 | Dual boot nativo com Windows, com assistente no instalador. Ver `issues/0001-dual-boot-windows.md`. | C |
| RF91 | Build ARM64. | C |

## Requisitos não funcionais
| ID | Requisito | Prio. |
|---|---|---|
| RNF01 | Uso de RAM em repouso após login menor que 700 MiB (Plasma Wayland, blur ligado, 1080p, sem apps abertos). | M |
| RNF02 | ISO menor que 3,5 GiB. | M |
| RNF03 | Boot da ISO instalada até a tela de login em menos de 20 s em SSD SATA. | S |
| RNF04 | Com blur ligado, a interface deve manter 60 fps em GPU integrada Intel de 10ª geração ou equivalente. | S |
| RNF05 | Build da ISO reprodutível: versões da base e dos PPAs fixadas. | M |
| RNF06 | Nenhuma telemetria. | M |
| RNF07 | Interface e documentação em pt-BR e en-US. | M |
| RNF08 | Todo código DanOS segue licença MIT, com REUSE/SPDX nos arquivos. | S |

## Rastreabilidade
| Requisito | Onde é implementado |
|---|---|
| RF01, RNF05 | `scripts/build-iso.sh`, `iso/base.conf`, `scripts/check-packages.sh` |
| RF03 | `iso/config/package-lists/danos.list.chroot` (calamares) |
| RF10, RF22 | `iso/config/includes.chroot/etc/skel/.config/` |
| RF11, RF12 | `iso/config/includes.chroot/usr/bin/danos-appearance` |
| RF13 | `kcm/appearance/` (módulo das Configurações do Sistema; chama `danos-appearance`; será também a página Aparência do app, ADR 0005, CF24) |
| RF17 | Especificações CF16 e CF17 em `docs/issues/configuracoes/` (ainda não implementado) |
| RF18 | Especificação CF18 em `docs/issues/configuracoes/` (ainda não implementado) |
| RF19 | Especificação CF20 em `docs/issues/configuracoes/` (ainda não implementado) |
| RF26 | Especificações CF21 a CF40 em `docs/issues/configuracoes/` e lista de tarefas em `docs/configuracoes-paginas.md` (ainda não implementado); decisão no ADR 0005 |
| RF20 | iso/config/includes.chroot/usr/bin/danos-git-setup, iso/config/includes.chroot/usr/lib/systemd/user/danos-ssh-agent.service |
| RF20, RF21, RF24, RF30–RF34 | `iso/config/package-lists/` |
| RF32 | `iso/config/includes.chroot/etc/apt/preferences.d/nosnap.pref` |
