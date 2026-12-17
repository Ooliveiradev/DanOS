---
key: D8
size: XL
---
**Épico:** {{ED}}
**Requisitos:** RF33
**Dependências:** {{D3}}

## Problema
Uma atualização pode quebrar o sistema. Snapshots permitem voltar ao estado anterior. A abordagem comum é Btrfs com subvolumes e uma ferramenta de snapshot, mas o conjunto de peças disponíveis no Ubuntu é menor do que se imagina.

## Dados verificados (24.04 e 26.04)
| Item | Situação |
|---|---|
| `btrfs-progs` | existe (6.6.3 e 6.17.1) |
| `snapper` | existe (0.10.6) |
| `timeshift` | existe (24.01.1 no 24.04 e 25.12.4 no 26.04) |
| `apt-btrfs-snapshot` | existe (3.5.7 e 4.0.1) |
| `btrfs-assistant` | existe **só no 26.04** (2.2) |
| `snapper-gui` | existe |
| **`grub-btrfs`** | **não existe em nenhuma das bases** |
| Calamares | oferece `btrfs` como sistema de arquivos no particionamento (configuração do Kubuntu) |

A ausência do `grub-btrfs` significa que "entrada de rollback no menu do GRUB" não vem pronta do repositório do Ubuntu.

## Escopo
Btrfs opcional no instalador, com subvolumes, snapshots automáticos antes de atualizações e uma forma de **reverter**.

## Especificação
- **Subvolumes:** `@` (raiz) e `@home`, e talvez `@log` e `@snapshots`. Confirmar a sintaxe de subvolumes do módulo `mount` do Calamares 3.3.
- **Ferramenta:** `snapper`, com `apt-btrfs-snapshot` ou ganchos do `apt` para tirar snapshot antes de `apt upgrade`. Alternativa: Timeshift. A decisão deve considerar o suporte de cada um no 26.04 e a integração com o KDE (`btrfs-assistant` existe só no 26.04).
- **Rollback:** duas formas, a decidir:
  1. Pelo sistema em execução, com a ferramenta gráfica.
  2. Pelo menu de boot. Sem `grub-btrfs`, exige script próprio de geração de entradas do GRUB (`/etc/grub.d/`) ou outro mecanismo. Estimar o custo antes de prometer.
- **Retenção:** limite de espaço e de número de snapshots, com limpeza automática.
- **Interação com LUKS ({{D4}}) e com dual boot:** o rollback não pode alterar a ESP nem o bootloader do Windows.
- **Aviso:** snapshots **não** substituem backup (ficam no mesmo disco).

## Tarefas
- [ ] Spike: protótipo Btrfs + `snapper` em VM, com um rollback bem-sucedido
- [ ] Decidir `snapper` ou `timeshift`, registrar a escolha
- [ ] Decidir o mecanismo de rollback pelo boot e estimar o esforço
- [ ] Opção Btrfs no instalador com subvolumes
- [ ] Gancho de snapshot antes de atualizações
- [ ] Testes: atualização que quebra o sistema, depois rollback
- [ ] Dividir esta issue em issues menores depois do spike

## Critérios de aceite
- [ ] Rollback funciona em VM depois de uma atualização proposital quebrada
- [ ] Limpeza automática mantém o uso de disco sob o limite
- [ ] Aviso de "não é backup" aparece na interface

## Observação
Issue XL por incerteza. O spike define o escopo real.
