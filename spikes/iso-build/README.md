# Spike: ferramenta de geração da ISO

Experimentos da issue de decisão da ferramenta de build (`docs/issues/infra/01-a11-ferramenta-build.md`). **Código descartável**: serve para decidir, não para o produto. O resultado vai para `docs/decisoes/0002-ferramenta-de-build-da-iso.md`.

## Como rodar
Os experimentos rodam no CI do GitHub (esta máquina de desenvolvimento não tem Docker nem QEMU):
```sh
gh workflow run spike-iso.yml -f stage=inspect
gh run list --workflow spike-iso.yml --limit 1
gh run view <id> --log
```

## Opções avaliadas
| ID | Alternativa | Script |
|---|---|---|
| O1 | `live-build` 3.x do Ubuntu com `livecd-rootfs` | análise por leitura, sem protótipo |
| O2 | `live-build` moderno (Debian) em contêiner | `o2-*.sh` |
| O3 | Remasterizar a ISO oficial do Kubuntu | `o3-kubuntu-remaster.sh` |
| O4 | `mmdebstrap` + `casper` e GRUB à mão | análise por leitura |

## Estágios
| Estágio | O que faz |
|---|---|
| `inspect` | Baixa a ISO base, confere o SHA-256 e imprime layout de boot, `grub.cfg`, compressão do `squashfs` e os maiores pacotes |
