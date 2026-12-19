---
key: CF22
parent: ECF
title: Shell do app de Configurações: janela, barra lateral agrupada, registro e carregamento de páginas
labels: type: feature | area: theme | priority: high
milestone: 1
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (base), RF13, RNF01, RNF02, RNF05, RNF07, RNF08
**Dependências:** {{CF21}} (decisão de como carregar páginas). Bloqueia as páginas {{CF16}} a {{CF20}}, {{CF24}} a {{CF35}} e {{CF23}}.

## Problema
O app precisa de uma estrutura única que as páginas encaixem: janela, navegação em grupos, carregamento da página escolhida e tratamento de falha. Sem isso, cada página inventa a sua e as regras do ADR 0005 (motores, `polkit`, sem terminal) não têm onde ser garantidas.

## Dados verificados
- **[V]** Pacotes: `libkirigami-dev`, `qt6-declarative-dev`, `libkf6i18n-dev`, `libkf6coreaddons-dev`, `extra-cmake-modules` (6.24.0 e 6.10.2); em execução `qml6-module-org-kde-kirigami`, `qml6-module-org-kde-kitemmodels`. Kirigami Addons 1.11.0 (`formcard`, `settings`, `delegates`) existe, com uso **[NV]** (o spike confere).
- **[V, na `main`]** Convenções do PR #128: CMake próprio, tradução KI18n (en-US como texto de origem, `po/pt_BR/`), `.deb` por CPack, `scripts/build-kcm.sh`, workflow `kcm`, cabeçalho SPDX MIT.
- `design/tokens.json` e `docs/05-design-visual.md`: única fonte de valores de design. O layout está decidido (barra lateral agrupada, estilo B); nome, ícone e cores são **pendência do dono**; o que faltar fica provisório.
- **Decidido (ADR 0006, aceito pelo DanOSeiro em 2026-12-18):** as páginas KCM QML são carregadas por `KQuickConfigModuleLoader::loadModule` no motor QML do app, e os botões Aplicar, Restaurar e Padrões vêm de `buttons()`. O protótipo `settings/` do spike é ponto de partida, não contrato. **A confirmar** (dono, Plasma real): o funcionamento dos KCMs do KDE com os serviços reais.

## Escopo
O aplicativo `settings/` com janela Kirigami, **modelo de navegação** em grupos (barra lateral agrupada, estilo B, decidido; nomes dos grupos provisórios), registro de páginas, carregamento sob demanda, estados padrão de página, entrada de linha de comando para abrir uma página, lançador (`.desktop`), tradução, `.deb` e CI.

## Fora de escopo
A busca ({{CF23}}), as páginas reais ({{CF24}} a {{CF35}}), a página inicial de cartões (não entra, decisão do dono), ícone e nome finais.

## Especificação
- **Modelo de navegação** em dados (arquivo QML ou JSON versionado): `grupos[]` com `id`, título, e `paginas[]` com `id`, título, ícone (nome do tema Breeze), descrição, palavras-chave (para {{CF23}}) e a fonte da página (módulo QML, KCM ou nenhuma). **Separado da apresentação**: a barra lateral agrupada é uma view do modelo; uma apresentação nova não mudaria as páginas.
- **Contrato da página:** cada página fornece um componente QML, entradas de busca (lista de `id`, texto e âncora) e declara seu estado: `pronta`, `indisponível` (com a razão em pt-BR, por exemplo "Sem Btrfs") ou `sem permissão`. Falha ao carregar mostra uma mensagem na área da página e **nunca derruba o app**.
- **Motores:** o contrato proíbe gravar arquivos de configuração do sistema direto da página; a página chama o motor (CLI, D-Bus ou serviço). Chamada privilegiada pede `polkit` e o app nunca roda como administrador.
- **Sem terminal (RF26):** nenhum componente do shell abre terminal nem mostra comando para o usuário copiar.
- **Navegação:** teclado completo (Tab, setas, Enter, Esc), foco visível, `Accessible.name` em cada item. `Ctrl+F` foca a busca ({{CF23}}).
- **Linha de comando:** `--page <id>` abre direto na página (usado por atalhos e pelo {{CF23}}); `id` desconhecido abre a primeira página e informa em pt-BR.
- **Nome e ícone provisórios (decisão do dono, 2026-12-17):** o nome é **"Configurações do DanOS"** até o dono decidir, e fica definido em **um só lugar** (constante única em CMake, da qual saem o título da janela, o `.desktop`, o pacote e o texto de `--help`), de modo que trocar o nome seja uma mudança em um arquivo. O ícone é o de **controles deslizantes (sliders)**, provisório até a #40; use o ícone de tema equivalente do Breeze se existir, e não desenhe arte nova. Nenhuma cor, logo ou texto de marca é criado aqui.
- **Instância única:** abrir de novo traz a janela existente. Sem processo residente depois de fechar (RNF01).
- **Empacotamento:** `.deb` do app (nome do pacote provisório), `Depends` mínimo, sem `-dev` (RNF02); lançador `.desktop` com nome e ícone provisórios (ver "Nome e ícone provisórios"); textos em pt-BR e en-US (RNF07); SPDX MIT em todo arquivo (RNF08).
- **CI:** `scripts/build-kcm.sh` estendido ou script novo `scripts/build-settings.sh` (decisão no PR) e job no workflow `kcm`, em contêiner `ubuntu:26.04` fixado por digest, actions por SHA.
- **Plano de PRs (cabe em ~2000 linhas cada):** PR 1: modelo de navegação, registro, janela, estados de página e testes Qt Test. PR 2: linha de comando, instância única, empacotamento, tradução e CI.

## Tarefas
- [ ] Estrutura `settings/` (CMake, `src/`, `ui/`, `po/`, `tests/`) conforme a decisão do {{CF21}}
- [ ] Modelo de navegação e registro de páginas, com três páginas de teste
- [ ] Barra lateral agrupada, carregamento sob demanda e estados da página
- [ ] `--page`, instância única e fechamento sem processo residente
- [ ] Teclado e nomes acessíveis
- [ ] Nome do app em um só lugar e ícone de sliders provisório (teste: trocar o nome muda janela, `.desktop` e pacote sem outra edição)
- [ ] `.deb`, `.desktop`, traduções pt-BR e en-US e job de CI
- [ ] Nota no `README.md` do app: como criar uma página em menos de uma página de texto

## Critérios de aceite
- [ ] Com 3 páginas de teste, a janela mostra os grupos e carrega cada página ao clicar (teste Qt Test do modelo e teste de carga em `offscreen`)
- [ ] Página que falha ao carregar mostra a mensagem de erro e o app continua aberto (teste automatizado com página defeituosa)
- [ ] `settings --page <id>` abre na página certa; `id` inválido cai na primeira e imprime aviso em pt-BR (teste)
- [ ] Segunda execução não abre segunda janela (teste)
- [ ] Todo item da barra lateral é alcançável só pelo teclado e tem `Accessible.name` não vazio (teste sobre o QML)
- [ ] Primeiro quadro em até 1 s e RSS de até 150 MiB com a primeira página aberta, na VM de CI (metas **provisórias**, medidas e registradas)
- [ ] Depois de fechar a janela, nenhum processo do app permanece (verificado no teste)
- [ ] `.deb` não tem `Depends` com pacote `-dev`; `reuse lint` e `shellcheck` passam; job de CI verde

## Decisões de design pendentes do dono
- Nome final do app (**ainda não decidido**), cores, tipografia e densidade. Provisório: componentes padrão do Kirigami e do Breeze, grupos descritivos do épico. O ícone provisório já está decidido (sliders), até a #40.

## Riscos
- Tamanho L ultrapassar 2000 linhas. Mitigação: os 2 PRs acima.
- O contrato de página ficar apertado para páginas hospedadas (KCM). Mitigação: o {{CF21}} define o adaptador; o contrato não muda por página.
- Duplicar o `systemsettings` do KDE sem necessidade. Mitigação: decisão registrada no ADR 0005; o shell é só navegação.
