---
key: D3
size: L
---
**Épico:** {{ED}}
**Requisitos:** RF03
**Dependências:** {{D2}}

## Problema
O sistema instalado precisa iniciar em computadores com UEFI e com BIOS legada. O bootloader é o ponto onde dual boot e Secure Boot se encontram, então erros aqui são caros.

## Dados verificados (24.04 e 26.04)
Existem: `grub-common`, `grub-pc` e `grub-pc-bin` (BIOS), `grub-efi-amd64-bin` e `grub-efi-amd64-signed` (UEFI), `shim-signed`, `efibootmgr`, `os-prober`, `dosfstools`. A configuração do Kubuntu usa `efiSystemPartition: /boot/efi`.

## Escopo
Configurar o módulo `bootloader` do Calamares e os pacotes de GRUB para UEFI e BIOS. **Secure Boot** (cadeia assinada) é tratado em {{D5}}. **Entrada do Windows** em {{J3}}.

## Especificação
- **UEFI:** GRUB EFI instalado na ESP montada em `/boot/efi`, com entrada de NVRAM "DanOS". Pacotes `grub-efi-amd64-signed`, `shim-signed` e `efibootmgr` no sistema instalado.
- **BIOS:** `grub-pc` instalado no disco escolhido (MBR ou GPT com partição `bios_grub`). O Calamares cria a partição BIOS boot quando necessário.
- **Detecção:** o modo é escolhido pelo firmware com que a ISO foi iniciada (`/sys/firmware/efi`).
- **ESP:** FAT32, tamanho padrão de 512 MiB, sem apagar uma ESP existente (preservar a de outro sistema).
- **Fallback:** instalar também no caminho de fallback UEFI (`\EFI\BOOT\BOOTX64.EFI`) apenas se não houver outro bootloader nele. Documentar o impacto no dual boot.
- **Tempo e padrão do menu:** 5 s, último sistema usado como padrão ({{J3}}).
- **Parâmetros de kernel:** `quiet splash` e nada que desabilite mitigações de segurança.
- **Confirmar** os nomes das chaves do `bootloader.conf` do Calamares 3.3 na documentação antes de escrever.

## Tarefas
- [ ] `bootloader.conf` e módulos relacionados (`grubcfg`, `initramfs`)
- [ ] Pacotes de GRUB corretos na imagem de origem
- [ ] Teste em VM UEFI (OVMF) e BIOS (SeaBIOS), disco vazio
- [ ] Teste com disco que já tem uma ESP de outro sistema (ESP preservada)
- [ ] Teste de boot em disco NVMe e SATA virtuais

## Critérios de aceite
- [ ] T-INS-01 (UEFI) e T-INS-02 (BIOS) passam
- [ ] Reiniciar a VM instalada chega ao login nos dois casos
- [ ] Uma ESP pré-existente de outro sistema continua intacta
