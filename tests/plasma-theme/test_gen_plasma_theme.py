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


def test_check_passa_no_repositorio():
    result = run_check()
    assert result.returncode == 0, result.stderr


def test_check_falha_com_arquivo_alterado(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-glass" / "plasmarc").write_text("[BlurBehindEffect]\nenabled=false\n", encoding="utf-8")
    result = run_check(tmp_path)
    assert result.returncode == 1
    assert "danos-glass/plasmarc" in result.stderr


def test_check_falha_com_arquivo_a_mais(tmp_path, files):
    gen.write_files(tmp_path, files)
    (tmp_path / "danos-solid" / "sobra.svg").write_text("<svg/>", encoding="utf-8")
    assert run_check(tmp_path).returncode == 1


def test_saida_deterministica(tokens):
    assert gen.theme_files(tokens) == gen.theme_files(tokens)


def test_todos_os_svg_sao_xml_valido(files):
    svgs = [p for p in files if p.endswith(".svg")]
    assert len(svgs) == 16
    for path in svgs:
        assert ET.fromstring(files[path]).tag.endswith("svg"), path


@pytest.mark.parametrize("theme", gen.THEMES)
def test_metadata_id_igual_a_pasta(theme):
    meta = json.loads((THEME_DIR / theme / "metadata.json").read_text(encoding="utf-8"))
    assert meta["KPlugin"]["Id"] == theme
    assert meta["X-Plasma-API"]
    assert re.fullmatch(r"\d+\.\d+\.\d+", meta["KPlugin"]["Version"])


def test_versao_muda_quando_um_svg_muda(tokens):
    changed = copy.deepcopy(tokens)
    changed["radius"]["window"] = 10
    before = json.loads(gen.theme_files(tokens)["danos-glass/metadata.json"])["KPlugin"]["Version"]
    after = json.loads(gen.theme_files(changed)["danos-glass/metadata.json"])["KPlugin"]["Version"]
    assert before != after


def test_plasmarc_blur_por_tema(files):
    assert "[BlurBehindEffect]\nenabled=true\n" in files["danos-glass/plasmarc"]
    assert "[BlurBehindEffect]\nenabled=false\n" in files["danos-solid/plasmarc"]


@pytest.mark.parametrize("rel", gen.ELEMENTS)
def test_vidro_tem_quadro_sombra_mascara_e_margens(files, rel):
    ids = ids_of(files[f"danos-glass/translucent/{rel}.svg"])
    for name in NINE:
        assert name in ids and f"shadow-{name}" in ids and f"mask-{name}" in ids, name
    for side in gen.SIDES:
        assert f"hint-{side}-margin" in ids and f"shadow-hint-{side}-margin" in ids


@pytest.mark.parametrize("rel", gen.ELEMENTS)
def test_base_opaca_sem_sombra_nem_transparencia(files, rel):
    paths = [f"danos-glass/{rel}.svg", f"danos-solid/{rel}.svg", f"danos-solid/translucent/{rel}.svg"]
    for path in paths:
        content = files[path]
        ids = ids_of(content)
        assert all(n in ids for n in NINE), path
        assert not any(i.startswith(("shadow-", "mask-")) for i in ids), path
        # Unica opacidade permitida: a da borda (ColorScheme-Text, border-subtle).
        for el in ET.fromstring(content).iter():
            if el.get("opacity") is not None:
                assert el.get("class") == "ColorScheme-Text", path


def test_solid_translucent_igual_ao_base(files):
    for rel in gen.ELEMENTS:
        assert files[f"danos-solid/translucent/{rel}.svg"] == files[f"danos-solid/{rel}.svg"]


def test_opacidade_do_vidro_vem_dos_tokens(tokens, files):
    expected = max(tokens["color"]["surface-glass"][m]["opacity"] for m in gen.MODES)
    root = ET.fromstring(files["danos-glass/translucent/widgets/panel-background.svg"])
    fills = [el for el in root.iter() if el.get("class") == "ColorScheme-Background"]
    assert fills and all(float(el.get("opacity")) == expected for el in fills)


def test_raio_vem_dos_tokens(tokens):
    changed = copy.deepcopy(tokens)
    changed["radius"]["window"] = 16
    root = ET.fromstring(gen.theme_files(changed)["danos-solid/widgets/tooltip.svg"])
    corner = next(el for el in root.iter() if el.get("id") == "topleft")
    assert "A16,16" in "".join(p.get("d", "") for p in corner.iter())


def test_hints_do_painel_usam_panel_margin(tokens, files):
    root = ET.fromstring(files["danos-glass/widgets/panel-background.svg"])
    hint = next(el for el in root.iter() if el.get("id") == "hint-left-margin")
    assert float(hint.get("width")) == tokens["panel"]["margin"]


def test_sombra_segue_os_tokens(tokens, files):
    sh = tokens["shadow"]
    content = files["danos-glass/translucent/widgets/background.svg"]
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
    assert len(previews) == 4
    for name, content in previews.items():
        ET.fromstring(content)
        assert "PRÉVIA RENDERIZADA, NÃO É CAPTURA REAL" in content, name


def test_tokens_invalidos_sao_recusados(tmp_path, tokens):
    broken = copy.deepcopy(tokens)
    del broken["shadow"]
    path = tmp_path / "tokens.json"
    path.write_text(json.dumps(broken), encoding="utf-8")
    with pytest.raises(gen.TokenError):
        gen.load_theme_tokens(path)
