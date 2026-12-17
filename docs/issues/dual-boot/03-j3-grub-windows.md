---
key: J3
issue: 87
parent: EJ
title: GRUB com shim assinado listando e iniciando o Windows
labels: type: feature | area: installer | priority: low
milestone: 4
size: L
---
**Épico:** {{EJ}}
**Requisitos:** RF90, RF05
**Dependências:** {{D5}}, {{J1}}, {{N4}}, {{N7}}

## Contexto
Implementa a Arquitetura 3 do ADR 0001. O firmware inicia o `shim` (assinado pela Microsoft), que inicia o GRUB (assinado pelo Ubuntu). O GRUB lista o DanOS e o Windows, e inicia o `bootmgfw.efi` por *chainload* sem reboot. O Secure Boot e as chaves do firmware não são alteradas.

## Especificação

### Cadeia de boot
```
UEFI -> shimx64.efi (CA Microsoft) -> grubx64.efi (Canonical) -> kernel assinado do DanOS
                                          \-> \EFI\Microsoft\Boot\bootmgfw.efi (Windows)
```
Pacotes: `shim-signed`, `grub-efi-amd64-signed`. A instalação usa `--uefi-secure-boot`.

### Entrada do Windows
Preferir uma entrada própria em `/etc/grub.d/40_danos_windows`, em vez de depender só do `os-prober`:
- O `os-prober` monta partições para investigar, é lento e já vem desligado ou instável em algumas versões do Ubuntu.
- A entrada própria usa dados guardados pelo instalador ({{N4}}): UUID/PARTUUID da ESP que contém o Windows.

Modelo da entrada:
```
menuentry "Windows" --class windows --class os $menuentry_id_option 'danos-windows' {
    insmod part_gpt
    insmod fat
    insmod chain
    search --fs-uuid --no-floppy --set=root <UUID_DA_ESP_DO_WINDOWS>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
```
Sob Secure Boot o `chainloader` funciona via `shim`, que expõe a verificação ao GRUB. O firmware valida o `bootmgfw.efi` contra o `db` (certificados Windows da Microsoft, que continuam intactos).

### ESP e disco do Windows
- **Mesmo disco, ESP compartilhada:** instalar o GRUB em `\EFI\danos\` e não tocar em `\EFI\Microsoft\`. Se a ESP for pequena (100 MiB), verificar o espaço livre antes.
- **Windows em outro disco (Disco X):** não escrever na ESP do Windows. O DanOS usa a própria ESP e só referencia a do Windows.
- Registrar uma entrada de NVRAM do DanOS com `efibootmgr` e **não** alterar a entrada "Windows Boot Manager".

### Ordem de boot e padrão
- Menu com tempo de espera configurável (padrão 5 s) e último sistema usado como padrão (`GRUB_DEFAULT=saved`, `GRUB_SAVEDEFAULT=true`).
- Atualização automática: `update-grub` regenera a entrada quando o kernel muda, sem tocar na entrada do Windows.

### Casos especiais
- Windows desinstalado ou disco removido: a entrada é ocultada se a ESP não existir (`if search ...`), sem erro no menu.
- Duas instalações do Windows: uma entrada por ESP detectada.

## Tarefas
- [ ] Script `/etc/grub.d/40_danos_windows` e integração com o instalador
- [ ] Instalação do GRUB assinado com `--uefi-secure-boot`
- [ ] Persistir UUID da ESP do Windows em `/etc/danos/boot.conf`
- [ ] Ocultar a entrada quando o Windows sumir
- [ ] Teste em OVMF com Secure Boot ({{N10}})
- [ ] Teste em hardware real com Windows 11

## Critérios de aceite
- [ ] Com Secure Boot ligado, DanOS e Windows iniciam pelo menu
- [ ] `mokutil --sb-state` mostra ativo nos dois sistemas
- [ ] `PK`, `KEK` e `db` do firmware idênticos antes e depois da instalação
- [ ] Atualizar o kernel e rodar `update-grub` não quebra a entrada do Windows

## Riscos
- Firmware sem a CA 2023 em `db` pode não aceitar um shim novo. Tratado em {{N7}}.
- Windows Update pode recolocar o Windows na frente da ordem de boot. Tratado em {{J5}}.
