---
key: B7
size: S
---
**Épico:** {{EB}}
**Requisitos:** RNF01
**Dependências:** {{B1}}

## Problema
Com 2 a 4 GiB de RAM, o sistema fica lento quando a memória acaba. Swap comprimido em RAM (zram) ajuda e custa pouco, mas as configurações padrão variam e podem piorar a experiência se mal ajustadas.

## Dados verificados
`systemd-zram-generator` existe no 24.04 (1.1.2) e no 26.04 (1.2.1). `zram-tools` também existe nas duas bases. Escolha: **`systemd-zram-generator`**, por ser configurado por arquivo e integrado ao `systemd`.

## Especificação
- Arquivo `/etc/systemd/zram-generator.conf` com um dispositivo `zram0`, tamanho proporcional à RAM (limite superior definido por medição), algoritmo de compressão `zstd`.
- Parâmetros de memória em `/etc/sysctl.d/`: `vm.swappiness` e `vm.page-cluster`. Valores iniciais **a determinar por medição** (a recomendação comum para zram é aumentar o `swappiness`, mas deve ser medida neste sistema).
- Interação com o swap do instalador: não criar swap em disco por padrão. Hibernação só com swap em partição, escolhida no instalador (`docs/06-instalador.md`).
- Dados no CI: manter simples, apenas verificar que o dispositivo é criado.

## Tarefas
- [ ] Incluir o pacote e a configuração em `danos-defaults` ({{A9}})
- [ ] Testar em VM com 2 GiB: abrir carga que consome mais de 2 GiB e comparar com e sem zram
- [ ] Escolher e documentar os valores de `swappiness` e tamanho com base na medição
- [ ] Verificar `zramctl` e `swapon --show` após o boot

## Critérios de aceite
- [ ] `swapon --show` lista `/dev/zram0` no primeiro boot
- [ ] Em VM de 2 GiB, a carga de teste termina sem travar o sistema
- [ ] Valores escolhidos justificados na issue com os números medidos
