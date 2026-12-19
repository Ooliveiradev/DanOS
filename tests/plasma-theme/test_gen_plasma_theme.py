# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Testes do gerador dos temas do Plasma (RF10, RF12). Rode: pytest tests/plasma-theme"""

import copy
import importlib.util
import json
import re
import subprocess
import sys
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


@pytest.mark.parametrize("mode,opacity", [("dark", 0.6), ("light", 0.65)])
def test_opacidade_do_vidro_e_a_do_token_de_cada_modo(tokens, files, mode, opacity):
    """surface-glass: 60% no escuro e 65% no claro (docs/05-design-visual.md)."""
    glass = tokens["color"]["surface-glass"][mode]
    assert glass["opacity"] == opacity
    for rel in gen.ELEMENTS:
        painted = fills(files[f"danos-glass-{mode}/translucent/{rel}.svg"], glass["hex"])
        assert painted, rel
        assert all(float(el.get("opacity")) == opacity for el in painted), rel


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


@pytest.mark.parametrize("theme", ["danos-glass-dark", "danos-glass-light"])
def test_sombra_segue_os_tokens(tokens, files, theme):
    sh = tokens["shadow"]
    assert (sh["x"], sh["y"], sh["blur"], sh["opacity"], sh["color"]) == (0, 8, 24, 0.25, "#000000")
    content = files[f"{theme}/translucent/widgets/background.svg"]
    root = ET.fromstring(content)
    hints = {el.get("id"): float(el.get("height")) for el in root.iter() if el.get("id", "").startswith("shadow-hint")}
    assert hints["shadow-hint-top-margin"] == sh["blur"] - sh["y"]
    assert hints["shadow-hint-bottom-margin"] == sh["blur"] + sh["y"]
    assert hints["shadow-hint-left-margin"] == sh["blur"] == hints["shadow-hint-right-margin"]
    assert max(float(m) for m in re.findall(r'stop-opacity="([0-9.]+)"', content)) <= sh["opacity"]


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
    assert sorted(previews) == sorted(f"previa-{t}.svg" for t in gen.THEMES)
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
