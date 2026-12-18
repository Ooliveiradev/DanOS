---
key: CF21
parent: ECF
title: Spike do shell das Configurações: carregar KCMs por KCMUtils ou extrair o QML
labels: type: feature | area: theme | priority: high
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (base), RF13, RNF01, RNF05
**Dependências:** {{CF01}} (concluída), PR #128 [R5-1] (mesclado). Bloqueia {{CF22}} e {{CF24}}.

## Problema
O ADR 0005 manda reaproveitar o KCM de Aparência (`kcm/appearance`, PR #128) como página do app, sem duplicar o QML, e permite hospedar outros KCMs QML do KDE. Não se sabe se um KCM carrega dentro de um aplicativo Kirigami que não seja o `systemsettings`, nem o que isso custa em memória e comportamento (botões Aplicar, Restaurar e Padrões, busca, tema). A resposta decide a estrutura do shell ({{CF22}}) e de cada página.

## Dados verificados
Fonte: arquivo Ubuntu `resolute` (índices `Packages.gz` e `Contents-amd64`, 2026-12-17) e `kcm/appearance/` na `main`.
- **[V]** `libkf6kcmutils-dev`, `libkirigami-dev` e `qt6-declarative-dev` existem (6.24.0 e 6.10.2). Em execução: `libkf6kcmutils6`, `libkf6kcmutilsquick6`, `qml6-module-org-kde-kcmutils` (6.24.0-0ubuntu1).
- **[V, na `main`]** O KCM de Aparência usa `kcmutils_add_qml_kcm(kcm_danos_appearance ...)`, classe `KQuickConfigModule` em `src/danosappearancekcm.cpp`, página em `ui/main.qml` e motor Qt Core em `src/appearancebackend.*`.
- **[V]** Módulos de plugin QtWidgets (`systemsettings_qwidgets/`): `kcm_clock`, `kcm_networkmanagement`, `kcm_filetypes`, `kcm_kup`, `kcm_proxy`, `kcm_recentFiles`. Os demais usados no mapa instalam em `systemsettings/` (QML provável).
- **[NV]** API pública para carregar um `KQuickConfigModule` em outro aplicativo (`KQuickConfigModuleLoader` em `libkf6kcmutilsquick6`?). Primeira tarefa.
- **[NV]** Se o módulo exige o contexto do `systemsettings` (`ActionsRequested`, `needsSave`, `needsAuthorization`) para funcionar.

## Escopo
Um protótipo mínimo do app (janela Kirigami com uma barra lateral de 3 itens) que tenta hospedar KCMs reais, mais a medição e o **registro da decisão**.

## Fora de escopo
O shell completo ({{CF22}}), a busca ({{CF23}}) e qualquer página final. Código do protótipo que o {{CF22}} não reaproveite pode ser descartado.

## Especificação
1. **Alternativa L (carregar):** o protótipo carrega `kcm_danos_appearance` por KCMUtils. **Alternativa X (extrair):** o QML e o motor de `kcm/appearance` vão para um módulo comum (pasta e biblioteca a definir) usado pelo KCM e pelo app. Alternativa C (copiar o QML) está descartada.
2. **Módulos testados** (cada um com resultado "carrega e funciona", "carrega com defeito" ou "não carrega"): `kcm_danos_appearance`, `kcm_pulseaudio`, `kcm_bluetooth`, `kcm_kscreen`, `kcm_users`, `kcm_access`, `kcm_powerdevilprofilesconfig`, `kcm_notifications` (esperado QML), `kcm_networkmanagement` e `kcm_clock` (esperado: não carregam).
3. **Medições** no CI e em VM (não na máquina do dono): tempo até o primeiro quadro, RSS do processo com a página aberta, comportamento dos botões de aplicar e restaurar do módulo, tema e fonte herdados, texto traduzido (domínio `kcm_danos_<nome>`).
4. **Decisão:** critério de escolha entre L e X (abaixo) e **tabela por página** com o caminho (KCM hospedado, página própria ou a confirmar) para cada módulo testado. Registrar em um adendo ao ADR 0005 e em `settings/README.md`. Se os critérios não decidirem com clareza, **perguntar ao DanOSeiro** (`orca orchestration ask`) com as duas opções e a recomendação.
5. **Metas provisórias para o app** (a confirmar com as medições): primeiro quadro em até 1 s e RSS de até 150 MiB com a página Aparência aberta, na VM de CI.
6. O protótipo vive em `settings/` (nome do diretório provisório; o nome do app é pendência do dono) e compila no contêiner `ubuntu:26.04` de `scripts/build-kcm.sh`.

**Critério de escolha:** L vence se `kcm_danos_appearance` carregar com os botões e o Desfazer funcionando **e** a API de carga não for privada nem instável entre 6.6.4 e 6.6.7 (`resolute` e `resolute-updates`). Caso contrário, X.

## Tarefas
- [ ] Conferir a estrutura de `kcm/appearance/` na `main` e a API de carga de KCM na documentação do KF6 (registrar a fonte)
- [ ] Protótipo mínimo do app em `settings/` com carga do KCM de Aparência (alternativa L)
- [ ] Teste dos módulos da lista, com tabela de resultados
- [ ] Protótipo da alternativa X (só se L falhar ou para comparar o custo em linhas)
- [ ] Medições (primeiro quadro, RSS) no CI e em VM
- [ ] Adendo ao ADR 0005 e `settings/README.md` com a decisão e a tabela por página

## Critérios de aceite
- [ ] Os 10 módulos da lista têm resultado registrado, com a versão do pacote testada (`resolute` e `resolute-updates`)
- [ ] Existe a decisão L ou X escrita com o critério e os números (tempo e RSS) medidos
- [ ] O protótipo abre a página Aparência no contêiner ou VM de CI e altera o tema pelo `danos-appearance` (confirmado por `danos-appearance status`)
- [ ] O KCM `kcm/appearance` continua compilando e passando seus testes (`ctest`) no job `kcm`
- [ ] Nenhuma lógica de tema duplicada: o QML da Aparência existe em um só lugar (`git grep` mostra um único `main.qml` da página)
- [ ] O diff do PR fica abaixo de cerca de 2000 linhas

## Decisões de design pendentes do dono
Nenhuma. O protótipo usa componentes padrão do Kirigami e não define aparência.

## Riscos
- A API de carga de KCM não existe ou é privada. Mitigação: a alternativa X não depende dela.
- A medição em VM de CI diverge do hardware do dono. Mitigação: registrar o ambiente e repetir no roteiro manual do {{CF36}}.
- O spike crescer além de M. Mitigação: limitar a 10 módulos e a uma alternativa implementada completa.
