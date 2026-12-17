---
key: G2
size: M
---
**Épico:** {{EG}}
**Dependências:** {{A1}}, {{A2}}

## Problema
Notebooks e placas recentes dependem de kernel e firmware novos. Escolher o kernel errado deixa o Wi-Fi, o áudio ou a GPU sem funcionar, e o firmware pesa na ISO.

## Dados verificados (arquivos do Ubuntu)
| Item | 24.04 | 26.04 |
|---|---|---|
| Kernel | `linux-generic-hwe-24.04` 7.0.0-44 | `linux-generic` 7.0.0-48 (e `linux-generic-hwe-26.04` 7.0.0-48) |
| `linux-firmware` | 20240318 | 20260319 |
| `intel-microcode` | 3.20260210 | 3.20260210 |
| `amd64-microcode` | 3.20251202 | 3.20251202 |
| `linux-modules-7.0.0-48-generic` (26.04) | | 160 MiB instalados |

O pacote `linux-firmware` aparece como metapacote em 26.04 (tamanho próprio quase zero), com o peso nos pacotes divididos que ele depende. O tamanho real do conjunto de firmware deve ser medido no build.

## Decisões a registrar
1. **Kernel:** `linux-generic` (ou `-hwe`, conforme a base escolhida em {{A2}}). Documentar como o usuário atualiza o kernel e como volta a um anterior.
2. **Firmware:** manter o conjunto completo (compatibilidade) ou reduzir (tamanho). Padrão: completo, porque falta de firmware é a causa mais comum de "não funciona", e medir o impacto em {{H4}}.
3. **Microcode:** `intel-microcode` e `amd64-microcode` sempre instalados (correções de segurança de CPU). `intel-microcode` ocupa 20,5 MiB.
4. **Parâmetros de kernel:** `quiet splash`. Nada que desligue mitigações.

## Tarefas
- [ ] Definir o meta-pacote de kernel conforme a base
- [ ] Medir o tamanho do conjunto de firmware instalado e registrar
- [ ] Verificar que Wi-Fi e Bluetooth comuns (Intel, Realtek, MediaTek, Broadcom) têm firmware na imagem
- [ ] Documentar como instalar um kernel mais novo ou antigo
- [ ] Testar boot em pelo menos 2 máquinas reais com hardware diferente ({{G1}})

## Critérios de aceite
- [ ] Wi-Fi, Bluetooth, áudio e GPU funcionam nas máquinas de teste sem passos manuais
- [ ] Tamanho do firmware registrado e dentro do orçamento de {{H4}}, ou desvio justificado
