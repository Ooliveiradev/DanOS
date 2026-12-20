# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Testes do gerador dos temas do Plasma (RF10, RF12). Rode: pytest tests/plasma-theme"""

import base64
import copy
import importlib.util
import json
import math
import os
import re
import shutil
import subprocess
import sys
import zlib
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent.parent
SPEC = importlib.util.spec_from_file_location("gen_plasma_theme", ROOT / "tools" / "gen-plasma-theme.py")
gen = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(gen)

GENERATOR = str(ROOT / "tools" / "gen-plasma-theme.py")
THEME_DIR = ROOT / "packages" / "danos-theme"
TOKENS_PATH = ROOT / "design" / "tokens.json"
NINE = ["topleft", "top", "topright", "left", "center", "right", "bottomleft", "bottom", "bottomright"]
HEX_RE = re.compile(r"#[0-9A-Fa-f]{6}\b")


@pytest.fixture(scope="module")
def tokens():
    return gen.load_theme_tokens(TOKENS_PATH)


@pytest.fixture(scope="module")
def files(tokens):
    return gen.theme_files(tokens)


def ids_of(content):
    root = ET.fromstring(content)
    return {el.get("id") for el in root.iter() if el.get("id")}


def run_check(out=None):
    cmd = [sys.executable, GENERATOR, "--check"] + (["--out", str(out)] if out else [])
    return subprocess.run(cmd, capture_output=True, text=True)


def fills(content, color):
    """Elementos que pintam com a cor `color` (hex dos tokens)."""
    return [el for el in ET.fromstring(content).iter() if el.get("fill", "").upper() == color.upper()]


def test_check_passa_no_repositorio():
    result = run_check()
    assert result.returncode == 0, result.stderr


def test_check_falha_com_arquivo_alterado(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-glass-dark" / "plasmarc").write_text("[BlurBehindEffect]\nenabled=false\n", encoding="utf-8")
    result = run_check(tmp_path)
    assert result.returncode == 1
    assert "danos-glass-dark/plasmarc" in result.stderr


def test_check_falha_com_arquivo_a_mais(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-solid-dark" / "sobra.svg").write_text("<svg/>", encoding="utf-8")
    assert run_check(tmp_path).returncode == 1


def test_check_falha_com_tema_antigo_que_sobrou(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-glass").mkdir()
    (tmp_path / "danos-glass" / "plasmarc").write_text("[BlurBehindEffect]\nenabled=true\n", encoding="utf-8")
    result = run_check(tmp_path)
    assert result.returncode == 1
    assert "danos-glass/plasmarc" in result.stderr


def test_check_falha_com_arquivo_faltando(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-solid-light" / "plasmarc").unlink()
    result = run_check(tmp_path)
    assert result.returncode == 1
    assert "danos-solid-light/plasmarc" in result.stderr


def test_no_repositorio_so_ha_os_temas_gerados():
    assert sorted(p.name for p in THEME_DIR.glob("danos-*")) == sorted(gen.THEMES)


def test_saida_deterministica(tokens):
    assert gen.theme_files(tokens) == gen.theme_files(tokens)


def test_quatro_temas_todos_os_svg_sao_xml_valido(files):
    assert gen.THEMES == ("danos-glass-dark", "danos-glass-light", "danos-solid-dark", "danos-solid-light")
    svgs = [p for p in files if p.endswith(".svg")]
    assert len(svgs) == 4 * 8
    for path in svgs:
        assert ET.fromstring(files[path]).tag.endswith("svg"), path


@pytest.mark.parametrize("theme", gen.THEMES)
def test_metadata_id_igual_a_pasta(theme):
    meta = json.loads((THEME_DIR / theme / "metadata.json").read_text(encoding="utf-8"))
    assert meta["KPlugin"]["Id"] == theme
    assert meta["X-Plasma-API"]
    assert re.fullmatch(r"\d+\.\d+\.\d+", meta["KPlugin"]["Version"])


@pytest.mark.parametrize("theme,pt,en", [
    ("danos-glass-dark", "DanOS Vidro Escuro", "DanOS Glass Dark"),
    ("danos-glass-light", "DanOS Vidro Claro", "DanOS Glass Light"),
    ("danos-solid-dark", "DanOS S\u00f3lido Escuro", "DanOS Solid Dark"),
    ("danos-solid-light", "DanOS S\u00f3lido Claro", "DanOS Solid Light"),
])
def test_nomes_em_pt_br_e_en(theme, pt, en):
    """Nomes definidos pelo dono: Name em pt-BR, Name[en] em ingles; o id nao muda."""
    meta = json.loads((THEME_DIR / theme / "metadata.json").read_text(encoding="utf-8"))["KPlugin"]
    assert meta["Id"] == theme
    assert meta["Name"] == pt
    assert meta["Name[en]"] == en


def test_versao_muda_quando_um_svg_muda(tokens):
    changed = copy.deepcopy(tokens)
    changed["radius"]["window"] = 10
    before = json.loads(gen.theme_files(tokens)["danos-glass-dark/metadata.json"])["KPlugin"]["Version"]
    after = json.loads(gen.theme_files(changed)["danos-glass-dark/metadata.json"])["KPlugin"]["Version"]
    assert before != after


@pytest.mark.parametrize("theme", gen.THEMES)
def test_plasmarc_blur_por_tipo(files, theme):
    expected = "true" if "glass" in theme else "false"
    assert f"[BlurBehindEffect]\nenabled={expected}\n" in files[f"{theme}/plasmarc"]


@pytest.mark.parametrize("mode", gen.MODES)
@pytest.mark.parametrize("rel", gen.ELEMENTS)
def test_vidro_tem_quadro_sombra_mascara_e_margens(files, rel, mode):
    ids = ids_of(files[f"danos-glass-{mode}/translucent/{rel}.svg"])
    for name in NINE:
        assert name in ids and f"shadow-{name}" in ids and f"mask-{name}" in ids, name
    for side in gen.SIDES:
        assert f"hint-{side}-margin" in ids and f"shadow-hint-{side}-margin" in ids


@pytest.mark.parametrize("theme", gen.THEMES)
@pytest.mark.parametrize("rel", gen.ELEMENTS)
def test_base_opaca_sem_sombra_nem_mascara_e_com_fundo_a_100(tokens, files, theme, rel):
    """Issue C3: surface-base no painel, surface-raised nos flutuantes, 100%, sem sombra."""
    mode = theme.rsplit("-", 1)[1]
    token = "surface-base" if rel == "widgets/panel-background" else "surface-raised"
    bg_hex = tokens["color"][token][mode]["hex"]
    paths = [f"{theme}/{rel}.svg"] + ([f"{theme}/translucent/{rel}.svg"] if "solid" in theme else [])
    for path in paths:
        content = files[path]
        ids = ids_of(content)
        assert all(n in ids for n in NINE), path
        assert not any(i.startswith(("shadow-", "mask-", "shadow-hint")) for i in ids), path
        painted = fills(content, bg_hex)
        assert painted, path
        # O fundo e opaco: so a borda (border-subtle) tem opacidade.
        assert all(el.get("opacity") is None for el in painted), path


def test_solid_translucent_igual_ao_base(files):
    for mode in gen.MODES:
        for rel in gen.ELEMENTS:
            assert files[f"danos-solid-{mode}/translucent/{rel}.svg"] == files[f"danos-solid-{mode}/{rel}.svg"]


@pytest.mark.parametrize("mode,opacity", [("dark", 0.7), ("light", 0.65)])
def test_opacidade_do_vidro_e_a_do_token_de_cada_modo(tokens, files, mode, opacity):
    """surface-glass: 70% no escuro (decisao do dono) e 65% no claro (docs/05-design-visual.md)."""
    glass = tokens["color"]["surface-glass"][mode]
    assert glass["opacity"] == opacity
    for rel in gen.ELEMENTS:
        painted = fills(files[f"danos-glass-{mode}/translucent/{rel}.svg"], glass["hex"])
        assert painted, rel
        assert all(float(el.get("opacity")) == opacity for el in painted), rel


def _lum(rgb):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _rgb(hexa):
    return tuple(int(hexa[i:i + 2], 16) for i in (1, 3, 5))


@pytest.mark.parametrize("mode,fundo", [("dark", (255, 255, 255)), ("light", (0, 0, 0))])
def test_contraste_do_texto_no_pior_fundo_passa_de_4_5(tokens, mode, fundo):
    """Texto (text-primary) sobre o vidro composto sobre o pior papel de parede (branco no escuro, preto no claro)."""
    glass = tokens["color"]["surface-glass"][mode]
    over = tuple(glass["opacity"] * c + (1 - glass["opacity"]) * f for c, f in zip(_rgb(glass["hex"]), fundo))
    text = _lum(_rgb(tokens["color"]["text-primary"][mode]["hex"]))
    bg = _lum(over)
    ratio = (max(text, bg) + 0.05) / (min(text, bg) + 0.05)
    assert ratio >= 4.5, ratio


@pytest.mark.parametrize("mode,hexa", [("dark", "#FFFFFF"), ("light", "#000000")])
def test_borda_e_o_border_subtle_de_cada_modo(tokens, files, mode, hexa):
    """border-subtle: #FFFFFF a 10% no escuro e #000000 a 10% no claro."""
    border = tokens["color"]["border-subtle"][mode]
    assert border["hex"] == hexa and border["opacity"] == 0.1
    for theme in (f"danos-glass-{mode}", f"danos-solid-{mode}"):
        for rel in gen.ELEMENTS:
            for path in (f"{theme}/{rel}.svg", f"{theme}/translucent/{rel}.svg"):
                painted = fills(files[path], hexa)
                assert painted, path
                assert all(float(el.get("opacity")) == 0.1 for el in painted), path


def test_raio_vem_dos_tokens(tokens):
    changed = copy.deepcopy(tokens)
    changed["radius"]["window"] = 16
    root = ET.fromstring(gen.theme_files(changed)["danos-solid-dark/widgets/tooltip.svg"])
    corner = next(el for el in root.iter() if el.get("id") == "topleft")
    assert "A16,16" in "".join(p.get("d", "") for p in corner.iter())


def test_raio_e_12_nos_tokens(tokens):
    assert tokens["radius"]["window"] == 12


@pytest.mark.parametrize("rel,margin", [("dialogs/background", 4), ("widgets/background", 14),
                                        ("widgets/panel-background", 4), ("widgets/tooltip", 4)])
def test_margens_internas_sao_as_do_breeze(files, rel, margin):
    """O design nao define margens internas: valem as do Breeze (libplasma 6.6.4)."""
    assert gen.BREEZE_MARGINS[rel] == margin
    for theme in gen.THEMES:
        root = ET.fromstring(files[f"{theme}/{rel}.svg"])
        for side in gen.SIDES:
            hint = next(el for el in root.iter() if el.get("id") == f"hint-{side}-margin")
            assert float(hint.get("width")) == margin and float(hint.get("height")) == margin


# ---------------------------------------------------------------- sombra (D1)

def decode_png(data):
    """Decodifica PNG de 8 bits, sem entrelacamento, tipos 3 (indexado, com tRNS) e 6 (RGBA).

    Devolve (largura, altura, linhas de alpha).
    """
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    pos, chunks = 8, {}
    idat = b""
    while pos < len(data):
        size = int.from_bytes(data[pos:pos + 4], "big")
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + size]
        assert zlib.crc32(kind + body) & 0xFFFFFFFF == int.from_bytes(data[pos + 8 + size:pos + 12 + size], "big")
        if kind == b"IDAT":
            idat += body
        else:
            chunks[kind] = body
        pos += 12 + size
    w, h = int.from_bytes(chunks[b"IHDR"][:4], "big"), int.from_bytes(chunks[b"IHDR"][4:8], "big")
    depth, ctype, _, _, interlace = chunks[b"IHDR"][8:13]
    assert depth == 8 and interlace == 0 and ctype in (3, 6), (depth, ctype, interlace)
    bpp = 1 if ctype == 3 else 4
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows, prev = [], bytearray(stride)
    for y in range(h):
        ft = raw[y * (stride + 1)]
        line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            if ft == 1:
                line[i] = (line[i] + a) & 255
            elif ft == 2:
                line[i] = (line[i] + b) & 255
            elif ft == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif ft == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pred = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                line[i] = (line[i] + pred) & 255
            else:
                assert ft == 0, ft
        rows.append(line)
        prev = line
    if ctype == 3:
        trns = chunks.get(b"tRNS", b"")
        alpha = [list(trns[v] if v < len(trns) else 255 for v in row) for row in rows]
    else:
        alpha = [list(row[3::4]) for row in rows]
    return w, h, alpha


def tiles_of(content):
    """Alpha de cada tile shadow-* de um SVG gerado: {nome: (w, h, linhas)}."""
    out = {}
    root = ET.fromstring(content)
    for el in root.iter():
        gid = el.get("id") or ""
        if gid.startswith("shadow-") and not gid.startswith("shadow-hint") and not gid.startswith("shadow-g"):
            for img in el.iter():
                if img.tag.endswith("image"):
                    href = img.get("{http://www.w3.org/1999/xlink}href")
                    assert href.startswith("data:image/png;base64,")
                    out[gid[len("shadow-"):]] = decode_png(base64.b64decode(href.split(",", 1)[1]))
    return out


def phi(v):
    return 0.5 * (1 + math.erf(v / math.sqrt(2)))


def sdf_rounded_rect(px, py, x0, y0, w, h, r):
    qx = abs(px - (x0 + w / 2)) - (w / 2 - r)
    qy = abs(py - (y0 + h / 2)) - (h / 2 - r)
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r


def expected_shadow(tokens, fw, fh):
    """Modelo independente: desfoque gaussiano de uma caixa de sombra, recortado pela janela.

    Devolve (W, H, funcao (x, y) -> alpha 0..255 sem recorte, geometria da janela).
    """
    sh = tokens["shadow"]
    blur, dx, dy, peak = sh["blur"], sh["x"], sh["y"], sh["opacity"]
    sigma = blur / 2
    el, er, et, eb = blur + dx, blur - dx, blur - dy, blur + dy
    ml, mr, mt, mb = el + dx, er - dx, et + dy, eb - dy
    cut = peak * phi(-min(ml, mr, mt, mb) / sigma)
    width, height = fw + el + er, fh + et + eb

    def raw(x, y):
        px, py = x + 0.5, y + 0.5
        sx = phi((px - ml) / sigma) + phi((width - px - mr) / sigma) - 1
        sy = phi((py - mt) / sigma) + phi((height - py - mb) / sigma) - 1
        return max(0.0, peak * sx * sy - cut) * 255

    return width, height, raw, (el, et, fw, fh)


def assemble_nine(tiles, width, height):
    """Monta o conjunto como o Plasma: cantos no tamanho natural, lados esticados, centro vazio."""
    lw, th = tiles["topleft"][0], tiles["topleft"][1]
    rw, bh = tiles["bottomright"][0], tiles["bottomright"][1]
    grid = [[0] * width for _ in range(height)]
    for y in range(height):
        if y < th:
            row_kind, ty = "top", y
        elif y >= height - bh:
            row_kind, ty = "bottom", y - (height - bh)
        else:
            row_kind, ty = "mid", None
        for x in range(width):
            if x < lw:
                col_kind, tx = "left", x
            elif x >= width - rw:
                col_kind, tx = "right", x - (width - rw)
            else:
                col_kind, tx = "mid", None
            if row_kind == "mid" and col_kind == "mid":
                continue
            if row_kind == "mid":
                grid[y][x] = tiles[col_kind][2][min(y - th, tiles[col_kind][1] - 1)][tx]
            elif col_kind == "mid":
                grid[y][x] = tiles[row_kind][2][ty][min(x - lw, tiles[row_kind][0] - 1)]
            else:
                grid[y][x] = tiles[row_kind + col_kind][2][ty][tx]
    return grid


def check_against_model(tokens, grid, fw, fh, offset=(0, 0), tol=1.6):
    """Compara o raster com o modelo fora e dentro da janela; devolve a pior diferenca."""
    width, height, raw, (wx, wy, ww, wh) = expected_shadow(tokens, fw, fh)
    r = tokens["radius"]["window"]
    worst = 0.0
    for y in range(height):
        for x in range(width):
            sdf = sdf_rounded_rect(x + 0.5, y + 0.5, wx, wy, ww, wh, r)
            got = grid[y + offset[1]][x + offset[0]]
            if sdf > 1.5:
                diff = abs(got - raw(x, y))
            elif sdf < -1.5:
                diff = got  # dentro da janela nao ha sombra
            else:
                continue
            worst = max(worst, diff)
            assert diff <= tol, (x, y, got, raw(x, y), sdf)
    return worst


@pytest.mark.parametrize("theme", ["danos-glass-dark", "danos-glass-light"])
def test_sombra_segue_os_tokens(tokens, files, theme):
    sh = tokens["shadow"]
    assert (sh["x"], sh["y"], sh["blur"], sh["opacity"], sh["color"]) == (0, 8, 24, 0.25, "#000000")
    root = ET.fromstring(files[f"{theme}/translucent/widgets/background.svg"])
    hints = {el.get("id"): float(el.get("height")) for el in root.iter() if el.get("id", "").startswith("shadow-hint")}
    assert hints["shadow-hint-top-margin"] == sh["blur"] - sh["y"]
    assert hints["shadow-hint-bottom-margin"] == sh["blur"] + sh["y"]
    assert hints["shadow-hint-left-margin"] == sh["blur"] == hints["shadow-hint-right-margin"]


@pytest.mark.parametrize("rel", gen.ELEMENTS)
@pytest.mark.parametrize("theme", ["danos-glass-dark", "danos-glass-light"])
def test_tiles_da_sombra_cobrem_o_desfoque_e_o_raio(tokens, files, theme, rel):
    """Tile de canto >= margem + max(3 sigma, raio); alpha chega a 0 na borda externa e o pico respeita o token."""
    tiles = tiles_of(files[f"{theme}/translucent/{rel}.svg"])
    assert len(tiles) == 8
    sh, r = tokens["shadow"], tokens["radius"]["window"]
    sigma = sh["blur"] / 2
    hint = {"left": sh["blur"] + sh["x"], "right": sh["blur"] - sh["x"], "top": sh["blur"] - sh["y"],
            "bottom": sh["blur"] + sh["y"]}
    need = {k: hint[k] + 2 * sigma for k in hint}  # 3 sigma alem da borda do retangulo da sombra
    assert tiles["topleft"][0] >= max(need["left"], hint["left"] + r)
    assert tiles["topleft"][1] >= max(need["top"], hint["top"] + r)
    assert tiles["bottomright"][0] >= max(need["right"], hint["right"] + r)
    assert tiles["bottomright"][1] >= max(need["bottom"], hint["bottom"] + r)
    for name, (w, h, rows) in tiles.items():
        flat = [v for row in rows for v in row]
        assert max(flat) <= round(sh["opacity"] * 255), name
        # Bordas externas do conjunto: sem degrau (alpha 0).
        if "top" in name:
            assert max(rows[0]) == 0, name
        if "bottom" in name:
            assert max(rows[-1]) == 0, name
        if "left" in name:
            assert max(row[0] for row in rows) == 0, name
        if "right" in name:
            assert max(row[-1] for row in rows) == 0, name


@pytest.mark.parametrize("theme", ["danos-glass-dark", "danos-glass-light"])
def test_sombra_montada_e_continua_e_sem_triangulo_nos_cantos(tokens, files, theme):
    """Monta os 9 tiles e confere cada pixel contra o desfoque gaussiano continuo recortado pela janela.

    Pega: degrau entre tiles, corte duro na borda externa e o triangulo sem sombra fora do arco de 12 px.
    """
    fw, fh = 300, 200
    tiles = tiles_of(files[f"{theme}/translucent/widgets/background.svg"])
    width, height, raw, (wx, wy, _w, _h) = expected_shadow(tokens, fw, fh)
    grid = assemble_nine(tiles, width, height)
    check_against_model(tokens, grid, fw, fh)
    # Triangulo: um pixel logo fora do arco, dentro do quadrado do canto, tem sombra.
    for cx, cy in ((wx + 1, wy + 1), (wx + fw - 2, wy + 1), (wx + 1, wy + fh - 2), (wx + fw - 2, wy + fh - 2)):
        assert grid[cy][cx] >= 5, (cx, cy, grid[cy][cx])
    # Sem degrau: pixels vizinhos fora da janela variam no maximo o declive do gaussiano (~2/255 por px).
    r = tokens["radius"]["window"]
    for y in range(height - 1):
        for x in range(width - 1):
            if all(sdf_rounded_rect(x + dx + 0.5, y + dy + 0.5, wx, wy, fw, fh, r) > 1.5
                   for dx in (0, 1) for dy in (0, 1)):
                assert abs(grid[y][x] - grid[y][x + 1]) <= 3, (x, y)
                assert abs(grid[y][x] - grid[y + 1][x]) <= 3, (x, y)


def test_png_dos_tiles_e_deterministico(tokens):
    a = gen.theme_files(tokens)["danos-glass-dark/translucent/dialogs/background.svg"]
    b = gen.theme_files(tokens)["danos-glass-dark/translucent/dialogs/background.svg"]
    assert a == b
    # zlib nivel 0: blocos sem compressao, independentes da versao do zlib.
    png = base64.b64decode(re.search(r"base64,([A-Za-z0-9+/=]+)", a).group(1))
    idat = png[png.index(b"IDAT") + 4:]
    assert idat[0] == 0x78 and idat[1] == 0x01  # cabecalho zlib sem compressao


def rasterize(svg_text, tmp_path):
    """Rasteriza com rsvg-convert (CI) ou resvg (local). Devolve alpha como linhas, ou None se nao ha rasterizador."""
    svg = tmp_path / "montagem.svg"
    svg.write_text(svg_text, encoding="utf-8")
    png = tmp_path / "montagem.png"
    if shutil.which("rsvg-convert"):
        subprocess.run(["rsvg-convert", str(svg), "-o", str(png)], check=True)
        return decode_png(png.read_bytes())[2]
    try:
        import resvg_py
    except ImportError:
        return None
    return decode_png(bytes(resvg_py.svg_to_bytes(svg_path=str(svg))))[2]


@pytest.mark.parametrize("theme", ["danos-glass-dark", "danos-glass-light"])
def test_sombra_rasterizada_continua_e_sem_triangulo(tokens, tmp_path, theme):
    """Rasteriza o SVG montado (rsvg-convert no CI) e confere pixel a pixel contra o modelo."""
    fw, fh = 300, 200
    grid = rasterize(gen.render_shadow_montage(tokens, theme, fw, fh, labeled=False), tmp_path)
    if grid is None:
        if os.environ.get("DANOS_REQUIRE_RASTER"):
            pytest.fail("sem rsvg-convert nem resvg: o teste de raster e obrigatorio no CI")
        pytest.skip("sem rasterizador de SVG nesta maquina")
    pad = 24
    check_against_model(tokens, grid, fw, fh, offset=(pad, pad), tol=3.0)


def test_nenhum_hex_fora_dos_tokens(tokens, files):
    allowed = set()
    for entry in tokens["color"].values():
        allowed.update(v["hex"].upper() for v in entry.values())
    allowed.add(tokens["shadow"]["color"].upper())
    for path, content in files.items():
        if path.endswith(".svg"):
            for found in HEX_RE.findall(content):
                assert found.upper() in allowed, (path, found)


def test_surface_glass_tem_o_hex_do_surface_base(tokens):
    for mode in gen.MODES:
        assert tokens["color"]["surface-glass"][mode]["hex"] == tokens["color"]["surface-base"][mode]["hex"]


def test_previa_rotulada_e_sem_captura_real(tokens):
    previews = gen.preview_files(tokens)
    expected = [f"previa-{t}.svg" for t in gen.THEMES] + [f"previa-sombra-{t}.svg" for t in gen.THEMES if "glass" in t]
    assert sorted(previews) == sorted(expected)
    label = "PR\u00c9VIA RENDERIZADA, N\u00c3O \u00c9 CAPTURA REAL"
    assert gen.PREVIEW_LABEL == label
    for name, content in previews.items():
        ET.fromstring(content)
        assert label in content, name


def test_tokens_invalidos_sao_recusados(tmp_path, tokens):
    broken = copy.deepcopy(tokens)
    del broken["shadow"]
    path = tmp_path / "tokens.json"
    path.write_text(json.dumps(broken), encoding="utf-8")
    with pytest.raises(gen.TokenError):
        gen.load_theme_tokens(path)


def test_token_de_borda_ausente_e_recusado(tmp_path, tokens):
    broken = copy.deepcopy(tokens)
    del broken["color"]["border-subtle"]["light"]["opacity"]
    path = tmp_path / "tokens.json"
    path.write_text(json.dumps(broken), encoding="utf-8")
    with pytest.raises(gen.TokenError):
        gen.load_theme_tokens(path)
