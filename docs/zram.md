# zram e ajustes de memória (#27, RNF01)

O DanOS usa swap comprimido em RAM (zram) como único swap padrão. Ajuda máquinas com 2 a 4 GiB a não travar quando a memória acaba. Não há swap em disco por padrão.

## O que a ISO leva

| Item | Onde | Valor |
|---|---|---|
| Pacote `systemd-zram-generator` | `iso/config/package-lists/desktop.list.chroot` | gerador do systemd (sem daemon, sem porta de rede) |
| `/etc/systemd/zram-generator.conf` | `iso/config/includes.chroot/etc/systemd/` | `zram0`, `zram-size = min(ram / 2, 4096)`, `compression-algorithm = zstd`, `swap-priority = 100` |
| `/etc/sysctl.d/99-danos-memoria.conf` | `iso/config/includes.chroot/etc/sysctl.d/` | `vm.swappiness = 100`, `vm.page-cluster = 0` |
| Hook `0161-zram` | `iso/config/hooks/normal/` | confere os três itens acima, que nenhum outro sysctl ou drop-in os sobrepõe e que o `fstab` não tem swap em disco |

O tamanho `min(ram / 2, 4096)` MiB dá 1 GiB com 2 GiB de RAM, 2 GiB com 4 GiB e 4 GiB de 8 GiB em diante. O zram só ocupa RAM conforme recebe páginas; com `zstd` costuma comprimir cerca de 2 a 3 vezes.

## Valores PROVISÓRIOS

Tamanho, `vm.swappiness` e `vm.page-cluster` são escolhas iniciais, a confirmar por medição (a spec da #27 manda medir). Escolha do dono em 2026-12-20, via coordenação: tamanho `min(ram / 2, 4096)`, `swappiness` 100, `page-cluster` 0. Ficam de fora, por ora, `vm.vfs_cache_pressure` e `vm.watermark_boost_factor`.

- `vm.swappiness = 100`: com swap em RAM comprimida, trocar uma página fria custa menos que descartar cache de arquivo e relê-lo do disco. O padrão do kernel (60) favorece o cache de arquivo.
- `vm.page-cluster = 0`: o zram não tem custo de busca; ler só a página pedida evita descomprimir vizinhas sem uso. O padrão (3) lê 8 páginas.

## Por que `systemd-zram-generator`

Existe na base (1.2.1 no 26.04), é configurado por um arquivo e integrado ao `systemd` (decisão da spec). O `zram-tools` serve ao mesmo fim, mas com serviço e script próprios.

## Pacote na ISO: tamanho e rede (RNF02, RF34)

O `systemd-zram-generator` é um binário em `/usr/lib/systemd/system-generators/`, executado pelo `systemd` no boot, e uns arquivos de unidade e documentação (pacote `.deb` de 376 kB no `resolute`, versão 1.2.1-2, universe). Não abre porta de rede nem deixa processo residente (o dispositivo é configurado por `systemd-zram-setup@zram0.service`, `Type=oneshot`). **Medido** na build do PR (run 50602245125): `Tamanho da ISO` 3,38 GiB (limite 3,5 GiB, folga de cerca de 0,12 GiB), igual ao da `main` (cerca de 3,38 GiB); o `systemd-zram-generator` entra como pacote novo (o `apt` baixou 376 kB). O hook `0161-zram` rodou no chroot e passou.

## Instalador

O ambiente live (casper) e o sistema instalado recebem o zram: o `zram-generator.conf` e o sysctl vão no rootfs da ISO (`includes.chroot`), o live roda esse rootfs e o Calamares o copia (`unpackfs`) para o disco. O hook também recusa outro arquivo de sysctl ou drop-in `zram-generator.conf.d` que redefina os valores (o `systemd-sysctl` aplica por ordem alfabética do nome, e `99-danos-memoria.conf` só vence arquivos anteriores a ele). O instalador não deve criar swap em disco por padrão (a configuração do Calamares é a da base; a conferência de `partition.conf` fica com a #45/#46 e a VM); hibernação só com swap em partição escolhida pelo usuário (`docs/06-instalador.md`). Quem escolher swap em arquivo ou partição ficará com os dois; o zram tem prioridade 100 e é usado primeiro.

## Teste automatizado

- `tests/iso/zram.bats` (job `tests`): roda o hook sobre um rootfs de mentira e confere que algoritmo, tamanho, `swappiness`, `page-cluster`, o gerador e a ausência de swap em disco reprovam quando mudam, e que o pacote e o hook estão na ISO.
- Na build da ISO (`build-iso`), o hook `0161-zram` roda no chroot e derruba a build se o pacote, o `zram-generator.conf` ou o sysctl não estiverem na ISO.

O `boot-test` (QEMU, 4 GiB) ainda não confere que `/dev/zram0` existe depois do boot: a spec pede só essa verificação simples no CI, e ela exigiria uma sonda nova no `danos-boot-session-probe` e no `scripts/boot-test.sh`, que outros PRs desta rodada também tocam. Fica como passo seguinte; até lá a conferência é a do Roteiro (`swapon --show`).

## Roteiro de medição em VM de 2 GiB (a rodar após o merge)

Pendente: confirmar ou ajustar os valores provisórios. Cada cenário com 3 repetições, mediana.

1. VM com a ISO, UEFI, 2 vCPU, **2 GiB de RAM**, Plasma Wayland, sem swap em disco.
2. Depois do login, em terminal: `swapon --show` (deve listar `/dev/zram0`, tamanho 1 GiB, prioridade 100), `zramctl` (algoritmo `zstd`), `sysctl vm.swappiness vm.page-cluster` (100 e 0).
3. Carga: `stress-ng --vm 2 --vm-bytes 1500M --vm-keep --timeout 120s` (ou o Firefox com 10 abas pesadas) até passar de 2 GiB no total. Registrar: terminou sem travar? tempo de resposta (`time ls`) durante a carga; `zramctl` (DATA, COMPR) ao fim; `vmstat 1` (si/so).
4. Comparar os cenários: (a) sem zram (`systemctl mask systemd-zram-setup@zram0.service`, reiniciar); (b) padrão acima; (c) `swappiness` 60 e 180; (d) tamanho `ram` e `ram / 4`; (e) `page-cluster` 0 e 3.
5. RAM em repouso (RNF01, `docs/07-testes.md`): `free -m` coluna `used` com zram, mediana de 3, menor que 700 MiB.
6. Registrar os números aqui e na #27, e então fechar a issue com os valores justificados.
