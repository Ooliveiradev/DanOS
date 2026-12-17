# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Testes do gerador de esquemas de cores (RF10, RF11). Rode: pytest tests/colorscheme"""

import configparser
import copy
import importlib.util
import json
import re
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent.parent
SPEC = importlib.util.spec_from_file_location("gen_colorscheme", ROOT / "tools" / "gen-colorscheme.py")
gen = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(gen)

TOKENS_PATH = ROOT / "design" / "tokens.json"
EXPECTED_SECTIONS = {
    "ColorEffects:Disabled",
    "ColorEffects:Inactive",
    "Colors:Button",
    "Colors:Complementary",
    "Colors:Header",
    "Colors:Header][Inactive",
    "Colors:Selection",
    "Colors:Tooltip",
    "Colors:View",
    "Colors:Window",
    "General",
    "KDE",
    "WM",
}


@pytest.fixture(scope="module")
def tokens():
    return gen.load_tokens(TOKENS_PATH)


def parse(text):
    """Le o .colors como INI, preservando a caixa das chaves."""
    cp = configparser.RawConfigParser(strict=True)
    cp.optionxform = str
    cp.read_string(text)
    return cp


def rgb_triplet(hex_value):
    return ",".join(str(c) for c in gen.rgb(hex_value))


@pytest.mark.parametrize("mode", gen.MODES)
def test_tem_todas_as_secoes_do_kde(tokens, mode):
    sections = {name for name, _ in gen.build_scheme(tokens, mode)}
    assert sections == EXPECTED_SECTIONS


@pytest.mark.parametrize("mode", gen.MODES)
def test_saida_e_ini_valido_com_trios_decimais(tokens, mode):
    cp = parse(gen.render(tokens, mode))
    trio = re.compile(r"^\d{1,3},\d{1,3},\d{1,3}$")
    for section in cp.sections():
        if section.startswith("Colors:"):
            for key, value in cp[section].items():
                assert trio.match(value), f"{section}/{key}={value}"
                assert all(0 <= int(c) <= 255 for c in value.split(","))


@pytest.mark.parametrize("mode", gen.MODES)
def test_mapeamento_token_para_papel(tokens, mode):
    cp = parse(gen.render(tokens, mode))

    def color(name):
        return rgb_triplet(tokens["color"][name][mode]["hex"])

    for section in ("Colors:Window", "Colors:View"):
        assert cp[section]["BackgroundNormal"] == color("surface-base")
    for section in ("Colors:Button", "Colors:Tooltip"):
        assert cp[section]["BackgroundNormal"] == color("surface-raised")
    for section in ("Colors:Window", "Colors:View", "Colors:Button", "Colors:Tooltip"):
        assert cp[section]["ForegroundNormal"] == color("text-primary")
        assert cp[section]["ForegroundInactive"] == color("text-secondary")
        assert cp[section]["ForegroundPositive"] == color("success")
        assert cp[section]["ForegroundNeutral"] == color("warning")
        assert cp[section]["ForegroundNegative"] == color("danger")
    for section in cp.sections():
        if section.startswith("Colors:") and section != "Colors:Complementary":
            assert cp[section]["DecorationFocus"] == color("accent")
    assert cp["Colors:Selection"]["BackgroundNormal"] == color("accent")
    assert cp["Colors:Selection"]["ForegroundNormal"] == color("on-accent")


def test_complementary_usa_o_modo_oposto_escuro(tokens):
    light = parse(gen.render(tokens, "light"))
    dark_base = rgb_triplet(tokens["color"]["surface-base"]["dark"]["hex"])
    assert light["Colors:Complementary"]["BackgroundNormal"] == dark_base


@pytest.mark.parametrize("mode", gen.MODES)
def test_identidade_do_esquema(tokens, mode):
    general = parse(gen.render(tokens, mode))["General"]
    assert general["ColorScheme"] == gen.SCHEMES[mode]
    assert general["Name"] == gen.SCHEMES[mode]


def test_gerar_duas_vezes_produz_arquivos_identicos(tokens):
    assert gen.generate(tokens) == gen.generate(copy.deepcopy(tokens))
    reloaded = gen.load_tokens(TOKENS_PATH)
    assert gen.generate(tokens) == gen.generate(reloaded)


def test_cli_escreve_arquivos_identicos_em_duas_execucoes(tmp_path):
    out_a, out_b = tmp_path / "a", tmp_path / "b"
    assert gen.main(["--out", str(out_a)]) == 0
    assert gen.main(["--out", str(out_b)]) == 0
    for name in ("DanOSDark.colors", "DanOSLight.colors"):
        data = (out_a / name).read_bytes()
        assert data == (out_b / name).read_bytes()
        assert b"\r" not in data
        assert data.endswith(b"\n") and not data.endswith(b"\n\n")


def test_check_detecta_ausencia_e_divergencia(tmp_path):
    assert gen.main(["--check", "--out", str(tmp_path)]) == 1
    assert gen.main(["--out", str(tmp_path)]) == 0
    assert gen.main(["--check", "--out", str(tmp_path)]) == 0
    (tmp_path / "DanOSDark.colors").write_text("alterado\n", encoding="utf-8")
    assert gen.main(["--check", "--out", str(tmp_path)]) == 1


def test_esquemas_instalados_estao_em_dia():
    assert gen.main(["--check"]) == 0


def test_tokens_batem_com_o_documento_de_design(tokens):
    doc = (ROOT / "docs" / "05-design-visual.md").read_text(encoding="utf-8")
    assert "design/tokens.json" in doc
    for name in ("surface-base", "surface-raised", "text-primary", "text-secondary", "accent"):
        for mode in gen.MODES:
            assert tokens["color"][name][mode]["hex"].upper() in doc.upper(), f"{name}/{mode}"
    for mode, expected in (("dark", "#4CC38A"), ("light", "#1E8F5C")):
        assert tokens["color"]["success"][mode]["hex"] == expected


def test_accent_padrao_e_a_variante_azul(tokens):
    assert tokens["color"]["accent"] == tokens["accent-variants"]["blue"]


@pytest.mark.parametrize("mode", gen.MODES)
def test_texto_sobre_superficies_passa_em_aa(tokens, mode):
    c = tokens["color"]
    for text in ("text-primary", "text-secondary", "link", "link-visited"):
        for surface in ("surface-base", "surface-raised"):
            ratio = gen.contrast_ratio(c[text][mode]["hex"], c[surface][mode]["hex"])
            assert ratio >= 4.5, f"{mode}: {text} sobre {surface} = {ratio:.2f}"


@pytest.mark.parametrize("mode", gen.MODES)
def test_texto_sobre_destaque_passa_em_aa(tokens, mode):
    on_accent = tokens["color"]["on-accent"][mode]["hex"]
    for name, variant in tokens["accent-variants"].items():
        ratio = gen.contrast_ratio(on_accent, variant[mode]["hex"])
        assert ratio >= 4.5, f"{mode}: on-accent sobre {name} = {ratio:.2f}"


@pytest.mark.parametrize("mode", gen.MODES)
def test_cores_de_estado_tem_contraste_de_componente(tokens, mode):
    """Estados sao usados em icones e realces (minimo de 3:1 da WCAG 1.4.11)."""
    c = tokens["color"]
    for state in ("success", "warning", "danger", "accent"):
        ratio = gen.contrast_ratio(c[state][mode]["hex"], c["surface-base"][mode]["hex"])
        assert ratio >= 3.0, f"{mode}: {state} sobre surface-base = {ratio:.2f}"


@pytest.mark.parametrize(
    ("campo", "valor", "trecho"),
    [
        ("hex", "azul", "#RRGGBB"),
        ("hex", "#12345", "#RRGGBB"),
        ("opacity", 1.5, "opacity"),
        ("opacity", True, "opacity"),
    ],
)
def test_validacao_rejeita_valores_invalidos(tokens, campo, valor, trecho):
    bad = copy.deepcopy(tokens)
    bad["color"]["accent"]["dark"][campo] = valor
    with pytest.raises(gen.TokenError, match=trecho):
        gen.validate(bad)


def test_validacao_rejeita_token_ausente_e_modo_ausente(tokens):
    bad = copy.deepcopy(tokens)
    del bad["color"]["danger"]
    with pytest.raises(gen.TokenError, match="danger"):
        gen.validate(bad)
    bad = copy.deepcopy(tokens)
    del bad["color"]["text-primary"]["light"]
    with pytest.raises(gen.TokenError, match="light"):
        gen.validate(bad)


def test_validacao_rejeita_token_que_nao_e_objeto(tokens):
    bad = copy.deepcopy(tokens)
    bad["color"]["danger"] = "#F06A6A"
    with pytest.raises(gen.TokenError, match="danger"):
        gen.validate(bad)


def test_cli_informa_erro_em_pt_br_para_json_quebrado(tmp_path, capsys):
    broken = tmp_path / "tokens.json"
    broken.write_text("{", encoding="utf-8")
    assert gen.main(["--tokens", str(broken), "--out", str(tmp_path)]) == 2
    assert "JSON invalido" in capsys.readouterr().err
    assert gen.main(["--tokens", str(tmp_path / "nao-existe.json")]) == 2


def test_tokens_json_e_json_valido_e_tem_estrutura_de_forma():
    data = json.loads(TOKENS_PATH.read_text(encoding="utf-8"))
    assert data["radius"] == {"window": 12, "control": 8}
    assert data["spacing"]["base"] == 4
    assert set(data["accent-variants"]) == {"blue", "violet", "pink", "green", "orange"}
