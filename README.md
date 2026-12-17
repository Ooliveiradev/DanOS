# DanOS
Distribuição Linux de desktop baseada em Ubuntu LTS, com KDE Plasma, visual de vidro fosco (claro, escuro ou sem efeito) e foco em quem desenvolve.

**Status:** especificação e esqueleto da ISO. Ainda não foi compilada.

## Gerar a ISO
Requer Linux com Docker ou Podman, ou use o workflow `build-iso` no GitHub Actions.

```sh
./scripts/build-iso.sh   # saída em .build/*.iso
```

## Aparência
```sh
danos-appearance dark | light
danos-appearance blur on | off
```

## Documentação
Índice completo em [docs/README.md](docs/README.md). Para contribuir, veja [CONTRIBUTING.md](CONTRIBUTING.md).

## Licença
Código sob MIT (`LICENSE`). Arte sob CC BY-SA 4.0 (`artwork/`). Pacotes de terceiros mantêm suas licenças (`THIRD-PARTY.md`). Marcas em `TRADEMARKS.md`.
