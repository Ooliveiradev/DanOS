---
key: CF02
parent: ECF
title: Esqueleto do pacote danos-settings (CMake, KF6, gettext, .deb, REUSE)
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RNF05, RNF07, RNF08
**Dependências:** {{CF01}}, {{A9}}

## Problema
Os KCMs do DanOS são código C++ e QML. O repositório ainda não tem projeto CMake, convenção de tradução nem pacote para esse tipo de código. Sem um esqueleto comum, cada KCM reinventa a estrutura.

## Dados verificados
Fonte: índice `Packages.gz` de `universe` do `resolute` (pesquisa de 2026-12-17).
- `libkf6kcmutils-dev` 6.24.0-0ubuntu1, `libkirigami-dev` 6.24.0-0ubuntu1, `libkf6i18n-dev` 6.24.0-0ubuntu1, `libkf6config-dev` 6.24.0-0ubuntu1, `extra-cmake-modules` 6.24.0-0ubuntu1 e `qt6-declarative-dev` 6.10.2+dfsg-3 existem.
- `qml6-module-org-kde-kcmutils` 6.24.0-0ubuntu1 existe (dependência de execução do KCM em QML).
- Um KCM do Plasma 6 é um KPackage com a interface QML mais uma biblioteca C++ com a lógica (`develop.kde.org/docs/features/configuration/kcm/`).
- `docs/issues/infra/` ({{A9}}) define a convenção `packages/<nome>/debian/` com `debhelper-compat`, `lintian` e `copyright` em DEP-5 com SPDX.
- **A confirmar:** macro CMake exata do KCM em QML na versão 6.24 (`kcmutils_add_qml_kcm` ou equivalente) e o que ela instala. Confirmar no contêiner antes de fixar o modelo.
- **A confirmar:** o nome do diretório de código-fonte. Proposta: `settings/` na raiz (com `CMakeLists.txt`, `kcms/<nome>/`, `po/`), e `packages/danos-settings/debian/`. O dono ou o mantenedor confirmam, e `CONTRIBUTING.md` (tabela Estrutura) é atualizado.

## Escopo
Um projeto CMake que compila um KCM vazio ("DanOS Teste", só para validar a estrutura, não instalado na ISO), com tradução, empacotamento `.deb` e verificação REUSE. Cada KCM seguinte entra como subpasta de `kcms/`.

## Fora de escopo
Os KCMs reais (issues seguintes), o contêiner de CI ({{CF03}}) e a inclusão na ISO ({{CF14}}).

## Especificação
- `settings/CMakeLists.txt`: `find_package(ECM)`, `KF6::KCMUtils`, `KF6::I18n`, `KF6::ConfigCore`, `Qt6::Quick`. `cmake_minimum_required` e a lista de módulos conferidos no contêiner.
- **Tradução:** KI18n (gettext). `settings/po/danos-settings.pot` gerado no build, `pt_BR.po` e `en_US.po` versionados (RNF07). Todo texto visível passa por `i18n()`/`i18nc()`.
- **Licença:** MIT com cabeçalho SPDX em todo arquivo (RNF08). `reuse lint` limpo.
- **Pacote:** `packages/danos-settings/debian/` (`control`, `changelog`, `rules`, `install`, `copyright`). Versão igual à do DanOS, revisão `-1`. Dependências de execução mínimas (`systemsettings`, `qml6-module-org-kde-kcmutils`, `qml6-module-org-kde-kirigami`). **Os pacotes `-dev` entram só em `Build-Depends`**, nunca em `Depends` (RNF02).
- `Depends` com faixa de versão do KF6 (`libkf6kcmutils6 (>= 6.24)`, ajustada ao que o build mostrar) para o `.deb` não instalar em base diferente da testada.
- Documento curto `settings/README.md` (pt-BR) com a estrutura, como adicionar um KCM e como compilar no contêiner. Sem comando que baixe ou compile a ISO.

## Tarefas
- [ ] Confirmar a macro de KCM QML e o diretório no contêiner `ubuntu:26.04` ({{CF03}} fornece o contêiner; antes disso, usar um contêiner local no disco D)
- [ ] `settings/CMakeLists.txt` e o KCM de teste
- [ ] Tradução: `.pot`, `pt_BR.po`, `en_US.po` e verificação de que nenhum texto ficou fora de `i18n()`
- [ ] `packages/danos-settings/debian/` e `lintian` limpo
- [ ] Cabeçalhos SPDX e `reuse lint` limpo
- [ ] `settings/README.md` e linha nova na tabela Estrutura de `CONTRIBUTING.md`

## Critérios de aceite
- [ ] `cmake` e `make` completam em `ubuntu:26.04` com os pacotes `-dev` instalados
- [ ] `dpkg-buildpackage -us -uc -b` gera `danos-settings_*.deb`; `lintian` sem erros
- [ ] `dpkg -c` do `.deb` não contém arquivos de desenvolvimento (cabeçalhos, `.a`) e `Depends` não cita pacote `-dev`
- [ ] `reuse lint` passa
- [ ] `kcmshell6 --list` mostra o KCM de teste depois de instalar o `.deb` (a verificação em sessão gráfica real é da {{CF04}}; aqui basta o arquivo `.desktop` e o plugin instalados nos caminhos esperados)

## Decisões de design pendentes do dono
Nenhuma. O KCM de teste não é visível para o usuário final.

## Riscos
- A macro e a estrutura do KCM mudam entre versões do KF6. Mitigação: fixar a versão no `Depends` e no contêiner.
- Mistura de licenças se algum arquivo for copiado de módulos do KDE (GPL/LGPL). Mitigação: não copiar; registrar qualquer trecho derivado em `THIRD-PARTY.md`.
