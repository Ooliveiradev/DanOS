# Componentes de terceiros

O DanOS é uma composição. O código próprio é MIT e a arte própria é CC BY-SA 4.0 (`REUSE.toml`). Todo o resto vem de pacotes do Ubuntu, instalados via `apt`, e mantém a licença de cada pacote. Cada pacote instalado traz o texto da licença em `/usr/share/doc/<pacote>/copyright`.

## Componentes principais
| Componente | Licença | Como é usado |
|---|---|---|
| Ubuntu (base) | Várias (GPL, LGPL, MIT, BSD, etc.) | Base do sistema, via repositórios oficiais. |
| Linux (kernel) | GPL-2.0 | Kernel do Ubuntu (HWE). |
| KDE Plasma, KWin, Frameworks | GPL / LGPL / outras (por componente) | Desktop. Instalado sem modificações. |
| Calamares | GPL-3.0-or-later | Instalador. Só empacotado e configurado. A configuração (`settings.conf` e `modules/*.conf`, #46) é própria, MIT, escrita a partir da documentação do Calamares; nada foi copiado do `calamares-settings-kubuntu` (GPL-3.0-or-later), que fica na ISO só pelo branding e pelo atalho até a #45 (ADR 0002). |
| Firefox e `firefox-l10n-pt-br` | MPL-2.0 | Navegador. **Dependência externa:** `.deb` do repositório APT oficial da Mozilla (`https://packages.mozilla.org/apt`, suíte `mozilla`), fora do Ubuntu; instalado na build da ISO e atualizado pelo `apt` no sistema. Chave de assinatura aceita só com a impressão digital `35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3` (`scripts/mozilla-key.sh`). Marca da Mozilla, ver `TRADEMARKS.md`. Detalhes em `docs/firefox.md`. |
| Podman, Distrobox | Apache-2.0 / GPL-3.0 | Contêineres. |
| Flatpak | LGPL-2.1-or-later | Aplicativos sandbox. Flathub é um repositório de terceiros com licenças variadas. |
| flathub.flatpakrepo | Arquivo de configuração do Flathub (sem licença declarada; só aponta o remoto e a chave pública) | Cópia byte a byte de https://dl.flathub.org/repo/flathub.flatpakrepo em iso/config/includes.chroot/usr/share/danos/, com SHA-256 fixado (docs/flathub.md). |
| Toolchain do Rust (`rustup toolchain install`) | Apache-2.0 OR MIT (Rust); o `rustup` do Ubuntu é Apache-2.0 OR MIT | **Dependência externa sob demanda, não vai na ISO:** só a stack `rust` do `danos-dev` (#56, docs/danos-dev.md) baixa o toolchain, de https://static.rust-lang.org, com o `rustup` do arquivo do Ubuntu, que confere o hash de cada arquivo pelo manifesto do canal. Nada de curl \| sh; nenhuma chave nem repositório novo no sistema. O resto das stacks vem do apt do Ubuntu. |
| IDEs e editores (VS Code, VSCodium, JetBrains, Zed, Sublime Text) | Cada projeto (proprietária, MIT, Apache-2.0, AGPL-3.0 etc.) | **O DanOS não distribui nem empacota esses programas**: eles não vão na ISO. O atalho "Instalar uma IDE" só abre o Discover, e `docs/guia-ides.md` indica o canal oficial de cada um (Flathub ou repositório do fabricante), sem Snap. Qualquer repositório de terceiros descrito no guia é passo manual do usuário, com chave conferida por impressão digital, e não vem ligado. |
| xorriso, squashfs-tools | GPL-3.0-or-later, GPL-2.0-or-later | Ferramentas de build (remasterização da ISO). Não fazem parte da imagem final. |
| Inter (fonte) | OFL-1.1 | Fonte da interface. |
| JetBrains Mono (fonte) | OFL-1.1 | Fonte do terminal. |

## Software não livre
Ao instalar drivers NVIDIA ou codecs, o sistema usa o repositório `restricted`/`multiverse` do Ubuntu. Esses pacotes são proprietários ou têm restrições, mantêm a licença do fabricante e só são instalados quando o hardware precisa (RF06).

## Obras derivadas
Se um tema ou ícone do DanOS for derivado de uma obra existente (por exemplo, Breeze), ele **mantém a licença original** (normalmente LGPL/GPL) e deve ser listado abaixo com a origem.

| Arquivo/tema | Origem | Licença |
|---|---|---|
| `packages/danos-theme/**/*.svg` (temas do Plasma `danos-glass-dark`, `danos-glass-light`, `danos-solid-dark` e `danos-solid-light`) | Vocabulário de elementos (ids `topleft`, `hint-top-margin`, `shadow-*`, `mask-*`) e margens internas (`hint-*-margin`: 4, 14, 4 e 4 px) do tema Breeze (KDE libplasma 6.6.4, `src/desktoptheme/breeze`), em arquivos gerados por `tools/gen-plasma-theme.py`. Nenhum desenho do Breeze é copiado. | LGPL-2.0-or-later. Fonte: `debian/copyright` do pacote-fonte `libplasma` 6.6.4-0ubuntu1 do Ubuntu resolute (binário `plasma-desktoptheme`), estrofe `Files: *`, `License: LGPL-2.0-or-later` (nenhuma estrofe própria para `src/desktoptheme`). O `metadata.json` do Breeze declara só `"License": "LGPL"`, sem versão; vale o SPDX do `debian/copyright`. |
| `packages/danos-theme/look-and-feel/*/contents/defaults` e `metadata.json` (Look and Feel `org.danos.dark` e `org.danos.light`) | Só o formato: nomes de grupos e chaves de `contents/defaults` e de `metadata.json` do Look and Feel do Breeze (`org.kde.breezedark.desktop`, `plasma-workspace-data` 6.6.7 do Ubuntu resolute), que o `KLookAndFeelManager` exige. Nenhum texto, comentário nem valor de design é copiado; todas as chaves de `defaults` existem no Breeze; `KPlugin.Version` é chave padrão do KPluginMetaData. | O Breeze declara GPL-2.0+ no `metadata.json`. Os nomes de chave são exigidos pela API do KDE e não são obra copiável; os arquivos do DanOS seguem MIT. |
| `packages/danos-theme/look-and-feel/*/contents/previews/*` (miniaturas provisórias do Tema global) | Capturas de tela da VM do DanOS (PR #189). Contêm o papel de parede e os ícones atuais do Kubuntu e do Breeze, que mantêm as licenças e marcas dos donos. | Capturas sob CC-BY-SA-4.0 (REUSE.toml); o conteúdo de terceiros nelas segue o dono. Saem quando a #38, a #39 e a #40 trouxerem arte própria. |

## Manutenção
Ao adicionar pacote, fonte ou arte de terceiros, atualize esta página no mesmo PR. Para arquivos copiados no repositório, declare também a licença no `REUSE.toml` e inclua o texto em `LICENSES/` (ver `CONTRIBUTING.md`).
