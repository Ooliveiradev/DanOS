---
key: N7
parent: EJ
title: Compatibilidade com as CAs Microsoft 2011 e 2023 (shim e Windows)
labels: type: feature | area: security | priority: high
milestone: 1
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF05
**Dependências:** {{D3}}

## Contexto
Os certificados Microsoft de 2011 usados no Secure Boot estão sendo substituídos pelos de 2023. Segundo a [orientação da Microsoft para distribuições Linux](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/linux-distribution-guidance-handling-2023keys?view=windows-11), a assinatura de componentes de terceiros passou da *Microsoft UEFI CA 2011* para a *Microsoft UEFI CA 2023* e a *Option ROM CA 2023*, em junho de 2026. A expiração em si não impede o boot (o firmware não verifica datas), mas **shims novos assinados só pela CA 2023 não iniciam em máquinas cujo `db` ainda não a contém**.

A *Windows Production PCA 2011* (bootloader do Windows) expira em outubro de 2026, e novos gerenciadores de boot do Windows migram para a *Windows UEFI CA 2023*.

## Especificação

### O que verificar
1. **Qual CA assinou o `shim` que o Ubuntu entrega** (`sbverify --list`, `pesign -S -i`). Quando houver mais de uma versão ou assinatura, registrar a combinação.
2. **Quais CAs estão no `db` da máquina** (`mokutil --db`, `efi-readvar -v db`). Classificar o hardware: só 2011, 2011 e 2023, só 2023.
3. Comportamento de cada combinação:
| `db` da máquina | `shim` assinado por | Resultado esperado |
|---|---|---|
| 2011 | 2011 | Inicia. |
| 2011 | 2023 apenas | **Não inicia** até o `db` ser atualizado. |
| 2011 + 2023 | qualquer | Inicia. |
| 2023 apenas | 2011 | Depende do firmware, validar. |

### Mitigações no DanOS
- Detectar o problema no instalador antes de gravar o bootloader: mostrar aviso se o `db` não tiver a CA exigida pelo `shim` que será instalado.
- Orientar o usuário a aplicar atualizações de firmware e do `db` (Windows Update e LVFS/`fwupd`) antes de instalar.
- Se necessário, oferecer o `shim` compatível com a CA que o firmware aceita, enquanto o Ubuntu disponibilizar as duas versões.
- Acompanhar revogações (`dbx`) e atualizações SBAT do `shim`.

### Windows
Como o DanOS não altera `db` e `dbx`, o Windows continua recebendo as atualizações de certificados da Microsoft. Verificar que a instalação do DanOS não impede essa atualização.

### Documentação
Seção "Secure Boot e as CAs de 2023" em `docs/09-guia-usuario.md` e no guia de dual boot, com o resumo da tabela acima e os comandos de diagnóstico.

## Tarefas
- [ ] Inspecionar o `shim` e o GRUB assinados do Ubuntu da base escolhida e documentar as assinaturas
- [ ] Teste em OVMF com `db` só 2011, 2011+2023 ({{N10}})
- [ ] Verificação no instalador com mensagem em pt-BR
- [ ] Documentar atualização de firmware e LVFS
- [ ] Acompanhar anúncios do Ubuntu sobre `shim` e CA 2023

## Critérios de aceite
- [ ] Matriz de compatibilidade `db` x `shim` documentada e testada
- [ ] Instalador avisa antes de instalar quando o firmware pode recusar o `shim`
- [ ] Nenhuma alteração em `PK`, `KEK`, `db` ou `dbx` feita pelo DanOS
