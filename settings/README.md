<!-- SPDX-License-Identifier: MIT -->
# Configurações do DanOS (shell do app, CF22)

App próprio de Configurações (ADR 0005): janela Kirigami, barra lateral **agrupada** e páginas registradas em um catálogo. Este diretório é o shell (#149); a busca é a #150 e as páginas reais são a #151 em diante. O nome do app e o ícone são provisórios (pendência do dono): ficam **só** em `CMakeLists.txt` (`DANOS_SETTINGS_APP_NAME`, `DANOS_SETTINGS_APP_ICON`), de onde saem o título da janela, o `.desktop` e o `appinfo.h`. O texto de `--help` e o pacote usam a mesma constante quando chegarem (PR seguinte).

## Estrutura
| Caminho | O que é |
|---|---|
| `data/catalog.json` | Catálogo: grupos e páginas (versão 1). Dados puros, sem apresentação. |
| `src/catalog.*` | Lê e valida o catálogo (ids únicos, tipos de fonte, versão). |
| `src/sidebarmodel.*` | A barra lateral é uma view do catálogo: uma linha por página, com o grupo como papel. |
| `src/shell.*` | Estado do shell: página aberta, estado dela (`ready`, `unavailable`, `noPermission`, `error`) e a mensagem. |
| `src/modulehost.*` | Hospeda um KCM QML por `KQuickConfigModuleLoader::loadModule` (ADR 0006) e expõe os botões do módulo. |
| `ui/Main.qml`, `ui/Sidebar.qml`, `ui/PageMessage.qml` | Janela, barra lateral e a mensagem da área da página. Só componentes padrão do Kirigami. |
| `po/pt_BR/danos_settings.po` | Tradução pt-BR (en-US é o texto de origem). |
| `tests/` | Qt Test em `offscreen`, páginas de teste (inclusive defeituosas) e o KCM de teste `probe-kcm`. |

## Como criar uma página
1. **Registre** a página em `data/catalog.json`, dentro de um grupo:
   ```json
   { "id": "sound", "title": "Sound", "icon": "audio-volume-high",
     "description": "Output, input and volume", "keywords": ["audio", "speaker"],
     "source": { "type": "qml", "url": "qrc:/qt/qml/Danos/Settings/pages/SoundPage.qml" } }
   ```
   `source.type` é `kcm` (`"id": "kcm_..."`, módulo QML do KDE ou nosso), `qml` (`"url"` de um componente próprio) ou `none` (a página aparece como indisponível). Títulos e descrições estão em inglês (texto de origem); adicione-os ao `po/pt_BR/danos_settings.po`, senão o teste `catalog` falha.
2. **Páginas QML próprias**: crie um `Kirigami.Page` (ou `ScrollablePage`) em `ui/pages/` e liste-o em `QML_FILES` no `CMakeLists.txt`. O contrato (todas as propriedades são opcionais):
   - `pageState`: `"ready"` (padrão), `"unavailable"` ou `"noPermission"`;
   - `pageReason`: a razão, já traduzida (por exemplo, "Sem Btrfs.");
   - `searchEntries`: lista de `{id, text, anchor}` para a busca (#150).
3. **Páginas KCM**: nada a fazer além do registro. Os botões Aplicar, Restaurar e Padrões saem de `buttons()` do módulo. KCMs QtWidgets não carregam e viram página própria (ADR 0006).
4. **Regras do ADR 0005**: a página não grava arquivo de configuração do sistema; ela chama o motor (CLI, D-Bus ou serviço). Ação privilegiada passa por `polkit`; o app nunca roda como administrador. Nada de terminal nem de comando para o usuário copiar (RF26).

Uma página que falha ao carregar (arquivo QML com erro, módulo ausente, estado inválido) mostra uma mensagem na área da página e o app continua aberto.

## Teclado e acessibilidade
Tab leva o foco à lista da barra lateral; ↑ e ↓ movem a seleção, Enter abre a página, Esc devolve o foco à lista. O foco tem contorno na cor de foco do tema. Cada item tem `Accessible.name` (o título traduzido) e `Accessible.description`.

## Compilar e testar
O CI roda tudo no contêiner Ubuntu 26.04 (`scripts/build-settings.sh`, workflow `settings`); evite rodar na máquina de desenvolvimento.
```sh
cmake -S settings -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build build
QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
```
`DANOS_SETTINGS_BUILD_TESTS=OFF` deixa de fora os testes e o KCM de teste `kcm_danos_spike_probe`, que **não deve ser instalado** (use essa opção ao empacotar).

## Ainda não está aqui (próximo PR do #149)
`--page <id>`, instância única, texto de `--help`, `.deb` e a verificação de que nenhum processo permanece depois de fechar. O protótipo de medição do spike (CF21) foi removido; o resultado está no [ADR 0006](../docs/decisoes/0006-shell-configuracoes-hospedagem-de-paginas.md).
