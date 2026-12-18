---
key: CF23
parent: ECF
title: Motor de busca das Configurações (páginas e opções)
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (base), RNF01, RNF06, RNF07
**Dependências:** {{CF22}}

## Problema
Para cumprir o RF26, o usuário precisa achar a opção sem saber em qual página ela está. A busca é central no app do Windows e no estilo B (ADR 0004). A busca do `systemsettings` do KDE não serve, porque não está no app do DanOS e não indexa as páginas próprias.

## Dados verificados
- **[V, ADR 0005]** O app é próprio, e a antiga pergunta 8 (busca com sugestões e recentes no `systemsettings`) perdeu o sentido.
- O contrato de página do {{CF22}} inclui entradas de busca (`id`, texto, âncora, palavras-chave).
- **[NV]** Tamanho do índice final: estimativa de 150 a 300 entradas (35 tarefas do RF26 mais as opções das páginas).
- **[NV]** Se vale integrar com o KRunner (`libkf6runner-dev` existe **[V]**). Fora desta issue.

## Escopo
Um índice em memória montado no início a partir do registro de páginas, a função de busca, a caixa de busca com sugestões, recentes locais e navegação até a opção encontrada.

## Fora de escopo
Busca em arquivos e aplicativos (KRunner), busca na web, aprendizado de máquina, sincronização de recentes.

## Especificação
- **Índice:** entradas de todas as páginas registradas (título, página, grupo, âncora do controle, palavras-chave pt-BR e en-US). Reconstruído ao abrir o app e ao mudar o idioma.
- **Casamento:** sem diferenciar maiúsculas e acentos (`aparencia` acha `Aparência`); prefixo e fragmento de palavra; sinônimos por lista editável (por exemplo, `wifi` e `wi-fi` acham Rede e Internet). Ordenação: título exato, prefixo no título, palavra-chave, descrição.
- **Resultado:** lista com título, página e grupo; Enter ou clique abre a página e **destaca** o controle (a âncora); Esc fecha. Sem resultado: mensagem em pt-BR, sem sugestão externa.
- **Sugestões e recentes:** sem texto digitado, mostra as últimas 10 opções abertas. Guardadas **só localmente** em `${XDG_STATE_HOME:-~/.local/state}/danos-settings/recentes.json` (caminho provisório, o nome segue o app), com botão "Limpar". Nenhum dado sai da máquina (RNF06).
- **Sem rede e sem processo residente:** o índice vive só enquanto o app está aberto.
- **Acessibilidade:** `Ctrl+F` foca a caixa; resultados anunciados ao leitor de tela; navegação por setas.
- **Texto em `i18n()`** (pt-BR e en-US).

## Tarefas
- [ ] Estrutura do índice e leitura das entradas do registro de páginas
- [ ] Normalização, casamento, sinônimos e ordenação, com testes unitários
- [ ] Caixa de busca, lista de resultados e destaque do controle
- [ ] Recentes locais com limpeza
- [ ] Entradas de busca das páginas de teste do {{CF22}} e, para as 35 tarefas do RF26, ids reservados em `docs/configuracoes-paginas.md`
- [ ] Teclado, nomes acessíveis e textos pt-BR e en-US

## Critérios de aceite
- [ ] Consulta por `aparencia`, `Aparência` e `APARENCIA` devolve o mesmo primeiro resultado (teste)
- [ ] `wifi`, `wi-fi` e `rede sem fio` levam à página de Rede e Internet quando ela existir (teste com entradas simuladas)
- [ ] Com 300 entradas simuladas, o p95 do tempo da função de busca é de até 50 ms e a resposta na interface fica em até 200 ms (meta **provisória**, medida em teste)
- [ ] Abrir um resultado muda de página e coloca o foco no controle da âncora (teste de interface em `offscreen`)
- [ ] Os recentes guardam no máximo 10 entradas e "Limpar" apaga o arquivo; nenhuma conexão de rede aberta (verificado no teste)
- [ ] Sem resultado, aparece a mensagem em pt-BR e nenhuma sugestão externa
- [ ] Textos em pt-BR e en-US; `Accessible.name` na caixa e nos resultados (teste sobre o QML)

## Decisões de design pendentes do dono
- Posição e aparência da caixa de busca (barra lateral, topo, ou ambas na estrutura do Windows 11): depende do layout. Provisório: no alto da barra lateral.
- Lista de sinônimos e tom dos textos.

## Riscos
- Índice incompleto se uma página esquecer de registrar entradas. Mitigação: teste que falha quando uma página registrada não tem nenhuma entrada, e o teste de aceite do {{CF36}} (cada tarefa do RF26 achável pela busca).
- Dois idiomas aumentarem o índice. Mitigação: índice só do idioma ativo.
