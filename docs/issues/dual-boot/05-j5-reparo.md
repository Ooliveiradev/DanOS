---
key: J5
issue: 89
parent: EJ
title: Ferramenta de reparo do bootloader (danos-boot-repair)
labels: type: feature | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Dependências:** {{J3}}

## Contexto
Atualizações do Windows, trocas de disco ou firmware podem remover ou reordenar as entradas de boot e deixar o DanOS inacessível. O usuário precisa de um comando simples que conserte isso sem apagar nada.

## Especificação

### Comando
`danos-boot-repair [--dry-run] [--from-live <raiz>]`

Verificações e correções, em ordem:
1. **Estado:** UEFI ativo? `efibootmgr -v` lista as entradas. Secure Boot ligado (`mokutil --sb-state`)?
2. **ESP do DanOS:** montada em `/boot/efi`, contém `shimx64.efi` e `grubx64.efi`? Se faltar, reinstalar com `grub-install --uefi-secure-boot` e `apt reinstall shim-signed grub-efi-amd64-signed`.
3. **Entrada de NVRAM:** existe uma entrada "DanOS"? Se não, criar com `efibootmgr --create` apontando para o `shimx64.efi`.
4. **Ordem de boot:** mostrar a ordem atual e, com confirmação, colocar o DanOS na frente (`efibootmgr -o`). Nunca apagar a entrada "Windows Boot Manager".
5. **Entrada do Windows no GRUB:** reexecutar a detecção ({{N4}}) e `update-grub`.
6. **Relatório** em pt-BR: o que estava errado, o que foi corrigido e o que não foi.

### Modo ISO live
Para quando o DanOS nem inicia: o usuário inicia a ISO live e roda `danos-boot-repair --from-live`. O comando localiza a raiz instalada, monta ESP e `/boot`, entra em `chroot` e executa as etapas acima. Se houver LUKS, pede a senha.

### Segurança
- Sempre mostrar o que vai fazer e pedir confirmação, exceto em `--dry-run`, que só imprime.
- Registrar em `/var/log/danos-boot-repair.log`.
- Nunca formatar, nunca remover entradas que não sejam as do DanOS, nunca alterar as chaves do Secure Boot.

### Integração
Atalho no menu do GRUB ("Reparar boot") só aponta para as instruções, porque o GRUB não executa o comando. Entrada de menu na ISO live e na documentação ({{N12}}).

## Tarefas
- [ ] Implementar `danos-boot-repair` (bash com `set -euo pipefail`, `shellcheck` limpo)
- [ ] Modo `--from-live` com `chroot` e LUKS
- [ ] Testes automatizados com `efibootmgr` simulado e em QEMU/OVMF ({{N10}})
- [ ] Documentar em `docs/guia-dual-boot.md`

## Critérios de aceite
- [ ] Recupera o boot do DanOS depois de apagar a entrada da NVRAM (em VM)
- [ ] Recupera depois de o Windows ter se colocado na frente da ordem de boot
- [ ] Não altera a entrada do Windows nem as chaves do Secure Boot
- [ ] `--dry-run` não modifica nada
