---
key: CF14
parent: ECF
title: Pacote do KCM de Aparência na ISO, ícone próprio e retirada do lançador antigo
labels: type: feature | area: theme | priority: medium
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RF13, RNF02
**Dependências:** {{C9}}, {{CF22}}, {{A9}}, {{C11}}

> **Ajuste R8-1 (ADR 0005):** o pacote da ISO inclui o **app de Configurações** (`.deb` do {{CF22}}) além do `danos-appearance-kcm`, com entrada no menu (ícone provisório do Breeze; nome é pendência do dono). A retirada do lançador antigo de Aparência continua. O ADR 0006 (aceito em 2026-12-18) escolheu carregar o KCM por KCMUtils, sem extração; então o pacote do KCM e o do app não precisam compartilhar uma biblioteca (a extração fica como plano B).

## Problema
O KCM só ajuda o usuário se vier instalado na ISO, com ícone e sem entradas de menu que apontem para um app de Aparência separado, decisão revertida pelo ADR 0004. Os pacotes de desenvolvimento não podem ir para a imagem (RNF02).

## Dados verificados
- A ISO é remasterizada do Kubuntu 26.04.1; as listas de pacotes ficam em `iso/config/package-lists/` (`desktop.list.chroot`, `dev.list.chroot`, `graphics.list.chroot`) e o conteúdo próprio em `iso/config/includes.chroot/`.
- `scripts/check-packages.sh` confere as listas contra o índice `resolute`; `danos-appearance-kcm` (nome do pacote definido em `kcm/appearance/CMakeLists.txt`, PR #128) não existirá no índice do Ubuntu e precisa ser instalado por outro caminho (pacote local ou repositório próprio, {{A8}}) **[decisão a confirmar com o DanOSeiro, pois depende da {{A9}}]**.
- **A confirmar:** se existe alguma entrada de menu ou lançador do `danos-appearance` em `iso/config/includes.chroot/` que deva ser mantida. Conferir com `grep` na implementação.
- O ícone do módulo vem da {{C11}} (issue #39, prioridade baixa) e da #40. Até as duas, usa-se o ícone do Breeze (decisão do dono, 2026-12-17, ADR 0004, adendo).
- ISO menor que 3,5 GiB (RNF02): tamanho do `.deb` e das dependências novas precisa ser medido.
- **A confirmar:** quais dependências de execução do KCM já vêm na ISO do Kubuntu (`qml6-module-org-kde-kcmutils`, `qml6-module-org-kde-kirigami`; pergunta 7 do épico).

## Escopo
Instalar o `.deb` do KCM de Aparência na ISO, definir ícone e entrada do módulo, remover lançadores obsoletos e medir o impacto no tamanho.

## Fora de escopo
Criar o ícone final (é da {{C11}}). Repositório apt (é da {{A8}}).

## Especificação
- Incluir `danos-appearance-kcm` pelo caminho que a {{A9}} definir. Se a {{A9}} ainda não existir, copiar o `.deb` do CI para a ISO em etapa do `build-iso.sh`, **só depois de o DanOSeiro aprovar**.
- `Depends` do `.deb` resolvido na ISO sem puxar `-dev`.
- Ícone: nome de ícone do tema (`Icon=` no `.desktop` do KCM), com o **ícone do Breeze** (decisão do dono) até a {{C11}} (#39) e a #40.
- Remover do `iso/` qualquer lançador ou texto que cite um app de Aparência separado.
- Registrar no `CHANGELOG.md` o tamanho do `.deb` e a diferença no tamanho da ISO.

## Tarefas
- [ ] Verificar entradas de menu antigas e remover as obsoletas
- [ ] Incluir o pacote na ISO pelo caminho acordado
- [ ] Definir o `Icon=` provisório e deixar o ponto de troca para a {{C11}}
- [ ] Medir tamanho (`.deb`, ISO) e registrar
- [ ] Verificar no CI (`build-iso`) que a ISO inicia e que `kcmshell6 --list` mostra o módulo (a captura em Plasma real é da {{CF15}})

## Critérios de aceite
- [ ] A ISO gerada contém `danos-appearance-kcm` e não contém nenhum pacote terminado em `-dev` que não estivesse antes
- [ ] ISO abaixo de 3,5 GiB (RNF02), com o tamanho medido registrado
- [ ] A ISO contém o pacote do app e `settings --page <id>` abre na VM de teste (captura anexada)
- [ ] Nenhuma entrada de menu aponta para app de Aparência inexistente
- [ ] O módulo aparece em Configurações do Sistema na VM de teste (captura de tela anexada ao PR)
- [ ] `scripts/check-packages.sh` e `build-iso` verdes

## Decisões de design pendentes do dono
- Ícone final do módulo e do pacote (a {{C11}}, #39, e a #40); até lá, o do Breeze.
- Nome exibido no menu e na barra lateral (pergunta 2).

## Riscos
- O pacote próprio fora do índice do Ubuntu quebra o `check-packages.sh`. Mitigação: ajustar o script em PR separado, se necessário.
- Aumento do tamanho da ISO. Mitigação: medição obrigatória no PR.
