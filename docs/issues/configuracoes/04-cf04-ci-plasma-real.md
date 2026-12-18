---
key: CF04
parent: ECF
title: CI de teste em Plasma 6 real (VM Wayland, kcmshell6 e captura de tela)
labels: type: feature | area: ci | priority: medium
milestone: 1
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RNF01 (não regredir), RNF05
**Dependências:** {{CF03}}. Cobre também o app de Configurações ({{CF22}}).

> **Ajuste R8-1 (ADR 0005):** além de cada KCM com `kcmshell6`, o job abre o **app** (`settings --page <id>`) e captura a tela de cada página registrada; falha se uma página registrada não abrir. É a base dos testes de página e do {{CF36}}.

## Problema
Um KCM só mostra defeitos quando carregado por um Plasma 6 de verdade. Testes unitários e o build não pegam QML quebrado, módulo ausente ou texto cortado. O CI atual não tem sessão gráfica com Plasma.

## Dados verificados
- `scripts/boot-test.sh` já inicia a ISO no QEMU (BIOS e UEFI) com captura de tela, no workflow `build-iso` (`CHANGELOG.md`, #11).
- `kcmshell6` carrega um módulo isolado e `kcmshell6 --list` lista os módulos (`develop.kde.org/docs/features/configuration/kcm/`).
- `docs/decisoes/0003-base-ubuntu-e-plasma.md`: a sessão é somente Wayland, sem X11.
- **A confirmar:** se `kcmshell6` roda de forma estável em uma sessão Wayland sem monitor físico (por exemplo `kwin_wayland --virtual` ou uma sessão dentro de VM) em runner do GitHub, e qual abordagem entrega captura de tela confiável. **Este é o primeiro item da issue: spike com decisão registrada.**
- **A confirmar:** pacote que fornece `kcmshell6` (a proposta aponta `kde-cli-tools`; conferir no contêiner).

## Escopo
Um job de CI que sobe uma sessão Plasma 6 em Wayland (VM ou `kwin_wayland --virtual` em contêiner, conforme o spike), abre um KCM com `kcmshell6`, faz captura de tela e falha se o módulo não carregar.

## Fora de escopo
Testar a ISO inteira (isso é do `build-iso`). Reorganização de categorias do `systemsettings` (cancelada pelo ADR 0005).

## Especificação
1. **Spike (primeira tarefa):** comparar (a) VM QEMU com a ISO remasterizada e um script de teste pelo `qemu-guest-agent` ou SSH, (b) uma sessão de KWin sem monitor físico (a opção `--virtual` do `kwin_wayland` **a confirmar**) num contêiner `ubuntu:26.04` com `plasma-workspace`. Critérios: tempo de execução, estabilidade, captura de tela, custo de manutenção. A decisão (e a alternativa descartada) vão para um registro curto em `kcm/README.md` ({{CF02}}). Se a escolha envolver custo recorrente ou mudança de arquitetura, **perguntar ao DanOSeiro antes de implementar**.
2. Script `tests/kcm/run-kcm-smoke.sh` (shellcheck limpo): recebe o id do módulo, abre com `kcmshell6`, espera a janela, captura a tela, encerra e devolve código de saída. Mensagens em pt-BR.
3. Artefato: capturas de tela de cada módulo, retidas por 14 dias.
4. Teste de fumaça inicial: um módulo do Plasma que já existe (por exemplo `kcm_lookandfeel`) e o KCM de Aparência (e o de exemplo da {{CF02}}).
5. RAM: o job registra a memória usada pela sessão (referência para o RNF01). Não é meta aqui, só medição.

## Tarefas
- [ ] Spike (a) contra (b), com números de tempo e estabilidade, e decisão registrada
- [ ] Ambiente de teste reproduzível (contêiner ou imagem) com versões fixadas
- [ ] `tests/kcm/run-kcm-smoke.sh` com `shellcheck` limpo
- [ ] Job no workflow `kcm` (ou novo workflow) com artefato de capturas
- [ ] Documentar como rodar localmente no disco D sem build de ISO
- [ ] Linhas novas na matriz de `docs/07-testes.md` para o teste de KCM

## Critérios de aceite
- [ ] O job abre `kcm_lookandfeel` e o KCM de teste, e gera uma captura de tela não vazia de cada um
- [ ] O job abre o app com `--page` para a página Aparência ({{CF24}}) e gera uma captura de tela não vazia
- [ ] O job falha quando o módulo não existe (teste negativo automatizado)
- [ ] Três execuções seguidas no CI passam (estabilidade medida)
- [ ] Tempo total do job registrado no resumo (meta a fixar depois do spike)

## Decisões de design pendentes do dono
Nenhuma. A captura de tela é só evidência de teste.

## Riscos
- O ambiente gráfico em runner pode ser instável. Mitigação: o spike mede antes de tornar o job obrigatório.
- Tempo de CI longo. Mitigação: disparo por caminho.
- Custo de runner maior ou VM com KVM ausente no GitHub Actions **[a confirmar]**. Mitigação: se só (a) funcionar, aceitar o tempo maior em job separado e noturno.
