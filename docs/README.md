# Documentação do DanOS

## Projeto
| Doc | Conteúdo |
|---|---|
| [01-visao.md](01-visao.md) | Propósito, decisões, princípios, escopo. |
| [02-requisitos.md](02-requisitos.md) | Requisitos funcionais e não funcionais. |
| [03-arquitetura.md](03-arquitetura.md) | Escolha do desktop, camadas, geração da ISO. |
| [04-roadmap.md](04-roadmap.md) | Versões planejadas e issues futuras. |

## Produto
| Doc | Conteúdo |
|---|---|
| [05-design-visual.md](05-design-visual.md) | Tokens de cor, vidro fosco, tipografia, acessibilidade. |
| [06-instalador.md](06-instalador.md) | Fluxo e decisões do instalador. |

## Qualidade e entrega
| Doc | Conteúdo |
|---|---|
| [07-testes.md](07-testes.md) | Ambientes, casos de teste, medições. |
| [08-releases.md](08-releases.md) | Versionamento, assinatura, processo de release. |

## Usuário
| Doc | Conteúdo |
|---|---|
| [09-guia-usuario.md](09-guia-usuario.md) | Instalação, aparência, desenvolvimento, problemas comuns. |
| [10-glossario.md](10-glossario.md) | Termos usados na documentação. |
| [git-ssh-gpg.md](git-ssh-gpg.md) | Git, SSH e GPG prontos: assistente, agente, segurança e roteiro de teste. |
| [hardware.md](hardware.md) | Matriz de hardware testado e guia de relato. |
| [configuracoes-paginas.md](configuracoes-paginas.md) | App de Configurações: o que cada página cobre, como cumpre sem terminal e as 35 tarefas do RF26. |
| [firefox.md](firefox.md) | Firefox sem Snap: repositório da Mozilla, chave por impressão digital, navegador padrão, telemetria, Flatpak e roteiro de teste. |
| [atualizacoes.md](atualizacoes.md) | Atualizações pelo Discover sem reinício forçado (RF35): padrões, segurança automática opcional (desligada de fábrica), fwupd, medição e roteiro T-SYS-03 na VM. |
| [flathub.md](flathub.md) | Flatpak e Flathub: remoto no primeiro boot (unit), origem e hash do `.flatpakrepo`, backend do Discover, tamanho, outros remotos e roteiro de teste na VM. |
| [guia-ides.md](guia-ides.md) | Instalar VS Code, VSCodium, JetBrains, Zed e outros sem Snap: canal oficial de cada um, chave por impressão digital, atualização, licença, atalho no menu e roteiro de teste. |
| [firewall.md](firewall.md) | Firewall ativo por padrão (ufw): política, hook, testes, como liberar porta, Docker e roteiro de teste. |
| [rede-audio-bluetooth.md](rede-audio-bluetooth.md) | Rede, áudio e Bluetooth por padrão: pacotes (e o único novo, VPNC), hook, sonda do boot-test, Bluetooth ligado no boot, WireGuard e roteiro de teste em hardware. |
| [privacidade-rede.md](privacidade-rede.md) | Auditoria de rede do boot: destinos esperados, aviso ou reprovação, roteiro de captura longa. |
| [containers.md](containers.md) | Podman rootless e Distrobox (#54): pacotes e tamanho, subuid e subgid, nomes curtos, Distrobox, serviços em segundo plano, user namespaces e roteiro de teste. |
| [instalador-calamares.md](instalador-calamares.md) | Configuração própria do Calamares (#46): sequência, módulos, valores padrão (disco, swap, fuso, usuário), o que fica para a #45, #47, #48 e roteiro de VM. |
| [instalador-luks.md](instalador-luks.md) | Criptografia de disco (#48, RF04): LUKS2, /boot separado sem cifra, uma senha só, recuperação pela ISO live e roteiro de VM (T-INS-03). |
| [kernel-firmware.md](kernel-firmware.md) | Kernel `linux-generic` 7.0, firmware completo e microcode (#69): decisões, tamanho medido, atualizar, HWE, voltar de kernel e roteiro em hardware real. |
| [nvidia.md](nvidia.md) | Driver da NVIDIA automático (#50): detecção, quando instala, Secure Boot e MOK, Wayland, notebooks híbridos, trocar de driver, tamanho e roteiro de teste com GPU real. |
| [hardening.md](hardening.md) | Hardening básico (#64): ajustes de sysctl e por que, política de user namespaces, serviços, contas, medição com o lynis e roteiro de teste. |
| [instalador-limpeza.md](instalador-limpeza.md) | Limpeza pós-instalação (#28): o que o sistema instalado não herda do live (usuário, login automático, atalho, casper e Calamares), como o Calamares a executa e o roteiro de teste na VM. |

| [sbom.md](sbom.md) | SBOM (SPDX 2.3) e relatório de licenças por release: conteúdo, regra de `NOASSERTION`, o que reprova no CI e como consultar. |
| [medicao.md](medicao.md) | Medição de RAM em repouso, boot e tamanho da ISO no CI: limites, linha de base da `main` e diferenças para hardware real. |

## Decisões e issues
- [ADR 0001: boot e Secure Boot para dual boot](decisoes/0001-dual-boot-boot-e-secure-boot.md)
- [ADR 0004: Configurações do DanOS (estilo B, KCMs em fases)](decisoes/0004-configuracoes-estilo-b-e-kcms.md) (histórico, substituído em parte pelo 0005)
- [ADR 0005: App próprio de Configurações do DanOS (Qt 6 e Kirigami)](decisoes/0005-app-proprio-de-configuracoes.md)
- [Configurações: mapa de páginas e tarefas do RF26](configuracoes-paginas.md)
- [0001: Dual boot com Windows](issues/0001-dual-boot-windows.md)
- [Issues como código](issues/README.md)

## Raiz do repositório
`README.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md`, `LICENSE`, `LICENSES/`, `REUSE.toml`, `THIRD-PARTY.md`, `TRADEMARKS.md`.
