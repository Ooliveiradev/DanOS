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
| `baseline` | ISO oficial com só o `grub.cfg` de teste, iniciada em BIOS, UEFI e UEFI com Secure Boot |
| `remaster` | O3 completa: remove e instala pacotes no `chroot`, recomprime, monta a ISO e inicia nos 3 modos com marcador |
| `o2-build` | O2: `live-build` do Debian em contêiner `debian:trixie`, gerando Ubuntu 26.04, e os 3 boots |

Parâmetro `method` (O3): `mkisofs` (recria a ISO com as opções de boot da original, **o que funciona**) ou `keep` (modifica a original; falha com `SORRY` 32, mantido só como registro).

## Resultado
Comparação, números e recomendação em [`docs/decisoes/0002-ferramenta-de-build-da-iso.md`](../../docs/decisoes/0002-ferramenta-de-build-da-iso.md).
