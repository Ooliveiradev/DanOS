#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Gera os temas do Plasma (danos-glass-dark, danos-glass-light, danos-solid-dark e
danos-solid-light) a partir de design/tokens.json.

Uso:
    tools/gen-plasma-theme.py                  escreve os quatro temas em packages/danos-theme/
    tools/gen-plasma-theme.py --check          falha se os arquivos no destino divergem
    tools/gen-plasma-theme.py --out DIR        escolhe outro destino
    tools/gen-plasma-theme.py --preview DIR    escreve PREVIAS ESTATICAS (SVG) dos paineis e menus

Sem dependencias externas. A saida e deterministica: mesmos tokens, mesmos bytes.
Os ids dos elementos (topleft, hint-top-margin, shadow-*, mask-*) e as margens internas
(hint-*-margin) seguem o Plasma Style do Breeze (KDE libplasma, src/desktoptheme/breeze):
o design nao define as margens, entao valem as do Breeze. Nenhum desenho do Breeze e
copiado; o registro de licenca esta em THIRD-PARTY.md e REUSE.toml.

Cores: valores literais dos tokens, por modo. Vidro: surface-glass (hex e opacidade);
imagens base e solid: surface-base (painel) e surface-raised (flutuantes) a 100%;
borda: border-subtle (hex e opacidade).
"""

import argparse
import base64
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

MODES = ("dark", "light")
KINDS = ("glass", "solid")
# Um tema por tipo e por modo: o Plasma nao muda a opacidade nem a cor da borda de um SVG
# conforme o esquema de cores, e os tokens definem valores diferentes no escuro e no claro
# (surface-glass 60% e 65%; border-subtle branco e preto). Ver docs/05-design-visual.md.
THEMES = tuple(f"danos-{kind}-{mode}" for kind in KINDS for mode in MODES)
SIDES = ("top", "bottom", "left", "right")
CORNERS = ("topleft", "topright", "bottomleft", "bottomright")
SHEET_GAP = 2

# Arquivo do tema -> descricao.
ELEMENTS = {
    "dialogs/background": "dialogos",
    "widgets/background": "popups e menus",
    "widgets/panel-background": "painel",
    "widgets/tooltip": "dicas",
}

# Margem interna (hint-*-margin, em px) de cada arquivo: o design (docs/05-design-visual.md)
# NAO define a margem interna dos elementos, entao ficam os valores do Breeze, sem mudanca.
# Fonte: libplasma 6.6.4 (pacote plasma-desktoptheme do Ubuntu resolute, 6.6.4-0ubuntu1),
# src/desktoptheme/breeze/<arquivo>.svg, retangulos id="hint-top-margin" etc.
# PENDENCIA DE DESIGN DO DONO: definir as margens internas do DanOS.
BREEZE_MARGINS = {
    "dialogs/background": 4,
    "widgets/background": 14,
    "widgets/panel-background": 4,
    "widgets/tooltip": 4,
}


def theme_parts(theme):
    """'danos-glass-dark' -> ('glass', 'dark')."""
    _, kind, mode = theme.split("-")
    return kind, mode


def load_theme_tokens(path):
    tokens = _cs.load_tokens(path)
    try:
        window_radius = tokens["radius"]["window"]
        shadow = tokens["shadow"]
        for key in ("x", "y", "blur", "opacity", "color"):
            shadow[key]
        for mode in MODES:
            for name in ("surface-base", "surface-glass", "border-subtle"):
                tokens["color"][name][mode]["hex"]
            tokens["color"]["surface-glass"][mode]["opacity"]
            tokens["color"]["border-subtle"][mode]["opacity"]
        tokens["glass"]["blur-strength"]
    except (KeyError, TypeError) as exc:
        raise TokenError(f"token de tema ausente em {path}: {exc}") from exc
    if not isinstance(window_radius, (int, float)) or window_radius < 2:
        raise TokenError("radius.window deve ser um numero maior ou igual a 2")
    return tokens


def num(value):
    text = f"{round(float(value), 3):g}"
    return text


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
    """Desenho dos nove pedacos do quadro com cantos arredondados, borda de 1 px por dentro.

    fill e border: {"hex": "#RRGGBB", "opacity": 0..1}, valores literais dos tokens.
    """
    r = num(radius)
    inner = num(radius - 1)
    edge = 8  # largura dos pedacos esticaveis; o Plasma estica

    def paint(spec):
        out = f'fill="{spec["hex"]}"'
        if spec["opacity"] < 1:
            out += f' opacity="{num(spec["opacity"])}"'
        return out

    fcls = paint(fill)
    bcls = paint(border)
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


# ---------------------------------------------------------------- sombra
#
# A sombra e UM desfoque gaussiano continuo (o de uma caixa de sombra CSS "x y blur cor":
# sigma = blur / 2, retangulo da janela deslocado de (x, y)), fatiado em nove tiles PNG.
# Cada tile e um pedaco da MESMA funcao, entao nao ha emenda entre eles:
#   alpha(px, py) = pico * Phi((px - mh) / sigma) * Phi((py - mv) / sigma) - corte
# onde px, py sao as distancias (em px) do pixel as bordas externas do conjunto e mh, mv as
# distancias da borda externa ate a borda do retangulo da sombra. O desfoque de um retangulo
# e separavel, por isso a formula e exata para janelas maiores que dois tiles de canto.
#   * Recorte interno: onde a janela existe (retangulo de raio `radius`, cantos arredondados) o
#     alpha e zero, com cobertura por superamostragem 4x4. Assim o triangulo entre o arco do
#     canto e o canto reto do tile recebe sombra e o vidro nao mostra sombra atras de si.
#   * `corte` e o valor do desfoque na borda externa; subtraido, a sombra chega a zero DENTRO
#     do tile (sem degrau na borda externa).
#   * Os tiles de canto vao ate `3 sigma` alem da borda do retangulo da sombra, onde o desfoque
#     ja varia menos que 1/255 do pico: depois deles os tiles laterais sao constantes.
SHADOW_SIGMAS = 3
SHADOW_STRIP = 8  # largura do tile lateral, que o Plasma estica
SUPERSAMPLE = 4


def _phi(value):
    return 0.5 * (1 + math.erf(value / math.sqrt(2)))


class ShadowModel:
    """Geometria e funcao de alpha da sombra, a partir do token shadow e do raio da janela."""

    def __init__(self, shadow, radius):
        blur, dx, dy = shadow["blur"], shadow["x"], shadow["y"]
        self.peak = shadow["opacity"]
        self.sigma = blur / 2
        self.radius = radius
        # Margem de sombra fora da janela (hint-*-margin) e distancia da borda externa ate a
        # borda do retangulo da sombra, por lado.
        self.ext = {"left": blur + dx, "right": blur - dx, "top": blur - dy, "bottom": blur + dy}
        self.mask = {"left": self.ext["left"] + dx, "right": self.ext["right"] - dx,
                     "top": self.ext["top"] + dy, "bottom": self.ext["bottom"] - dy}
        reach = SHADOW_SIGMAS * self.sigma
        # Tamanho do tile de canto em cada lado: cobre o desfoque inteiro e o arco do raio.
        self.size = {s: int(math.ceil(max(self.mask[s] + reach, self.ext[s] + radius))) for s in self.ext}
        self.cut = self.peak * _phi(-min(self.mask.values()) / self.sigma)

    def raw(self, ph, pv, side_h, side_v):
        """Desfoque sem recorte no ponto a (ph, pv) das bordas externas side_h e side_v (None: lado sem canto)."""
        value = self.peak
        if side_h is not None:
            value *= _phi((ph - self.mask[side_h]) / self.sigma)
        if side_v is not None:
            value *= _phi((pv - self.mask[side_v]) / self.sigma)
        return max(0.0, value - self.cut)

    def inside_window(self, ph, pv, side_h, side_v):
        """True se o ponto esta dentro da janela (retangulo de cantos arredondados)."""
        r = self.radius
        if side_h is None:
            eh, in_h = None, True
        else:
            eh, in_h = self.ext[side_h], ph >= self.ext[side_h]
        if side_v is None:
            ev, in_v = None, True
        else:
            ev, in_v = self.ext[side_v], pv >= self.ext[side_v]
        if not (in_h and in_v):
            return False
        if eh is None or ev is None:
            return True
        if ph < eh + r and pv < ev + r:
            return (ph - (eh + r)) ** 2 + (pv - (ev + r)) ** 2 <= r * r
        return True

    def alpha(self, ph, pv, side_h, side_v):
        """Alpha (0 a 255) do pixel com centro em (ph, pv), ja recortado pela janela."""
        n = SUPERSAMPLE
        covered = 0
        for i in range(n):
            for j in range(n):
                if self.inside_window(ph - 0.5 + (i + 0.5) / n, pv - 0.5 + (j + 0.5) / n, side_h, side_v):
                    covered += 1
        value = self.raw(ph, pv, side_h, side_v) * (1 - covered / (n * n))
        return int(round(value * 255))


def _png_chunk(kind, data):
    body = kind + data
    return len(data).to_bytes(4, "big") + body + (zlib.crc32(body) & 0xFFFFFFFF).to_bytes(4, "big")


def png_alpha(width, height, rows):
    """PNG indexado de 8 bits: preto, com o indice do pixel igual ao alpha (tRNS).

    zlib nivel 0 (blocos sem compressao) para que os bytes nao dependam da versao do zlib.
    """
    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    header = width.to_bytes(4, "big") + height.to_bytes(4, "big") + bytes([8, 3, 0, 0, 0])
    return (b"\x89PNG\r\n\x1a\n" + _png_chunk(b"IHDR", header)
            + _png_chunk(b"PLTE", b"\x00\x00\x00" * 256)
            + _png_chunk(b"tRNS", bytes(range(256)))
            + _png_chunk(b"IDAT", zlib.compress(raw, 0)) + _png_chunk(b"IEND", b""))


def _image(width, height, rows):
    data = base64.b64encode(png_alpha(width, height, rows)).decode("ascii")
    return (f'<image width="{num(width)}" height="{num(height)}" '
            f'xlink:href="data:image/png;base64,{data}"/>')


def _shadow_tile(model, width, height, side_h, side_v):
    """Linhas de alpha de um tile. side_h/side_v: lado de que o tile e o canto (ou None se a direcao e esticada)."""
    rows = []
    for y in range(height):
        pv = (y + 0.5) if side_v != "bottom" else (height - y - 0.5)
        if side_v is None:
            pv = None
        row = []
        for x in range(width):
            ph = (x + 0.5) if side_h != "right" else (width - x - 0.5)
            if side_h is None:
                ph = None
            row.append(model.alpha(ph if ph is not None else 0.0, pv if pv is not None else 0.0, side_h, side_v))
        rows.append(row)
    return rows


def _shadow_pieces(shadow, radius):
    """Nove tiles da sombra, o mesmo desfoque fatiado. Devolve (pecas, [], margens)."""
    model = ShadowModel(shadow, radius)
    size, strip = model.size, SHADOW_STRIP
    layout = {
        "topleft": (size["left"], size["top"], "left", "top"),
        "topright": (size["right"], size["top"], "right", "top"),
        "bottomleft": (size["left"], size["bottom"], "left", "bottom"),
        "bottomright": (size["right"], size["bottom"], "right", "bottom"),
        "top": (strip, size["top"], None, "top"),
        "bottom": (strip, size["bottom"], None, "bottom"),
        "left": (size["left"], strip, "left", None),
        "right": (size["right"], strip, "right", None),
    }
    pieces = []
    for name, (w, h, side_h, side_v) in layout.items():
        pieces.append(Piece(f"shadow-{name}", w, h, _image(w, h, _shadow_tile(model, w, h, side_h, side_v))))
    pieces.append(Piece("shadow-center", strip, strip, f'<rect width="{strip}" height="{strip}" fill="none"/>'))
    return pieces, [], dict(model.ext)


def surface_for(rel):
    """Token do fundo opaco: o painel e surface-base, o resto (flutuante) e surface-raised (issue C3)."""
    return "surface-base" if rel == "widgets/panel-background" else "surface-raised"


def _build(tokens, theme, rel, translucent):
    """Pedacos, degrades e hints de um arquivo do tema.

    translucent=True e o arquivo translucent/ do vidro: surface-glass, sombra e mascara do blur.
    False e a imagem base opaca (opacidade 100%, sem sombra, como a issue C3 pede).
    A borda (border-subtle) e o raio valem nos dois.
    """
    _, mode = theme_parts(theme)
    colors = tokens["color"]
    border = {"hex": colors["border-subtle"][mode]["hex"], "opacity": colors["border-subtle"][mode]["opacity"]}
    if translucent:
        glass = colors["surface-glass"][mode]
        fill = {"hex": glass["hex"], "opacity": glass["opacity"]}
    else:
        fill = {"hex": colors[surface_for(rel)][mode]["hex"], "opacity": 1}
    radius = tokens["radius"]["window"]
    pieces = _frame_shapes(radius, fill, border)
    gradients = []
    margin = BREEZE_MARGINS[rel]
    hints = [(f"hint-{s}-margin", margin) for s in SIDES]
    if translucent:
        shadow_pieces, gradients, extents = _shadow_pieces(tokens["shadow"], radius)
        pieces += shadow_pieces + _mask_shapes(radius)
        hints += [(f"shadow-hint-{s}-margin", extents[s]) for s in SIDES]
    return pieces, gradients, hints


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


def theme_files(tokens):
    """Mapa caminho-relativo -> conteudo de todos os arquivos dos temas."""
    files = {}
    for theme in THEMES:
        kind, _ = theme_parts(theme)
        svgs = {}
        for rel in ELEMENTS:
            # Imagem base: opaca nos dois tipos (sem blur o Plasma cai nela).
            opaque = render_sheet(tokens, theme, rel, translucent=False)
            svgs[f"{rel}.svg"] = opaque
            if kind == "glass":
                svgs[f"translucent/{rel}.svg"] = render_sheet(tokens, theme, rel, translucent=True)
            else:
                # O solid tambem leva translucent/ opaco: sem ele o Plasma usaria o Breeze
                # translucido quando o blur do KWin estiver disponivel.
                svgs[f"translucent/{rel}.svg"] = opaque
        for path, content in svgs.items():
            files[f"{theme}/{path}"] = content
        files[f"{theme}/plasmarc"] = render_plasmarc(theme)
        files[f"{theme}/metadata.json"] = render_metadata(theme, svgs)
    return files


def render_sheet(tokens, theme, rel, translucent):
    pieces, gradients, hints = _build(tokens, theme, rel, translucent)
    return _emit(pieces, gradients, hints)


def _emit(pieces, gradients, hints):
    pos, hint_pos, width, height = _layout(pieces, hints)
    lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!-- Gerado por tools/gen-plasma-theme.py a partir de design/tokens.json. Nao edite a mao. -->",
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{num(width)}" height="{num(height)}" viewBox="0 0 {num(width)} {num(height)}">',
    ]
    if gradients:
        lines.append("<defs>" + "".join(gradients) + "</defs>")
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
    blur = "true" if theme_parts(theme)[0] == "glass" else "false"
    return (
        "# Gerado por tools/gen-plasma-theme.py. Nao edite a mao.\n"
        "# A intensidade do blur e do KWin (kwinrc, Effect-blur), nao deste arquivo.\n"
        "[BlurBehindEffect]\n"
        f"enabled={blur}\n"
    )


# Nomes definidos pelo dono: Name em pt-BR (padrao) e Name[en] em ingles, como o Plasma espera.
NAMES = {
    "danos-glass-dark": ("DanOS Vidro Escuro", "DanOS Glass Dark"),
    "danos-glass-light": ("DanOS Vidro Claro", "DanOS Glass Light"),
    "danos-solid-dark": ("DanOS Sólido Escuro", "DanOS Solid Dark"),
    "danos-solid-light": ("DanOS Sólido Claro", "DanOS Solid Light"),
}
MODE_NAMES = {"dark": "escuro", "light": "claro"}
DESCRIPTIONS = {
    "glass": "Plasma Style translucido (vidro fosco), com imagens base opacas de reserva. Modo {mode}.",
    "solid": "Plasma Style opaco, sem translucidez. Modo {mode}.",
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
            "Description": DESCRIPTIONS[theme_parts(theme)[0]].format(mode=MODE_NAMES[theme_parts(theme)[1]]),
            "Id": theme,
            "License": "LGPL-2.0-or-later",
            "Name": NAMES[theme][0],
            "Name[en]": NAMES[theme][1],
            "Version": content_version(svgs),
        },
        "X-Plasma-API": "5.0",
    }
    return json.dumps(data, indent=4, ensure_ascii=False) + "\n"


# ---------------------------------------------------------------- previa estatica

PREVIEW_W, PREVIEW_H = 960, 540
PREVIEW_LABEL = "PRÉVIA RENDERIZADA, NÃO É CAPTURA REAL"


def _use_nine(prefix, pieces, x, y, w, h, kind=""):
    """Monta o conjunto de w x h px a partir dos nove tiles `kind`+nome (cantos fixos, lados esticados)."""
    by = {p.name: p for p in pieces}

    def size(name):
        piece = by[kind + name]
        return piece.width, piece.height

    out = []

    def put(name, px, py, sx=1.0, sy=1.0):
        tr = f"translate({num(px)},{num(py)})" + (f" scale({num(sx)},{num(sy)})" if (sx, sy) != (1.0, 1.0) else "")
        out.append(f'<use href="#{prefix}{kind}{name}" transform="{tr}"/>')

    lw, th = size("topleft")
    rw, bh = size("bottomright")
    cw, ch = size("center")
    put("center", x + lw, y + th, (w - lw - rw) / cw, (h - th - bh) / ch)
    put("top", x + lw, y, (w - lw - rw) / size("top")[0])
    put("bottom", x + lw, y + h - bh, (w - lw - rw) / size("bottom")[0])
    put("left", x, y + th, 1.0, (h - th - bh) / size("left")[1])
    put("right", x + w - rw, y + th, 1.0, (h - th - bh) / size("right")[1])
    put("topleft", x, y)
    put("topright", x + w - rw, y)
    put("bottomleft", x, y + h - bh)
    put("bottomright", x + w - rw, y + h - bh)
    return out


def render_preview(tokens, theme):
    """SVG de uma tela de 960x540 com painel, menu, dica e dialogo montados dos SVG do tema."""
    kind, mode = theme_parts(theme)
    glass = kind == "glass"
    c = tokens["color"]

    def hx(n):
        return c[n][mode]["hex"]

    defs = []
    element_pieces = {}
    for index, rel in enumerate(ELEMENTS):
        pieces, gradients, _hints = _build(tokens, theme, rel, glass)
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
        if not glass:
            return _use_nine(prefix, pieces, x, y, w, h)
        # A sombra e o mesmo desfoque em nove tiles; o conjunto cobre a janela mais as margens.
        ext = _shadow_extents(tokens)
        shadow = _use_nine(prefix, pieces, x - ext["left"], y - ext["top"],
                           w + ext["left"] + ext["right"], h + ext["top"] + ext["bottom"], kind="shadow-")
        return shadow + _use_nine(prefix, pieces, x, y, w, h)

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
        bars.append(f'<rect fill="{hx("text-primary")}" opacity="0.25" x="76" y="{110 + i * 34}" '
                    'width="208" height="20" rx="4"/>')
    text = (
        f'<text x="{pm}" y="22" font-family="sans-serif" font-size="16" font-weight="bold" '
        f'fill="{hx("text-primary")}" stroke="{hx("surface-base")}" stroke-width="0.5">{PREVIEW_LABEL}</text>'
        f'<text x="{pm}" y="42" font-family="sans-serif" font-size="12" fill="{hx("text-primary")}" '
        f'stroke="{hx("surface-base")}" stroke-width="0.3">{theme}. Montada dos SVG do tema, sem Plasma '
        "e sem blur do KWin.</text>"
    )
    head = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!-- PREVIA RENDERIZADA, NAO E CAPTURA REAL. Gerado por tools/gen-plasma-theme.py (modo de previa). -->",
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{PREVIEW_W}" height="{PREVIEW_H}" viewBox="0 0 {PREVIEW_W} {PREVIEW_H}">',
        "<defs>",
    ]
    return "\n".join(head + defs + ["</defs>"] + scene + bars + [text, "</svg>"]) + "\n"


def _shadow_extents(tokens):
    return ShadowModel(tokens["shadow"], tokens["radius"]["window"]).ext


def render_shadow_montage(tokens, theme, frame_w=300, frame_h=200, labeled=True):
    """Janela montada dos nove tiles da sombra (e do quadro do vidro) como o Plasma monta.

    labeled=True: com fundo e rotulo (previa para olhos). labeled=False: so a sombra, em fundo
    transparente, para o teste conferir pixel a pixel contra o modelo.
    """
    assert theme_parts(theme)[0] == "glass"
    rel = "widgets/background"
    pieces, _gradients, _hints = _build(tokens, theme, rel, True)
    ext = _shadow_extents(tokens)
    pad = 24
    width = max(frame_w + ext["left"] + ext["right"] + 2 * pad, 520 if labeled else 0)
    height = frame_h + ext["top"] + ext["bottom"] + 2 * pad + (60 if labeled else 0)
    top = pad + (60 if labeled else 0)
    x, y = pad + ext["left"], top + ext["top"]
    body = [f'<g id="p-{piece.name}">{piece.inner()}</g>' for piece in pieces]
    scene = []
    if labeled:
        scene.append(f'<rect width="{num(width)}" height="{num(height)}" fill="#FFFFFF"/>')
    scene += _use_nine("p-", pieces, x - ext["left"], y - ext["top"],
                       frame_w + ext["left"] + ext["right"], frame_h + ext["top"] + ext["bottom"], kind="shadow-")
    if labeled:
        scene += _use_nine("p-", pieces, x, y, frame_w, frame_h)
        scene.append(
            f'<text x="{pad}" y="24" font-family="sans-serif" font-size="16" font-weight="bold" '
            f'fill="#000000">{PREVIEW_LABEL}</text>'
            f'<text x="{pad}" y="44" font-family="sans-serif" font-size="12" fill="#000000">'
            f'{theme}: sombra montada dos nove tiles sobre fundo branco; sem Plasma e sem blur do KWin.</text>')
    head = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<!-- PREVIA RENDERIZADA, NAO E CAPTURA REAL. Gerado por tools/gen-plasma-theme.py (modo de previa). -->",
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{num(width)}" height="{num(height)}" viewBox="0 0 {num(width)} {num(height)}">',
        "<defs>",
    ]
    return "\n".join(head + body + ["</defs>"] + scene + ["</svg>"]) + "\n"


def preview_files(tokens):
    files = {f"previa-{theme}.svg": render_preview(tokens, theme) for theme in THEMES}
    for theme in THEMES:
        if theme_parts(theme)[0] == "glass":
            files[f"previa-sombra-{theme}.svg"] = render_shadow_montage(tokens, theme)
    return files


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
        # Inclui pastas danos-* que nao sao mais gerados (por exemplo, nomes antigos dos temas).
        extra = sorted(d.name for d in args.out.glob("danos-*") if d.is_dir() and d.name not in THEMES)
        for theme in (*THEMES, *extra):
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
