---
key: N9
parent: EJ
title: Avaliar bootloader alternativo (Limine, rEFInd ou .efi próprio)
labels: type: feature | area: installer | priority: low | status: needs-decision
milestone: 4
size: L
---
**Épico:** {{EJ}}
**Dependências:** {{J3}}, {{N2}}

## Contexto
O ADR 0001 escolhe o GRUB como ponto de partida porque é o caminho assinado e suportado pelo Ubuntu. Esta issue existe para reavaliar quando o GRUB se tornar um limite real.

## Gatilhos para reavaliar
- Tempo de boot do menu acima de 3 s em hardware moderno.
- Limitações do tema (sem blur real, sem animações, mouse limitado).
- Problemas recorrentes de compatibilidade com firmwares.

## Opções
| Opção | Prós | Contras |
|---|---|---|
| GRUB (atual) | Assinado e mantido pelo Ubuntu, `shim` pronto. | Visual limitado. |
| `systemd-boot` | Simples, rápido. | Fluxo de Secure Boot com `shim` não é o padrão do Ubuntu. |
| rEFInd | Detecta sistemas sozinho, boa personalização. | Precisa de assinatura própria sob Secure Boot (MOK). |
| Limine | Moderno e leve. | Idem, e menos adotado em desktop. |
| `.efi` próprio (Rust, `uefi-rs`) | Controle total do visual. | Assinatura via MOK, manutenção alta, só suporte básico de hardware. |

Todas as alternativas ao GRUB exigem um caminho de assinatura (MOK com `shim`, ou chaves próprias). Isso precisa ser resolvido antes de qualquer migração.

## Tarefas
- [ ] Definir métricas (tempo até o menu, compatibilidade, esforço)
- [ ] Protótipo com Limine ou rEFInd assinado via MOK, em VM OVMF
- [ ] Comparar e registrar a conclusão no ADR

## Critérios de aceite
- [ ] Relatório comparativo publicado
- [ ] Decisão de manter o GRUB ou migrar, com justificativa
