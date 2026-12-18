#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Gera os temas do Plasma danos-glass e danos-solid a partir de design/tokens.json.

Uso:
    tools/gen-plasma-theme.py                  escreve os dois temas em packages/danos-theme/
    tools/gen-plasma-theme.py --check          falha se os arquivos no destino divergem
    tools/gen-plasma-theme.py --out DIR        escolhe outro destino
    tools/gen-plasma-theme.py --preview DIR    escreve PREVIAS ESTATICAS (SVG) dos paineis e menus

Sem dependencias externas. A saida e deterministica: mesmos tokens, mesmos bytes.
Os ids dos elementos (topleft, hint-top-margin, shadow-*, mask-*) seguem o vocabulario
do Plasma Style do Breeze (KDE libplasma, src/desktoptheme/breeze). Nenhum byte do Breeze
e copiado; o registro de licenca esta em THIRD-PARTY.md e REUSE.toml.

Cores: os SVG usam as classes ColorScheme-* que o Plasma substitui pelas cores do esquema
ativo (DanOSDark/DanOSLight, gerados dos mesmos tokens). ColorScheme-Background e o
surface-base, ColorScheme-ButtonBackground e o surface-raised, ColorScheme-Text e o
text-primary. Por isso nenhum hex entra nos desenhos, so no bloco de cores padrao.
"""

import argparse
import importlib.util
import json
import math
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_TOKENS = ROOT / "design" / "tokens.json"
DEFAULT_OUT = ROOT / "packages" / "danos-theme"

_spec = importlib.util.spec_from_file_location("gen_colorscheme", Path(__file__).with_name("gen-colorscheme.py"))
_cs = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_cs)
TokenError = _cs.TokenError

THEMES = ("danos-glass", "danos-solid")
MODES = ("dark", "light")
SIDES = ("top", "bottom", "left", "right")
CORNERS = ("topleft", "topright", "bottomleft", "bottomright")
SHEET_GAP = 2

# Arquivo do tema -> (token da margem interna, descricao). Margens internas sao PROVISORIAS:
# o design define o raio e o espacamento, nao a margem de cada elemento (pendencia no PR).
ELEMENTS = {
    "dialogs/background": "dialogos",
    "widgets/background": "popups e menus",
    "widgets/panel-background": "painel",
    "widgets/tooltip": "dicas",
}


def load_theme_tokens(path):
    tokens = _cs.load_tokens(path)
    try:
        window_radius = tokens["radius"]["window"]
        shadow = tokens["shadow"]
        scale = tokens["spacing"]["scale"]
        margin = tokens["panel"]["margin"]
        for key in ("x", "y", "blur", "opacity", "color"):
            shadow[key]
        for mode in MODES:
            tokens["color"]["surface-glass"][mode]["opacity"]
            tokens["color"]["border-subtle"][mode]["opacity"]
        tokens["glass"]["blur-strength"]
    except (KeyError, TypeError) as exc:
        raise TokenError(f"token de tema ausente em {path}: {exc}") from exc
    if not isinstance(window_radius, (int, float)) or window_radius < 2:
        raise TokenError("radius.window deve ser um numero maior ou igual a 2")
    if not isinstance(scale, list) or len(scale) < 3 or not isinstance(margin, (int, float)):
        raise TokenError("spacing.scale (3 valores ou mais) e panel.margin sao obrigatorios")
    return tokens


def num(value):
    text = f"{round(float(value), 3):g}"
    return text


def margins(tokens):
    """Margem interna (px) de cada arquivo. Provisoria, derivada da escala de espacamento."""
    scale = tokens["spacing"]["scale"]
    return {
        "dialogs/background": scale[2],
        "widgets/background": scale[2],
        "widgets/panel-background": tokens["panel"]["margin"],
        "widgets/tooltip": scale[1],
    }


class Piece:
    """Um elemento com id: largura, altura e o desenho (um trecho de SVG, sem translate)."""

    def __init__(self, name, width, height, body, transform=""):
        self.name, self.width, self.height = name, width, height
        self.body, self.transform = body, transform

    def inner(self):
        if self.transform:
            return f'<g transform="{self.transform}">{self.body}</g>'
        return self.body


def _frame_shapes(radius, fill, border):
    """Desenho dos nove pedacos do quadro com cantos arredondados, borda de 1 px por dentro."""
    r = num(radius)
    inner = num(radius - 1)
    edge = 8  # largura dos pedacos esticaveis; o Plasma estica
    fcls = f'class="{fill["cls"]}" fill="currentColor"' + (
        f' opacity="{num(fill["opacity"])}"' if fill.get("opacity", 1) < 1 else ""
    )
    bcls = f'class="ColorScheme-Text" fill="currentColor" opacity="{num(border)}"'
    disc = f"M0,{r}A{r},{r} 0 0 1 {r},0L{r},{r}Z"
    ring = f"M0,{r}A{r},{r} 0 0 1 {r},0V1A{inner},{inner} 0 0 0 1,{r}Z"
    corner = f'<path {fcls} d="{disc}"/><path {bcls} d="{ring}"/>'
    flips = {
        "topleft": "",
        "topright": f"translate({r},0) scale(-1,1)",
        "bottomleft": f"translate(0,{r}) scale(1,-1)",
        "bottomright": f"translate({r},{r}) scale(-1,-1)",
    }
    pieces = [Piece(c, radius, radius, corner, flips[c]) for c in CORNERS]
    e = num(edge)
    pieces += [
        Piece("top", edge, radius, f'<rect {fcls} width="{e}" height="{r}"/><rect {bcls} width="{e}" height="1"/>'),
        Piece("bottom", edge, radius,
              f'<rect {fcls} width="{e}" height="{r}"/><rect {bcls} y="{inner}" width="{e}" height="1"/>'),
        Piece("left", radius, edge, f'<rect {fcls} width="{r}" height="{e}"/><rect {bcls} width="1" height="{e}"/>'),
        Piece("right", radius, edge,
              f'<rect {fcls} width="{r}" height="{e}"/><rect {bcls} x="{inner}" width="1" height="{e}"/>'),
        Piece("center", edge, edge, f'<rect {fcls} width="{e}" height="{e}"/>'),
    ]
    return pieces


def _mask_shapes(radius):
    """Mesmo contorno do quadro, sem borda: o Plasma usa mask-* como regiao do blur."""
    r = num(radius)
    edge = 8
    e = num(edge)
    corner = f'<path d="M0,{r}A{r},{r} 0 0 1 {r},0L{r},{r}Z"/>'
    flips = {
        "topleft": "",
        "topright": f"translate({r},0) scale(-1,1)",
        "bottomleft": f"translate(0,{r}) scale(1,-1)",
        "bottomright": f"translate({r},{r}) scale(-1,-1)",
    }
    pieces = [Piece(f"mask-{c}", radius, radius, corner, flips[c]) for c in CORNERS]
    for side, (w, h) in {"top": (edge, radius), "bottom": (edge, radius),
                         "left": (radius, edge), "right": (radius, edge)}.items():
        pieces.append(Piece(f"mask-{side}", w, h, f'<rect width="{num(w)}" height="{num(h)}"/>'))
    pieces.append(Piece("mask-center", edge, edge, f'<rect width="{e}" height="{e}"/>'))
    return pieces


def _shadow_alpha(distance, opacity, blur):
    """Opacidade da sombra a `distance` px fora da borda da forma (perfil gaussiano, sigma = blur/2)."""
    sigma = blur / 2
    return opacity * 0.5 * math.erfc(distance / (sigma * math.sqrt(2)))


def _stops(extent, shift, shadow, radial=False):
    """Paradas do degrade da sombra, da borda externa (opacidade ~0) a interna (do quadro)."""
    steps = 6
    out = []
    for i in range(steps + 1):
        t = i / steps
        # Linear: offset 0 e a borda externa. Radial: offset 0 e o centro (borda interna).
        distance = extent * (t if radial else 1 - t) + shift
        alpha = 0.0 if (t == 1 if radial else i == 0) else _shadow_alpha(distance, shadow["opacity"], shadow["blur"])
        out.append(f'<stop offset="{num(t)}" stop-color="{shadow["color"]}" stop-opacity="{alpha:.3f}"/>')
    return "".join(out)


def _shadow_pieces(shadow):
    """Sombra 0 8 24 a 25% preto: margens esq/dir = 24, topo = 24 - 8, base = 24 + 8."""
    blur, dx, dy = shadow["blur"], shadow["x"], shadow["y"]
    ext = {"left": blur + dx, "right": blur - dx, "top": blur - dy, "bottom": blur + dy}
    side_w, side_h = 8, 8
    pieces, gradients = [], []

    def grad_linear(gid, x2, y2, extent, shift, reverse):
        stops = _stops(extent, shift, shadow)
        # Outer edge is offset 0. Para top/left o eixo cresce para dentro; para bottom/right, inverte.
        x1, y1 = (x2, y2) if reverse else (0, 0)
        x_end, y_end = (0, 0) if reverse else (x2, y2)
        gradients.append(
            f'<linearGradient id="{gid}" gradientUnits="objectBoundingBox" x1="{x1}" y1="{y1}" '
            f'x2="{x_end}" y2="{y_end}">{stops}</linearGradient>')

    grad_linear("shadow-g-top", 0, 1, ext["top"], dy, False)
    grad_linear("shadow-g-bottom", 0, 1, ext["bottom"], -dy, True)
    grad_linear("shadow-g-left", 1, 0, ext["left"], 0, False)
    grad_linear("shadow-g-right", 1, 0, ext["right"], 0, True)
    sizes = {"top": (side_w, ext["top"]), "bottom": (side_w, ext["bottom"]),
             "left": (ext["left"], side_h), "right": (ext["right"], side_h)}
    for side in SIDES:
        w, h = sizes[side]
        pieces.append(Piece(f"shadow-{side}", w, h,
                            f'<rect width="{num(w)}" height="{num(h)}" fill="url(#shadow-g-{side})"/>'))
    # Cantos: degrade radial centrado no canto interno do pedaco, raio = blur.
    corner_defs = {
        "topleft": (ext["left"], ext["top"], "left", "top"),
        "topright": (ext["right"], ext["top"], "right", "top"),
        "bottomleft": (ext["left"], ext["bottom"], "left", "bottom"),
        "bottomright": (ext["right"], ext["bottom"], "right", "bottom"),
    }
    for name, (w, h, hx, vy) in corner_defs.items():
        cx = w if hx == "left" else 0
        cy = h if vy == "top" else 0
        gradients.append(
            f'<radialGradient id="shadow-g-{name}" gradientUnits="userSpaceOnUse" cx="{num(cx)}" cy="{num(cy)}" '
            f'r="{num(blur)}">{_stops(blur, 0, shadow, True)}</radialGradient>')
        pieces.append(Piece(f"shadow-{name}", w, h,
                            f'<rect width="{num(w)}" height="{num(h)}" fill="url(#shadow-g-{name})"/>'))
    pieces.append(Piece("shadow-center", side_w, side_h,
                        f'<rect width="{num(side_w)}" height="{num(side_h)}" fill="none"/>'))
    return pieces, gradients, ext


def _build(tokens, kind, margin, radius, fill_token="base"):
    glass = kind == "glass"
    border = tokens["color"]["border-subtle"]["dark"]["opacity"]
    if glass:
        # Um unico SVG serve aos dois modos: usa a maior opacidade definida (65%, claro),
        # o pior caso de leitura e o mais opaco. Ver pendencias no PR.
        alpha = max(tokens["color"]["surface-glass"][m]["opacity"] for m in MODES)
        fill = {"cls": "ColorScheme-Background", "opacity": alpha}
    elif fill_token == "base":
        fill = {"cls": "ColorScheme-Background"}
    else:
        fill = {"cls": "ColorScheme-ButtonBackground"}
    pieces = _frame_shapes(radius, fill, border)
    gradients, extents = [], None
    if glass:
        shadow_pieces, gradients, extents = _shadow_pieces(tokens["shadow"])
        pieces += shadow_pieces + _mask_shapes(radius)
    hints = [f"hint-{s}-margin" for s in SIDES]
    if glass:
        hints += [f"shadow-hint-{s}-margin" for s in SIDES]
    hint_values = {f"hint-{s}-margin": margin for s in SIDES}
    if glass:
        for s in SIDES:
            hint_values[f"shadow-hint-{s}-margin"] = extents[s]
    return pieces, gradients, [(h, hint_values[h]) for h in hints]


def _color_style(tokens, mode):
    c = tokens["color"]
    def hx(name):
        return c[name][mode]["hex"]
    return (
        '<style type="text/css" id="current-color-scheme">'
        f'.ColorScheme-Text{{color:{hx("text-primary")};}}'
        f'.ColorScheme-Background{{color:{hx("surface-base")};}}'
        f'.ColorScheme-ButtonBackground{{color:{hx("surface-raised")};}}'
        f'.ColorScheme-Highlight{{color:{hx("accent")};}}'
        "</style>"
    )


def _layout(pieces, hints):
    """Posicao de cada elemento na folha: grade 3x3 do quadro, depois sombra, mascara e dicas."""
    pos, y = {}, 0
    groups = [
        ([p for p in pieces if p.name in CORNERS + SIDES + ("center",)], ""),
        ([p for p in pieces if p.name.startswith("shadow-")], "shadow-"),
        ([p for p in pieces if p.name.startswith("mask-")], "mask-"),
    ]
    width = 0
    for group, prefix in groups:
        if not group:
            continue
        by = {p.name[len(prefix):]: p for p in group}
        col_w = [by["topleft"].width, by["top"].width, by["topright"].width]
        row_h = [by["topleft"].height, by["left"].height, by["bottomleft"].height]
        xs = [0, col_w[0] + SHEET_GAP, col_w[0] + col_w[1] + 2 * SHEET_GAP]
        ys = [y, y + row_h[0] + SHEET_GAP, y + row_h[0] + row_h[1] + 2 * SHEET_GAP]
        grid = {"topleft": (0, 0), "top": (1, 0), "topright": (2, 0), "left": (0, 1), "center": (1, 1),
                "right": (2, 1), "bottomleft": (0, 2), "bottom": (1, 2), "bottomright": (2, 2)}
        for name, (cx, cy) in grid.items():
            pos[prefix + name] = (xs[cx], ys[cy])
        width = max(width, xs[2] + col_w[2])
        y = ys[2] + row_h[2] + SHEET_GAP * 2
    hint_pos = {}
    x = 0
    for name, value in hints:
        hint_pos[name] = (x, y)
        x += value + SHEET_GAP
    height = y + (max((v for _, v in hints), default=0))
    return pos, hint_pos, max(width, x), height


def surface_for(theme, rel):
    """Cor de fundo opaca de cada elemento: o painel e surface-base, o resto (flutuante) e surface-raised."""
    return "base" if rel == "widgets/panel-background" else "raised"


def theme_files(tokens):
    """Mapa caminho-relativo -> conteudo de todos os arquivos dos dois temas."""
    files = {}
    marg = margins(tokens)
    for theme in THEMES:
        svgs = {}
        for rel in ELEMENTS:
            if theme == "danos-glass":
                svgs[f"translucent/{rel}.svg"] = render_sheet(tokens, "glass", marg[rel], "base")
            # Imagens base: opacas nas duas variantes (sem blur o Plasma cai nelas).
            opaque = render_sheet(tokens, "opaque", marg[rel], surface_for(theme, rel))
            svgs[f"{rel}.svg"] = opaque
            if theme == "danos-solid":
                # O solid tambem leva translucent/ opaco: sem ele o Plasma usaria o Breeze
                # translucido quando o blur do KWin estiver disponivel.
                svgs[f"translucent/{rel}.svg"] = opaque
        for path, content in svgs.items():
            files[f"{theme}/{path}"] = content
        files[f"{theme}/plasmarc"] = render_plasmarc(theme)
        files[f"{theme}/metadata.json"] = render_metadata(theme, svgs)
    return files


def render_sheet(tokens, kind, margin, surface):
    pieces, gradients, hints = _build(tokens, kind, margin, tokens["radius"]["window"], surface)
    return _emit(tokens, pieces, gradients, hints)


def _emit(tokens, pieces, gradients, hints):
    pos, hint_pos, width, height = _layout(pieces, hints)
    lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!-- Gerado por tools/gen-plasma-theme.py a partir de design/tokens.json. Nao edite a mao. -->",
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{num(width)}" height="{num(height)}" '
        f'viewBox="0 0 {num(width)} {num(height)}">',
        f"<defs>{_color_style(tokens, 'dark')}",
    ]
    lines.extend(gradients)
    lines.append("</defs>")
    for piece in pieces:
        x, y = pos[piece.name]
        lines.append(f'<g id="{piece.name}" transform="translate({num(x)},{num(y)})">{piece.inner()}</g>')
    for name, value in hints:
        x, y = hint_pos[name]
        lines.append(f'<rect id="{name}" x="{num(x)}" y="{num(y)}" width="{num(value)}" '
                     f'height="{num(value)}" fill="none"/>')
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def render_plasmarc(theme):
    blur = "true" if theme == "danos-glass" else "false"
    return (
        "# Gerado por tools/gen-plasma-theme.py. Nao edite a mao.\n"
        "# A intensidade do blur e do KWin (kwinrc, Effect-blur), nao deste arquivo.\n"
        "[BlurBehindEffect]\n"
        f"enabled={blur}\n"
    )


NAMES = {"danos-glass": "DanOS Glass", "danos-solid": "DanOS Solid"}
DESCRIPTIONS = {
    "danos-glass": "Plasma Style translucido (vidro fosco), com imagens base opacas de reserva.",
    "danos-solid": "Plasma Style opaco, sem translucidez.",
}


def content_version(svgs):
    """Versao do tema: muda sempre que um SVG muda, para invalidar o cache do Plasma."""
    crc = 0
    for path in sorted(svgs):
        crc = zlib.crc32(svgs[path].encode("utf-8"), crc)
    return f"0.1.{crc % 100000}"


def render_metadata(theme, svgs):
    data = {
        "KPlugin": {
            "Authors": [{"Name": "DanOS contributors"}],
            "Description": DESCRIPTIONS[theme],
            "Id": theme,
            "License": "LGPL-2.0-or-later",
            "Name": NAMES[theme],
            "Version": content_version(svgs),
        },
        "X-Plasma-API": "5.0",
    }
    return json.dumps(data, indent=4, ensure_ascii=False) + "\n"


# ---------------------------------------------------------------- previa estatica

PREVIEW_W, PREVIEW_H = 960, 540
PREVIEW_LABEL = "PRÉVIA RENDERIZADA, NÃO É CAPTURA REAL"


def _use_nine(prefix, pieces, x, y, w, h):
    """Monta um quadro de w x h px com os pedacos do elemento (cantos fixos, bordas esticadas)."""
    by = {p.name: p for p in pieces}
    r = by["topleft"].width
    out = []
    def put(name, px, py, sx=1.0, sy=1.0):
        t = f"translate({num(px)},{num(py)})" + (f" scale({num(sx)},{num(sy)})" if (sx, sy) != (1.0, 1.0) else "")
        out.append(f'<use href="#{prefix}{name}" transform="{t}"/>')
    put("center", x + r, y + r, (w - 2 * r) / by["center"].width, (h - 2 * r) / by["center"].height)
    put("top", x + r, y, (w - 2 * r) / by["top"].width)
    put("bottom", x + r, y + h - r, (w - 2 * r) / by["bottom"].width)
    put("left", x, y + r, 1.0, (h - 2 * r) / by["left"].height)
    put("right", x + w - r, y + r, 1.0, (h - 2 * r) / by["right"].height)
    put("topleft", x, y)
    put("topright", x + w - r, y)
    put("bottomleft", x, y + h - r)
    put("bottomright", x + w - r, y + h - r)
    return out


def render_preview(tokens, theme, mode):
    """SVG de uma tela de 960x540 com painel, menu, dica e dialogo montados dos SVG do tema."""
    marg = margins(tokens)
    glass = theme == "danos-glass"
    c = tokens["color"]
    def hx(n):
        return c[n][mode]["hex"]
    defs = []
    element_pieces = {}
    for index, rel in enumerate(ELEMENTS):
        kind = "glass" if glass else "opaque"
        pieces, gradients, _hints = _build(tokens, kind, marg[rel], tokens["radius"]["window"], surface_for(theme, rel))
        prefix = f"e{index}-"
        # ids unicos por elemento: o prefixo vale para pedacos e para os degrades da sombra.
        gids = {}
        for g in gradients:
            gid = g.split('id="', 1)[1].split('"', 1)[0]
            gids[gid] = prefix + gid
        for piece in pieces:
            body = piece.inner()
            for old, new in gids.items():
                body = body.replace(f"url(#{old})", f"url(#{new})")
            defs.append(f'<g id="{prefix}{piece.name}">{body}</g>')
        for g in gradients:
            for old, new in gids.items():
                g = g.replace(f'id="{old}"', f'id="{new}"')
            defs.append(g)
        element_pieces[rel] = (prefix, pieces)
    def frame(rel, x, y, w, h):
        prefix, pieces = element_pieces[rel]
        has_shadow = glass
        out = []
        if has_shadow:
            # A sombra fica fora do quadro: margens esq/dir = blur, topo = blur - y, base = blur + y.
            sh = tokens["shadow"]
            top, bottom = sh["blur"] - sh["y"], sh["blur"] + sh["y"]
            side = sh["blur"]
            by = {p.name: p for p in pieces}
            def put(name, px, py, sx=1.0, sy=1.0):
                out.append(f'<use href="#{prefix}shadow-{name}" transform="translate({num(px)},{num(py)}) '
                           f'scale({num(sx)},{num(sy)})"/>')
            put("top", x, y - top, w / by["shadow-top"].width)
            put("bottom", x, y + h, w / by["shadow-bottom"].width)
            put("left", x - side, y, 1.0, h / by["shadow-left"].height)
            put("right", x + w, y, 1.0, h / by["shadow-right"].height)
            put("topleft", x - side, y - top)
            put("topright", x + w, y - top)
            put("bottomleft", x - side, y + h)
            put("bottomright", x + w, y + h)
        return out + _use_nine(prefix, pieces, x, y, w, h)
    pm = tokens["panel"]["margin"]
    ph = tokens["panel"]["height"]
    scene = [
        # Fundo de teste: tres faixas de tokens, para ver a translucidez sobre claro, medio e escuro.
        f'<rect width="{PREVIEW_W}" height="{PREVIEW_H}" fill="{hx("accent")}"/>',
        f'<rect x="320" width="320" height="{PREVIEW_H}" fill="{hx("text-secondary")}"/>',
        f'<rect x="640" width="320" height="{PREVIEW_H}" fill="{hx("surface-raised")}"/>',
    ]
    scene += frame("widgets/panel-background", pm, PREVIEW_H - pm - ph, PREVIEW_W - 2 * pm, ph)
    scene += frame("widgets/background", 60, 90, 240, 300)
    scene += frame("dialogs/background", 360, 120, 300, 200)
    scene += frame("widgets/tooltip", 700, 150, 190, 48)
    bars = []
    for i in range(5):
        bars.append(f'<rect class="ColorScheme-Text" fill="currentColor" opacity="0.25" x="76" y="{110 + i * 34}" '
                    'width="208" height="20" rx="4"/>')
    text = (
        f'<text x="{pm}" y="22" font-family="sans-serif" font-size="16" font-weight="bold" '
        f'fill="{hx("text-primary")}" stroke="{hx("surface-base")}" stroke-width="0.5">{PREVIEW_LABEL}</text>'
        f'<text x="{pm}" y="42" font-family="sans-serif" font-size="12" fill="{hx("text-primary")}" '
        f'stroke="{hx("surface-base")}" stroke-width="0.3">{theme}, {mode}. Montada dos SVG do tema, sem Plasma '
        "e sem blur do KWin.</text>"
    )
    head = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!-- PREVIA RENDERIZADA, NAO E CAPTURA REAL. Gerado por tools/gen-plasma-theme.py (modo de previa). -->",
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{PREVIEW_W}" height="{PREVIEW_H}" viewBox="0 0 {PREVIEW_W} {PREVIEW_H}">',
        f"<defs>{_color_style(tokens, mode)}",
    ]
    return "\n".join(head + defs + ["</defs>"] + scene + bars + [text, "</svg>"]) + "\n"


def preview_files(tokens):
    return {f"previa-{theme}-{mode}.svg": render_preview(tokens, theme, mode)
            for theme in THEMES for mode in MODES}


def write_files(base, files):
    for rel, content in files.items():
        target = base / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        # newline="\n" garante a mesma saida em qualquer sistema.
        with open(target, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(content)
        print(f"gerado {target}")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--tokens", type=Path, default=DEFAULT_TOKENS, help="arquivo de tokens")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="pasta de destino dos temas")
    parser.add_argument("--check", action="store_true", help="apenas confere se o destino esta em dia")
    parser.add_argument("--preview", type=Path, metavar="DIR", help="escreve as previas estaticas em DIR")
    args = parser.parse_args(argv)

    try:
        tokens = load_theme_tokens(args.tokens)
    except TokenError as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 2

    if args.preview:
        write_files(args.preview, preview_files(tokens))
        return 0

    files = theme_files(tokens)
    if args.check:
        stale = []
        for rel, content in files.items():
            try:
                current = (args.out / rel).read_bytes()
            except OSError:
                current = None
            if current != content.encode("utf-8"):
                stale.append(rel)
        # Arquivo a mais no destino tambem desatualiza: o tema e gerado por inteiro.
        for theme in THEMES:
            base = args.out / theme
            if base.is_dir():
                for found in sorted(p for p in base.rglob("*") if p.is_file()):
                    rel = found.relative_to(args.out).as_posix()
                    if rel not in files:
                        stale.append(rel)
        if stale:
            print(f"erro: desatualizado: {', '.join(stale)}. Rode tools/gen-plasma-theme.py.", file=sys.stderr)
            return 1
        print("temas do Plasma em dia")
        return 0

    write_files(args.out, files)
    return 0


if __name__ == "__main__":
    sys.exit(main())
