---
key: N6
parent: EJ
title: Validação em hardware real com Windows e Vanguard (Valorant)
labels: type: chore | area: hardware | priority: low | help wanted
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Dependências:** {{J3}}, {{N1}}

## Contexto
O Vanguard roda no kernel do Windows e não pode ser testado em VM. Também não vamos supor que o dual boot funciona: precisa ser comprovado em hardware real, a cada versão do DanOS e a cada mudança de bootloader.

## Pontos de partida (a confirmar nos testes)
- A Riot exige UEFI/GPT com Secure Boot ativo ([guia oficial](https://support.riotgames.com/en-us/riot/client/secure-boot-guide)). Conferir a política vigente de TPM e demais requisitos no dia do teste.
- Hipótese principal: como o DanOS não altera `PK`, `KEK` e `db`, o Vanguard enxerga um Secure Boot padrão.
- Hipótese a verificar: se instalar o GRUB ou alterar a `BootOrder` muda algo que o Vanguard avalie.

## Protocolo de teste
Pré-requisito: máquina real com UEFI, TPM 2.0, Windows 11, Valorant instalado e conta de testes (não usar a conta principal na primeira rodada).

| Passo | Verificação |
|---|---|
| 1. Base | Windows sem DanOS: `msinfo32` (Secure Boot ativado, UEFI), Valorant abre e entra em partida. |
| 2. Instalar DanOS (cenário C1 ou C3) | Windows inicia pelo menu do GRUB e pelo atalho {{N3}}. |
| 3. Windows após a instalação | `msinfo32` igual ao passo 1, BitLocker sem recuperação, Valorant abre. |
| 4. Windows Update | Aplicar uma atualização cumulativa. Verificar `BootOrder` e Valorant. |
| 5. Atualização do kernel/GRUB no DanOS | `apt upgrade` e `update-grub`. Reiniciar no Windows e testar. |
| 6. Reparo | Rodar `danos-boot-repair` ({{J5}}) e repetir o passo 3. |
| 7. Registro | Resultado em {{N1}} (máquina, firmware, versões). |

Registrar: erros do Vanguard (códigos VAN), versão do Vanguard e do Windows, saída de `efibootmgr -v` antes/depois, `mokutil --db`.

## Tarefas
- [ ] Escolher e documentar máquinas de teste
- [ ] Executar o protocolo e registrar os resultados em `docs/testes/`
- [ ] Repetir a cada release que mexa em boot
- [ ] Se houver falha, abrir issue com o código VAN e a configuração

## Critérios de aceite
- [ ] Protocolo executado sem falha em pelo menos 2 máquinas distintas
- [ ] Resultados publicados, inclusive as falhas

## Observações
Não oferecemos suporte a contornar o anticheat. Se uma configuração for bloqueada, a resposta é documentar a limitação.
