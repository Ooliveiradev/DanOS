# Roteiro: Plasma leve em máquina real (#23, RNF01)

O CI prova os padrões na imagem (hook `0180-plasma-leve`, `tests/iso/plasma-leve.bats`). Falta o que só um Plasma real mostra. Máquina de referência e método de RAM: #75.

## O que o CI prova

| Prova | Onde |
|---|---|
| `baloofilerc` com `Indexing-Enabled=false` no padrão do sistema e no skel | hook `0180-plasma-leve` no chroot e no rootfs final (`scripts/build-iso.sh`) |
| Sem `kdeconnect`, `akonadi*`, `kmail`, `korganizer`, `kaddressbook`, `kontact` | o mesmo hook |
| Sem lançador do `kdeconnectd` nem serviço D-Bus do KDE Connect/Akonadi | o mesmo hook |
| Os 40 maiores pacotes e o que sobe no login | artefato `inventario-pacotes.md` da ISO |
| ISO abaixo de 3,5 GiB | `scripts/build-iso.sh`; tamanho em `build-report.md` |

## Roteiro (dono, VM com 3D ou máquina real)

1. Iniciar a ISO e entrar na sessão Plasma. Esperar 2 minutos sem abrir nada.
2. `scripts/inventory.sh sessao`: deve terminar com "aprovado" (nenhum `baloo_file`, `akonadi*`, `kdeconnectd`).
3. `balooctl6 status`: deve dizer que a indexação está desligada. Se o comando ainda subir o indexador, anotar a saída na #23 (a chave pode ter outro nome nesta versão).
4. `cat ~/.config/baloofilerc` (conta criada pela ISO) e `ls /etc/xdg/baloofilerc`.
5. Reativar: Configurações > Pesquisa > Pesquisa de arquivos, ligar. `balooctl6 status` mostra o indexador. Desligar de novo e conferir.
6. Abrir o Discover e procurar "KDE Connect": deve estar disponível para instalar.
7. RAM: `free -m` (coluna `used`) e `smem -t -k`, três vezes, mediana (método do #75). Comparar com uma ISO da `main` anterior a este PR. Registrar na #23.