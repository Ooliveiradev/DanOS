---
key: N4
parent: EJ
title: Detecção do Windows, da ESP e do disco do Windows (inclui outro disco)
labels: type: feature | area: installer | priority: low
milestone: 4
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF90
**Dependências:** {{J1}}

## Contexto
O Windows pode estar no mesmo disco ou em outro (por exemplo um segundo NVMe ou SSD, o "Disco X"). O instalador precisa encontrá-lo com segurança, sem montar nem alterar nada.

## Especificação

### Algoritmo de detecção (somente leitura)
1. Listar discos e partições com `lsblk -J -o NAME,TYPE,PARTTYPE,PARTUUID,UUID,FSTYPE,SIZE,MODEL,SERIAL,TRAN`.
2. Candidatos a ESP: partições com `PARTTYPE = c12a7328-f81f-11d2-ba4b-00a0c93ec93b` e sistema de arquivos `vfat`.
3. Montar cada candidata **somente leitura** (`mount -o ro,noexec,nodev,nosuid`) e procurar `\EFI\Microsoft\Boot\bootmgfw.efi`. Desmontar ao fim.
4. Partição do Windows: NTFS com `\Windows\System32` presente (montagem somente leitura), ou partição "Microsoft reserved" (`e3c9e316-0b5c-4db8-817d-f92df00215ae`) vizinha.
5. Resultado persistido em `/etc/danos/boot.conf`: `PARTUUID` e `UUID` da ESP, `PARTUUID` da partição do Windows, modelo e número de série do disco, para reconhecer o disco se os nomes `/dev/nvme*` mudarem.

### Casos
| Caso | Comportamento |
|---|---|
| Mesmo disco | ESP compartilhada: instalar o DanOS em `\EFI\danos\` sem tocar em `\EFI\Microsoft\`. |
| Outro disco (Disco X) | Não escrever na ESP do Windows. Referenciá-la por UUID no GRUB ({{J3}}). |
| Vários Windows | Listar cada um e deixar o usuário escolher quais entram no menu. |
| Disco USB | Não incluir por padrão, avisar. |
| Disco ausente depois | Ocultar a entrada, sem erro ({{J3}}). |
| BitLocker na partição do sistema | A ESP continua legível. Registrar a flag para avisos ({{N5}}). |

### Segurança e privacidade
- Nunca ler arquivos do usuário. Só procurar os caminhos acima.
- Sem enviar nada para a rede. Dados ficam locais, o número de série não entra em relatórios.

## Tarefas
- [ ] Biblioteca de detecção (shell ou Python) com saída JSON
- [ ] Testes com imagens de disco simuladas (ESP e Windows falsos)
- [ ] Integração com Calamares (módulo de verificação) e com `/etc/grub.d/40_danos_windows`
- [ ] Cobrir NVMe, SATA, USB e discos com setor 4Kn

## Critérios de aceite
- [ ] Encontra o Windows no mesmo disco e em outro disco, nos testes com imagens
- [ ] Nenhuma gravação nos discos durante a detecção (verificado com montagem somente leitura e checksum antes/depois)
- [ ] `boot.conf` gerado corretamente
