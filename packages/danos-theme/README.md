# Temas do Plasma do DanOS

`danos-glass-dark`, `danos-glass-light` (vidro) e `danos-solid-dark`, `danos-solid-light` (opaco) são **gerados** por `tools/gen-plasma-theme.py` a partir de `design/tokens.json`. Não edite os arquivos à mão.

Há um tema por modo porque o Plasma não muda a opacidade nem a cor da borda de um SVG conforme o esquema de cores, e os tokens definem valores diferentes no escuro e no claro (`surface-glass` 70% e 65%; `border-subtle` branco e preto a 10%). O `danos-appearance` escolhe o tema do modo atual.

```bash
tools/gen-plasma-theme.py            # regenera
tools/gen-plasma-theme.py --check    # o CI falha se algo estiver desatualizado
```

A ISO instala as pastas em `/usr/share/plasma/desktoptheme/`. Capturas reais: `docs/testes/capturas-tema.md`.
