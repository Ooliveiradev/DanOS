---
key: A3
size: L
---
**Épico:** {{EA}}
**Requisitos:** RF02, RF03
**Dependências:** {{A1}}

## Problema
Uma ISO que compila pode não iniciar. Sem teste automático de boot, uma mudança de pacote ou de configuração só mostra o defeito depois de alguém gravar um pendrive.

## Escopo
Um job de CI que inicia a ISO gerada em QEMU, em **UEFI** e em **BIOS**, e decide pass/fail por sinais objetivos.

## Dados verificados
`qemu-system-x86`, `ovmf` e `swtpm` existem nos arquivos do 24.04 e do 26.04. Caminhos exatos dos arquivos de firmware devem ser confirmados com `dpkg -L ovmf` na base escolhida.

## Especificação
- **UEFI:** `qemu-system-x86_64 -machine q35 -m 4096 -smp 2 -drive if=pflash,...OVMF_CODE... -drive if=pflash,...OVMF_VARS... -cdrom danos.iso -display none -serial file:serial.log -monitor unix:...`
- **BIOS:** mesmo comando sem OVMF.
- **Aceleração:** verificar `/dev/kvm` no runner. Se não existir, usar `-accel tcg` e aumentar os tempos limite.
- **Sinal principal de sucesso:** o log serial contém o alvo gráfico do systemd (`Reached target Graphical Interface`) com `console=ttyS0` e `systemd.show_status=1` na linha de comando do kernel. O texto exato deve ser confirmado na primeira execução e fixado no script.
- **Sinal secundário:** captura de tela via QMP (`screendump`) anexada como artefato, para inspeção humana. Não é critério automático nesta issue.
- **Falha:** `kernel panic`, `emergency mode`, tempo limite (padrão 5 minutos em KVM, 15 em TCG).
- Secure Boot entra em {{N10}}, não aqui.

## Tarefas
- [ ] Script `scripts/boot-test.sh` com parâmetros `--uefi` e `--bios`
- [ ] Parâmetros de kernel de teste via menu do bootloader ou por `-append` (conforme a ferramenta de {{A11}})
- [ ] Job `boot-test` no workflow, com `needs: build`, artefatos de log e captura
- [ ] Documentar como rodar localmente
- [ ] Teste negativo: ISO propositalmente quebrada deve falhar o job (prova que o teste detecta erro)

## Critérios de aceite
- [ ] T-BLD-03 (boot UEFI e BIOS) automatizado e verde
- [ ] Job falha com a ISO quebrada do teste negativo
- [ ] Duração total do job registrada na issue

## Riscos
- Em TCG (sem KVM) o boot de um desktop completo pode ser lento demais. Alternativa: validar apenas o alvo `multi-user` e deixar o gráfico para teste noturno.
