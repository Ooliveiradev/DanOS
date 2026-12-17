---
key: N1
parent: EJ
title: Matriz de firmwares e hardware testados para dual boot
labels: type: docs | area: hardware | priority: low | help wanted
milestone: 4
size: S
---
**Épico:** {{EJ}}
**Dependências:** {{J1}}

## Contexto
O comportamento de Secure Boot, TPM e ordem de boot varia por fabricante. Sem uma matriz pública de testes, não sabemos onde o dual boot funciona.

## Especificação
Criar `docs/hardware-dual-boot.md` com uma tabela por máquina:
| Campo | Exemplo |
|---|---|
| Fabricante e modelo | Dell XPS 13 9310 |
| Versão do firmware (BIOS/UEFI) e data | 3.12.0, 2025-02 |
| CA 2023 presente em `db` | sim, não, desconhecido ({{N7}}) |
| Secure Boot, TPM 2.0 | ativados |
| Windows (versão/build) | 11 24H2 |
| DanOS (versão) | 0.2.0 |
| Resultado | DanOS inicia, Windows inicia, Valorant abre, BitLocker intacto |
| Observações | Windows Update reordenou o boot |

Incluir um **modelo de relatório** (template de issue) para a comunidade enviar resultados, com instruções para coletar `efibootmgr -v`, `mokutil --sb-state` e `mokutil --db`.

## Tarefas
- [ ] Criar o documento e o template de issue "Relatório de dual boot"
- [ ] Definir como coletar os dados sem expor informações pessoais (número de série, chave de produto)
- [ ] Preencher com as máquinas do mantenedor

## Critérios de aceite
- [ ] Documento publicado com pelo menos 3 máquinas
- [ ] Template de relatório disponível
