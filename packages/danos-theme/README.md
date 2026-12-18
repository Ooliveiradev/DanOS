# Temas do Plasma do DanOS

`danos-glass` (vidro) e `danos-solid` (opaco) são **gerados** por `tools/gen-plasma-theme.py` a partir de `design/tokens.json`. Não edite os arquivos a mão.

```bash
tools/gen-plasma-theme.py            # regenera
tools/gen-plasma-theme.py --check    # o CI falha se algo estiver desatualizado
```

O ISO instala as duas pastas em `/usr/share/plasma/desktoptheme/`. Capturas reais: `docs/testes/capturas-tema.md`.
