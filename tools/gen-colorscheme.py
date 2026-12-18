#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Gera os esquemas de cores DanOSDark e DanOSLight a partir de design/tokens.json.

Uso:
    tools/gen-colorscheme.py              escreve os dois .colors no destino padrao
    tools/gen-colorscheme.py --check      falha se os arquivos no destino divergem
    tools/gen-colorscheme.py --out DIR    escolhe outro destino

Sem dependencias externas. A saida e deterministica: mesmos tokens, mesmos bytes.
Os papeis e as chaves seguem o BreezeDark/BreezeLight.colors do Plasma 6.
"""

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_TOKENS = ROOT / "design" / "tokens.json"
DEFAULT_OUT = ROOT / "iso" / "config" / "includes.chroot" / "usr" / "share" / "color-schemes"

MODES = ("dark", "light")
SCHEMES = {"dark": "DanOSDark", "light": "DanOSLight"}
SCHEME_TITLES_PT_BR = {"dark": "DanOS Escuro", "light": "DanOS Claro"}

REQUIRED_TOKENS = (
    "surface-base",
    "surface-raised",
    "text-primary",
    "text-secondary",
    "accent",
    "on-accent",
    "success",
    "warning",
    "danger",
    "link",
    "link-visited",
)

HEX_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")

# Efeitos de estado desabilitado e inativo: iguais nos dois esquemas do Breeze.
COLOR_EFFECTS = {
    "ColorEffects:Disabled": {
        "Color": "56,56,56",
        "ColorAmount": "0",
        "ColorEffect": "0",
        "ContrastAmount": "0.65",
        "ContrastEffect": "1",
        "IntensityAmount": "0.1",
        "IntensityEffect": "2",
    },
    "ColorEffects:Inactive": {
        "ChangeSelectionColor": "true",
        "Color": "112,111,110",
        "ColorAmount": "0.025",
        "ColorEffect": "2",
        "ContrastAmount": "0.1",
        "ContrastEffect": "2",
        "Enable": "false",
        "IntensityAmount": "0",
        "IntensityEffect": "0",
    },
}

# Secao -> (token do fundo normal, token do fundo alternativo).
# "complementary" usa os tokens do modo oposto, como no Breeze (sempre escuro).
SECTIONS = (
    ("Colors:Button", "surface-raised", "surface-base", False),
    ("Colors:Complementary", "surface-base", "surface-raised", True),
    ("Colors:Header", "surface-raised", "surface-base", False),
    ("Colors:Header][Inactive", "surface-base", "surface-raised", False),
    ("Colors:Selection", "accent", "accent", False),
    ("Colors:Tooltip", "surface-raised", "surface-base", False),
    ("Colors:View", "surface-base", "surface-raised", False),
    ("Colors:Window", "surface-base", "surface-raised", False),
)


class TokenError(ValueError):
    """Erro de validacao em design/tokens.json."""


def load_tokens(path):
    try:
        with open(path, encoding="utf-8") as fh:
            tokens = json.load(fh)
    except OSError as exc:
        raise TokenError(f"nao foi possivel ler {path}: {exc}") from exc
    except json.JSONDecodeError as exc:
        raise TokenError(f"JSON invalido em {path}: {exc}") from exc
    validate(tokens)
    return tokens


def _check_value(label, value):
    hex_value = value.get("hex") if isinstance(value, dict) else None
    if not isinstance(hex_value, str) or not HEX_RE.match(hex_value):
        raise TokenError(f"{label}: 'hex' deve ser #RRGGBB, recebido {hex_value!r}")
    opacity = value.get("opacity", 1)
    if isinstance(opacity, bool) or not isinstance(opacity, (int, float)) or not 0 <= opacity <= 1:
        raise TokenError(f"{label}: 'opacity' deve estar entre 0 e 1, recebido {opacity!r}")


def validate(tokens):
    if not isinstance(tokens, dict) or not isinstance(tokens.get("color"), dict):
        raise TokenError("tokens.json precisa de um objeto 'color'")
    for name in REQUIRED_TOKENS:
        if name not in tokens["color"]:
            raise TokenError(f"token obrigatorio ausente: {name}")
    groups = [("color", tokens["color"]), ("accent-variants", tokens.get("accent-variants", {}))]
    for group, entries in groups:
        for name, modes in entries.items():
            if not isinstance(modes, dict):
                raise TokenError(f"{group}.{name}: esperado objeto com os modos {', '.join(MODES)}")
            for mode in MODES:
                if mode not in modes:
                    raise TokenError(f"{group}.{name}: falta o modo '{mode}'")
                _check_value(f"{group}.{name}.{mode}", modes[mode])


def rgb(hex_value):
    h = hex_value.lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def triplet(tokens, mode, name):
    r, g, b = rgb(tokens["color"][name][mode]["hex"])
    return f"{r},{g},{b}"


def luminance(hex_value):
    def channel(c):
        c = c / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(c) for c in rgb(hex_value))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast_ratio(hex_a, hex_b):
    la, lb = luminance(hex_a), luminance(hex_b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def _section(tokens, mode, name, bg_normal, bg_alt, complementary):
    tone = "dark" if complementary else mode
    on_selection = name == "Colors:Selection"

    def fg(token):
        # Sobre o destaque, todo texto usa on-accent para manter o contraste.
        return triplet(tokens, tone, "on-accent" if on_selection else token)

    accent = triplet(tokens, tone, "accent")
    return {
        "BackgroundAlternate": triplet(tokens, tone, bg_alt),
        "BackgroundNormal": triplet(tokens, tone, bg_normal),
        "DecorationFocus": accent,
        "DecorationHover": accent,
        "ForegroundActive": fg("accent"),
        "ForegroundInactive": fg("text-secondary"),
        "ForegroundLink": fg("link"),
        "ForegroundNegative": fg("danger"),
        "ForegroundNeutral": fg("warning"),
        "ForegroundNormal": fg("text-primary"),
        "ForegroundPositive": fg("success"),
        "ForegroundVisited": fg("link-visited"),
    }


def build_scheme(tokens, mode):
    """Devolve a lista ordenada de (secao, {chave: valor}) do esquema do modo."""
    sections = [(name, dict(keys)) for name, keys in COLOR_EFFECTS.items()]
    for name, bg_normal, bg_alt, complementary in SECTIONS:
        sections.append((name, _section(tokens, mode, name, bg_normal, bg_alt, complementary)))
    sections.append(
        (
            "General",
            {
                "ColorScheme": SCHEMES[mode],
                "Name": SCHEMES[mode],
                "Name[pt_BR]": SCHEME_TITLES_PT_BR[mode],
                "shadeSortColumn": "true",
            },
        )
    )
    sections.append(("KDE", {"contrast": "4"}))
    sections.append(
        (
            "WM",
            {
                "activeBackground": triplet(tokens, mode, "surface-raised"),
                "activeBlend": triplet(tokens, mode, "text-primary"),
                "activeForeground": triplet(tokens, mode, "text-primary"),
                "inactiveBackground": triplet(tokens, mode, "surface-base"),
                "inactiveBlend": triplet(tokens, mode, "text-secondary"),
                "inactiveForeground": triplet(tokens, mode, "text-secondary"),
            },
        )
    )
    return sections


def render(tokens, mode):
    lines = [
        # REUSE-IgnoreStart
        "# SPDX-FileCopyrightText: 2026 DanOS contributors",
        "# SPDX-License-Identifier: MIT",
        # REUSE-IgnoreEnd
        "# Gerado por tools/gen-colorscheme.py a partir de design/tokens.json.",
        "# Nao edite a mao: altere os tokens e gere de novo.",
        "",
    ]
    for name, keys in build_scheme(tokens, mode):
        lines.append(f"[{name}]")
        lines.extend(f"{key}={value}" for key, value in sorted(keys.items()))
        lines.append("")
    return "\n".join(lines)


def generate(tokens):
    """Mapa nome-do-arquivo -> conteudo, para os dois esquemas."""
    return {f"{SCHEMES[mode]}.colors": render(tokens, mode) for mode in MODES}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--tokens", type=Path, default=DEFAULT_TOKENS, help="arquivo de tokens")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="pasta de destino")
    parser.add_argument("--check", action="store_true", help="apenas confere se o destino esta em dia")
    args = parser.parse_args(argv)

    try:
        files = generate(load_tokens(args.tokens))
    except TokenError as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 2

    if args.check:
        stale = []
        for filename, content in files.items():
            target = args.out / filename
            try:
                current = target.read_bytes()
            except OSError:
                current = None
            if current != content.encode("utf-8"):
                stale.append(filename)
        if stale:
            print(
                f"erro: desatualizado: {', '.join(stale)}. Rode tools/gen-colorscheme.py.",
                file=sys.stderr,
            )
            return 1
        print("esquemas de cores em dia")
        return 0

    args.out.mkdir(parents=True, exist_ok=True)
    for filename, content in files.items():
        # newline="\n" garante a mesma saida em qualquer sistema.
        with open(args.out / filename, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(content)
        print(f"gerado {args.out / filename}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
