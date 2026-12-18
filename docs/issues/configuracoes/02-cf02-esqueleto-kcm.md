---
key: CF02
parent: ECF
title: Generalizar o esqueleto do KCM (kcm/<nome>/) para os demais módulos do DanOS
labels: type: feature | area: theme | priority: medium
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RNF05, RNF07, RNF08
**Dependências:** {{CF01}}. Parte do PR #128 [R5-1] (primeira fatia da {{C9}}, mesclado), que criou o esqueleto original. Relacionada com {{CF21}} e {{CF22}} (ADR 0005).

> **Ajuste R8-1 (ADR 0005):** o KCM continua sendo a tecnologia de várias páginas, e o esqueleto `kcm/<nome>/` segue como descrito. O app (`settings/`, {{CF22}}) tem estrutura e build próprios; esta issue **não** cria o app. A convenção de `kcm/README.md` passa a incluir uma seção "Como um KCM vira página do app", com o resultado do spike {{CF21}} (carregar ou extrair o QML). A regra "o módulo só chama o CLI ou serviço do sistema" vale também para as páginas próprias do app. Sem outras mudanças de escopo.

## Problema
O PR #128 criou o primeiro KCM do DanOS em `kcm/appearance/`, com CMake, tradução e `.deb` próprios. Os outros KCMs do épico ({{CF16}}, {{CF18}}, {{CF19}}, {{CF20}}) precisam da mesma estrutura. Sem uma convenção escrita e parametrizada, cada um copia e adapta o que o anterior fez.

## Dados verificados
Fonte: código do PR #128 na `main` (`kcm/appearance/`, `scripts/build-kcm.sh`) e o índice `Packages.gz` de `universe` do `resolute` (2026-12-17).
- **[V na `main`, #128]** Estrutura de um KCM: `kcm/<nome>/` com `CMakeLists.txt` próprio, `src/` (motor em Qt Core e plugin `KQuickConfigModule`), `ui/main.qml`, `kcm_danos_<nome>.json` (metadado), `po/pt_BR/` e `tests/` (Qt Test contra dublê do CLI). `kcmutils_add_qml_kcm` e `ki18n_install(po)` são as macros usadas; o domínio de tradução é `kcm_danos_<nome>`; texto de origem em inglês (en-US) e tradução pt-BR.
- **[V na `main`, #128]** `scripts/build-kcm.sh` compila, testa (`ctest`, `qmllint`) e gera o `.deb` (CPack) num contêiner `ubuntu:26.04` fixado por digest; hoje só para `kcm/appearance`. O pacote se chama `danos-appearance-kcm`, sem o CLI.
- **[V]** Pacotes de build no 26.04 (`universe`, 2026-12-17): `libkf6kcmutils-dev`, `libkirigami-dev`, `libkf6i18n-dev`, `libkf6coreaddons-dev`, `extra-cmake-modules` (6.24.0-0ubuntu1) e `qt6-declarative-dev` (6.10.2+dfsg-3).
- **A confirmar:** se um pacote por KCM (como no PR #128) ou um pacote único agrupando os KCMs (nome provisório `danos-settings`) é o melhor. **Recomendação: um `.deb` por KCM**, como no #128, até haver razão para agrupar; decisão do dono, a ser confirmada ao DanOSeiro.

## Escopo
Generalizar o que o #128 entregou: `scripts/build-kcm.sh` recebe o nome do KCM, a estrutura e as convenções ficam documentadas, e um segundo KCM mínimo (de teste, não instalado na ISO) prova que o esqueleto serve a mais de um módulo.

## Fora de escopo
O CI (workflow, matriz, teste em `-updates`: {{CF03}}), os KCMs reais e a inclusão na ISO ({{CF14}}). Alterar o KCM de Aparência além do necessário para parametrizar.

## Especificação
- `scripts/build-kcm.sh <nome>`: usa `kcm/<nome>/`; sem argumento, mantém o comportamento atual (`appearance`) para não quebrar o #128. `shellcheck` limpo.
- **Convenções** em `kcm/README.md` (pt-BR): estrutura de pastas, nome do módulo (`kcm_danos_<nome>`), nome do pacote (`danos-<nome>-kcm`), domínio de tradução, regra "o KCM só chama o CLI ou serviço do sistema, sem duplicar lógica", e como adicionar um KCM.
- **Licença:** MIT com cabeçalho SPDX em todo arquivo (RNF08); `reuse lint` limpo.
- **Pacote:** `Depends` mínimo (`systemsettings`, `qml6-module-org-kde-kirigami`, `qml6-module-org-kde-kcmutils`) com faixa de versão do KF6 quando o build mostrar a necessária. Pacotes `-dev` só no build, nunca em `Depends` (RNF02).
- **KCM de teste** (`kcm/exemplo/`, fora da ISO e do `.deb` publicado): a menor página possível, só para o teste de estrutura. Se o dono preferir não manter código de exemplo, o teste pode usar o `kcm/appearance/` com outro nome via cópia temporária **[decisão a confirmar]**.

## Tarefas
- [ ] Conferir de novo a estrutura de `kcm/appearance/` na `main` antes de começar (pode ter mudado depois do #128)
- [ ] Parametrizar `scripts/build-kcm.sh` pelo nome do KCM
- [ ] `kcm/README.md` com as convenções
- [ ] KCM de exemplo mínimo e teste de que o script compila dois módulos
- [ ] `reuse lint` e `shellcheck` limpos; tabela Estrutura de `CONTRIBUTING.md` atualizada

## Critérios de aceite
- [ ] `scripts/build-kcm.sh appearance` produz o mesmo `.deb` de antes (comparar `dpkg-deb --contents`)
- [ ] `scripts/build-kcm.sh exemplo` compila e gera um `.deb` com o plugin, o `.desktop` e o catálogo pt-BR
- [ ] Nenhum `.deb` contém arquivos de desenvolvimento e nenhum `Depends` cita pacote `-dev`
- [ ] `reuse lint` e `shellcheck` passam
- [ ] `kcm/README.md` descreve como criar um KCM novo em menos de uma página

## Decisões de design pendentes do dono
Nenhuma. O KCM de exemplo não é visível ao usuário final.

## Riscos
- A estrutura de `kcm/appearance/` mudar antes desta issue começar. Mitigação: conferir o código na `main` como primeira tarefa.
- A macro e o layout de KCM mudam entre versões do KF6. Mitigação: contêiner e versões fixados ({{CF03}}).
- Mistura de licenças se algum arquivo for copiado de módulos do KDE (GPL/LGPL). Mitigação: não copiar; registrar derivados em `THIRD-PARTY.md`.
