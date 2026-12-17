---
key: D5
issue: 49
title: Secure Boot com shim assinado
labels: type: feature | area: installer | priority: high
milestone: 1
size: L
---
**Épico:** {{ED}}
**Requisitos:** RF05
**Dependências:** {{D3}}, {{N7}}

## Contexto
O Secure Boot precisa funcionar na instalação padrão do DanOS e é pré-requisito do dual boot (Vanguard exige Secure Boot ativo no Windows). A abordagem é a do ADR 0001: usar a cadeia assinada do Ubuntu e **não** trocar chaves do firmware.

## Especificação

### Cadeia e pacotes
- `shim-signed` e `grub-efi-amd64-signed` na ISO e no sistema instalado. O kernel é o assinado do Ubuntu.
- Instalação do GRUB com `--uefi-secure-boot`. Calamares configurado para isso no módulo `bootloader`.
- Sessão live também deve iniciar com Secure Boot ligado (ISO com `shim` e GRUB assinados).

### Módulos de kernel de terceiros (NVIDIA, VirtualBox)
Módulos DKMS não são assinados pelo Ubuntu e o kernel recusa carregá-los sob Secure Boot. Fluxo:
1. Preferir drivers NVIDIA **pré-compilados e assinados** do Ubuntu (`linux-modules-nvidia-*`), que evitam o problema.
2. Se DKMS for inevitável, gerar uma chave MOK e enrolar com `mokutil --import`, pedindo uma senha de uso único.
3. No próximo boot aparece o MokManager (tela azul). Mostrar um aviso claro, com instruções passo a passo, antes do reinício.
4. Documentar o fluxo em `docs/09-guia-usuario.md`.

### Estado e diagnóstico
`danos-secureboot-status` (ou seção no app de Aparência/Configurações) mostra: Secure Boot ativo, cadeia atual, módulos não assinados, validade e origem do `shim`.

## Tarefas
- [ ] Incluir pacotes assinados na ISO e no instalador
- [ ] Configurar o módulo `bootloader` do Calamares para `--uefi-secure-boot`
- [ ] Fluxo MOK para DKMS com tela de orientação
- [ ] Preferir módulos NVIDIA assinados ({{D6}})
- [ ] Teste em VM OVMF com Secure Boot ({{N10}}) e hardware real

## Critérios de aceite
- [ ] T-INS-04: instala e inicia com Secure Boot ligado, `mokutil --sb-state` ativo
- [ ] NVIDIA funciona com Secure Boot, via módulo assinado ou MOK
- [ ] Instalação não altera `PK`, `KEK` nem `db`

## Fora de escopo
Chaves próprias do usuário ({{N8}}) e *Unified Kernel Images* próprias.
