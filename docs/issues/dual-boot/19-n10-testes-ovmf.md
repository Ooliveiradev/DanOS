---
key: N10
parent: EJ
title: Testes automatizados de boot com OVMF e Secure Boot (CI)
labels: type: feature | area: ci | priority: medium
milestone: 1
size: L
---
**Épico:** {{EJ}}
**Dependências:** {{A3}}, {{D5}}

## Contexto
A maior parte da cadeia de boot pode ser testada em CI com QEMU e OVMF, sem Windows real. O que não dá para automatizar (Windows real, Vanguard) vai para {{N6}}.

## Especificação

### Ambiente
- QEMU com OVMF com Secure Boot: `OVMF_CODE_4M.secboot.fd` e `OVMF_VARS_4M.ms.fd` (variáveis com as chaves Microsoft inscritas), do pacote `ovmf` do Ubuntu.
- TPM emulado com `swtpm`.
- Disco de teste com a ESP do DanOS e uma **ESP falsa do Windows** contendo `\EFI\Microsoft\Boot\bootmgfw.efi` (um aplicativo EFI mínimo que imprime um marcador).

### Casos
| ID | Caso | Esperado |
|---|---|---|
| T-BOOT-01 | Boot do DanOS instalado com Secure Boot | `mokutil --sb-state` ativo. |
| T-BOOT-02 | Menu do GRUB lista "Windows" com a ESP falsa | Entrada presente. |
| T-BOOT-03 | Sem a ESP do Windows | Entrada oculta, sem erro. |
| T-BOOT-04 | `PK`/`KEK`/`db` antes e depois da instalação | Hashes idênticos. |
| T-BOOT-05 | `db` apenas com CA 2011 e `shim` correspondente ({{N7}}) | Inicia. |
| T-BOOT-06 | `danos-boot-repair` após apagar a entrada de NVRAM ({{J5}}) | Boot restaurado. |
| T-BOOT-07 | `danos-reboot-to windows` ({{N3}}) | `BootNext` gravado e consumido. |

### Limitações documentadas
O aplicativo falso do Windows não é assinado pela Microsoft. Para testar o *chainload* sob Secure Boot, usar um stub assinado com uma chave de teste inscrita no `db` da VM. Isso valida o mecanismo, não o Windows real.

### Integração
Job novo `boot-test` no GitHub Actions, depois do `build-iso`, com artefatos de log e captura de tela em falha. Limite de 20 min.

## Tarefas
- [ ] Imagem de disco de teste e stub EFI
- [ ] Scripts QEMU/OVMF/swtpm
- [ ] Automatizar a leitura de resultado (serial, ou captura de tela com comparação)
- [ ] Workflow `boot-test` com permissões mínimas e actions fixadas por SHA

## Critérios de aceite
- [ ] T-BOOT-01 a T-BOOT-07 verdes no CI
- [ ] Falha gera log e captura de tela como artefato
