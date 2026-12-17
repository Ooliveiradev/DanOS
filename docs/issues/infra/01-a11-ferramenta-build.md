---
key: A11
parent: EA
title: Spike: escolher a ferramenta de geração da ISO (live-build 3.x não basta como está)
labels: type: docs | area: iso | priority: high | status: needs-decision
milestone: 0
size: L
---
**Épico:** {{EA}}
**Requisitos:** RF01, RF02, RNF05

## Problema
A primeira execução do CI (PR #90) falhou em `lb config`: `unrecognized option '--bootloaders'` e `'--updates'`. A causa é que o Ubuntu 24.04 e o 26.04 entregam o `live-build` **3.0~a57-1ubuntu\***, um fork da Canonical (verificado no índice do arquivo Ubuntu). O manual dessa versão aceita `--bootloader grub|syslinux|yaboot` (singular) e não menciona EFI. O esqueleto de `iso/` foi escrito com o formato do `live-build` 4 e 5, e não está provado que a série 3.x o entenda (layout de `package-lists`, `includes.chroot` e hooks).

Sem uma ISO que inicie em UEFI, nada do que vem depois (Secure Boot, dual boot) pode ser testado. Esta decisão precisa vir antes de {{A1}}.

## Escopo
Comparar as alternativas por protótipos curtos e registrar a escolha em `docs/decisoes/0002-ferramenta-de-build-da-iso.md`.

## Alternativas a avaliar
| ID | Alternativa | Observações iniciais |
|---|---|---|
| O1 | `live-build` 3.x do Ubuntu com `livecd-rootfs` (o caminho da Canonical) | `livecd-rootfs` 26.04.38 existe no arquivo do 26.04. Tende a ser complexo e pouco documentado para uso externo. |
| O2 | `live-build` moderno (Debian, série 5) rodando em contêiner Debian, apontado para o espelho do Ubuntu | Opções `--bootloaders` e `grub-efi` existem nessa série. Suporte ao modo Ubuntu e ao `casper` é **a verificar**. |
| O3 | Remasterizar a ISO oficial do Kubuntu (descompactar o `squashfs`, personalizar em `chroot`, recompactar, remontar com `xorriso`) | Mantém `shim`, GRUB assinado, `casper` e estrutura de boot UEFI/BIOS já prontos. Depende de fixar a ISO base por hash e de renomear marcas (ver `TRADEMARKS.md`). |
| O4 | `mmdebstrap` + scripts próprios + `casper` e GRUB montados à mão | Máximo controle, máximo trabalho. `mmdebstrap` existe nos dois arquivos. |

`cubic` e `ubuntu-image` não estão no arquivo oficial do 24.04 nem do 26.04 (verificado). Não entram sem outra fonte.

## Critérios de decisão (cada um com nota de 0 a 3)
1. Gera ISO que inicia em **UEFI e BIOS** no QEMU.
2. Mantém `shim` e GRUB assinados, compatíveis com Secure Boot (necessário para {{D5}}).
3. Sessão live funcional com autologin ({{B1}}) e instalador integrado ({{D1}}, {{D2}}).
4. Reprodutibilidade (versões fixadas, ver {{A10}}).
5. Tempo de build e uso de disco em runner do GitHub.
6. Esforço de manutenção a cada release do Ubuntu.
7. Risco de marca e licença ao redistribuir (ver `TRADEMARKS.md`).

## Tarefas
- [ ] Definir o ambiente de teste do spike (contêiner, QEMU, OVMF) e o roteiro de verificação
- [ ] Protótipo de O3 até "boot no QEMU em UEFI e BIOS", cronometrado
- [ ] Protótipo de O2 até o mesmo ponto, cronometrado
- [ ] Leitura e teste curto de O1 para estimar o esforço
- [ ] Preencher a matriz de critérios com os resultados medidos
- [ ] Escrever o ADR 0002 com a decisão, os dados e os próximos passos para {{A1}}
- [ ] Atualizar `docs/03-arquitetura.md`, `scripts/build-iso.sh` e a pasta `iso/` conforme a decisão

## Critérios de aceite
- [ ] Pelo menos duas alternativas provaram boot em QEMU UEFI, com log anexado
- [ ] ADR 0002 mesclado, com a matriz e a decisão
- [ ] {{A1}} atualizada com o plano de implementação da ferramenta escolhida

## Riscos e pontos em aberto
- Time-box: 2 dias por protótipo. Se nenhuma opção funcionar nesse prazo, registrar o bloqueio e reavaliar o escopo.
- A redistribuição de uma ISO modificada do Kubuntu exige tirar o nome e o logotipo do Ubuntu e do Kubuntu. Verificar a política vigente da Canonical antes de publicar.
