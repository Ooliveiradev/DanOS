# DanOS: Visão e Escopo

## Propósito
DanOS é uma distribuição Linux de desktop, baseada em Ubuntu LTS, feita para quem desenvolve software. Os objetivos são consumir pouca memória, ser fácil de usar, ter visual de vidro fosco e funcionar no máximo de hardware possível.

Concorrentes diretos: Zorin OS e Pop!_OS.

## Decisões
| Tema | Decisão | Motivo |
|---|---|---|
| Base | Kubuntu 26.04 LTS (base Ubuntu 26.04 LTS), remasterizada a partir da ISO oficial | Repositórios grandes, drivers proprietários empacotados, compatibilidade com .deb e PPAs de terceiros. Escolha da ferramenta em `decisoes/0002-ferramenta-de-build-da-iso.md` e da versão em `decisoes/0003-base-ubuntu-e-plasma.md`. |
| Arquitetura | x86_64 (principal). ARM64 depois. | É onde está o público de desktop e de jogos. |
| Desktop | KDE Plasma 6.6, **somente Wayland** (sem sessão X11). Apps X11 rodam via XWayland. | Ver `03-arquitetura.md` e `decisoes/0003-base-ubuntu-e-plasma.md`. |
| Estética | Vidro fosco (blur + translucidez) por padrão. Claro e escuro. Efeito desativável. | Identidade visual do produto. |
| Instalador | Calamares | Mesmo usado pelo Kubuntu; personalizável. |
| Geração da ISO | Remasterização da ISO oficial do Kubuntu (O3 do ADR 0002), rodando no CI | Reprodutível, não depende da máquina do autor. `live-build` deixa de ser a ferramenta da base. |
| Idioma | pt-BR e en-US desde a v0.1 | |
| Licença | MIT para o código do DanOS. Pacotes mantêm suas licenças. | |

## Público
Pessoas que programam: web, backend, mobile, ciência de dados, sistemas. A segunda audiência é quem migra do Windows e quer visual familiar e polido.

## Princípios
1. **Leve:** meta de menos de 700 MiB de RAM em repouso após o login.
2. **Pronto para desenvolver:** git, compiladores, contêineres e terminal bom já na primeira instalação.
3. **Bonito sem custo obrigatório:** o blur pode ser desligado em um clique e o sistema continua bonito. Em hardware fraco ele inicia desligado.
4. **Compatível:** drivers NVIDIA/AMD/Intel, Wi-Fi e impressoras funcionando sem passos manuais.
5. **Sem surpresas:** nada de telemetria, e atualizações só com consentimento.

## Fora de escopo (até v1.0)
- Distribuir ou instalar o Windows (ver issue de dual boot).
- Loja de apps própria. Usamos Discover, com Flatpak habilitado.
- Fork de componentes do KDE. Só temas, configurações e pacotes próprios.

## Roadmap
Detalhado em `04-roadmap.md`.
