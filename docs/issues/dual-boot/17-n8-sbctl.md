---
key: N8
parent: EJ
title: Modo avançado e opcional, chaves próprias do Secure Boot com sbctl
labels: type: feature | area: security | priority: low | status: needs-decision
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Dependências:** {{D5}}, {{N5}}

## Contexto
Algumas pessoas querem controlar suas próprias chaves do Secure Boot. É uma opção legítima para usuários avançados, mas **não é o caminho padrão** do DanOS e **não é suportada oficialmente em dual boot** com Windows. O motivo está no ADR 0001.

## Riscos que a interface deve explicar
- **Windows Update:** atualizações de `db` e `dbx` do Windows são assinadas por uma KEK da Microsoft. Sem ela no `KEK`, não aplicam.
- **BitLocker:** muda o PCR 7 e pede a chave de recuperação ({{N5}}).
- **Vanguard:** há relatos de comunidade de erro `VAN STATUS_SB_POLICY` com chaves personalizadas, sem confirmação oficial.
- **Firmware:** exige *Setup Mode* e alguns firmwares reagem mal. Tela preta com GPUs sem a *Option ROM CA* no `db`.

## Especificação (se aprovada)
- Ferramenta: `sbctl` (`create-keys`, `enroll-keys`, `sign-all`, `verify`).
- O `db` deve incluir **as duas gerações** de certificados Microsoft: UEFI CA e Windows CA, 2011 e 2023, mais a *Option ROM UEFI CA*. Verificar quais o `sbctl` embute, e acrescentar manualmente os que faltarem.
- Kernel e GRUB assinados com a chave do usuário. Gancho no `apt` para reassinar a cada atualização.
- Fluxo com confirmação dupla, backup das chaves originais do firmware (`efi-readvar`) e instruções de restauração.
- Modo visível em `danos-secureboot-status` ({{D5}}) como "chaves próprias".

## Tarefas
- [ ] Decidir se o modo entra no produto ou só em documentação
- [ ] Se entrar: ferramenta, avisos, backup/restauração e testes em OVMF
- [ ] Escrever o guia com os riscos acima

## Critérios de aceite
- [ ] Decisão registrada no ADR
- [ ] Se implementado: restauração das chaves originais funciona em VM
- [ ] Desativado por padrão e fora do instalador padrão
