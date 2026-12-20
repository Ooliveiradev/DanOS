# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
"""Testes dos Look and Feel org.danos.dark e org.danos.light (C4 #32, RF11) e do empacotamento
do danos-theme (#19). Nao precisam de Plasma: conferem metadata.json, contents/defaults, o
layout do painel, os arquivos de /etc/skel e o debian/. Rode: pytest tests/lookandfeel"""

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent.parent
THEME = ROOT / "packages" / "danos-theme"
LNF = THEME / "look-and-feel"
SKEL = ROOT / "iso" / "config" / "includes.chroot" / "etc" / "skel" / ".config"
TOKENS = json.loads((ROOT / "design" / "tokens.json").read_text(encoding="utf-8"))
LAYOUT = Path("contents") / "layouts" / "org.kde.plasma.desktop-layout.js"

MODES = {
    "dark": {"scheme": "DanOSDark", "icons": "breeze-dark", "style": "danos-glass-dark"},
    "light": {"scheme": "DanOSLight", "icons": "breeze", "style": "danos-glass-light"},
}
IDS = {mode: f"org.danos.{mode}" for mode in MODES}


def read_defaults(path: Path) -> dict:
    """Le um `defaults` do Look and Feel: `[arquivo][Grupo]` ou `[Grupo]`, chave=valor.
    Devolve {(arquivo, grupo): {chave: valor}}; arquivo e None nos grupos de um colchete so."""
    result: dict = {}
    current = None
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        header = re.fullmatch(r"\[([^\[\]]+)\](?:\[([^\[\]]+)\])?", line)
        if header:
            first, second = header.groups()
            current = (first, second) if second else (None, first)
            result.setdefault(current, {})
        elif "=" in line and current is not None:
            key, value = line.split("=", 1)
            result[current][key] = value
        else:
            pytest.fail(f"{path}:{number}: linha invalida: {raw!r}")
    return result


def read_ini(path: Path) -> dict:
    """INI simples do KDE (kdeglobals e outros): {grupo: {chave: valor}}."""
    result: dict = {}
    current = None
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        header = re.fullmatch(r"\[([^\[\]]+)\]", line)
        if header:
            current = header.group(1)
            result.setdefault(current, {})
        elif "=" in line and current is not None:
            key, value = line.split("=", 1)
            result[current][key] = value
    return result


@pytest.fixture(params=sorted(MODES))
def mode(request):
    return request.param


# ------------------------------------------------------------------- miniaturas

def png_size(path: Path) -> tuple:
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", path
    return int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")


def jpeg_size(path: Path) -> tuple:
    data = path.read_bytes()
    assert data[:2] == b"\xff\xd8", path
    i = 2
    while i < len(data):
        assert data[i] == 0xFF, path
        marker = data[i + 1]
        length = int.from_bytes(data[i + 2:i + 4], "big")
        if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
            return int.from_bytes(data[i + 7:i + 9], "big"), int.from_bytes(data[i + 5:i + 7], "big")
        i += 2 + length
    pytest.fail(f"{path}: sem cabecalho de tamanho")


def test_previews_follow_the_breeze_format(mode):
    """Sem contents/previews o seletor de Tema global mostra a miniatura do Breeze. Formato do
    Breeze (plasma-workspace 6.6.7): preview.png 600x337 e fullscreenpreview.jpg 1920x1080."""
    previews = LNF / IDS[mode] / "contents" / "previews"
    assert png_size(previews / "preview.png") == (600, 337)
    assert jpeg_size(previews / "fullscreenpreview.jpg") == (1920, 1080)


def test_previews_differ_between_dark_and_light():
    for name in ("preview.png", "fullscreenpreview.jpg"):
        dark = (LNF / IDS["dark"] / "contents" / "previews" / name).read_bytes()
        light = (LNF / IDS["light"] / "contents" / "previews" / name).read_bytes()
        assert dark != light


def test_previews_are_marked_provisional_until_issue_40():
    readme = (THEME / "README.md").read_text(encoding="utf-8")
    assert "previews" in readme and "provis" in readme and "#40" in readme
    assert "previews" in (ROOT / "THIRD-PARTY.md").read_text(encoding="utf-8")

# ---------------------------------------------------------------- metadata.json

def test_metadata_json(mode):
    path = LNF / IDS[mode] / "metadata.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    assert data["KPackageStructure"] == "Plasma/LookAndFeel"
    plugin = data["KPlugin"]
    # O plasma-apply-lookandfeel exige KPlugin.Id igual ao nome pedido (e a pasta).
    assert plugin["Id"] == IDS[mode] == path.parent.name
    assert plugin["License"] == "MIT"
    assert plugin["Name"].startswith("DanOS ")
    assert plugin["Name[en]"].startswith("DanOS ")
    assert plugin["Description"] and plugin["Description[en]"]
    assert re.fullmatch(r"\d+\.\d+\.\d+", plugin["Version"])
    assert plugin["Authors"] == [{"Name": "DanOS contributors"}]
    assert "ubuntu" not in path.read_text(encoding="utf-8").lower()


def test_metadata_version_matches_package():
    changelog = (THEME / "debian" / "changelog").read_text(encoding="utf-8")
    version = re.match(r"danos-theme \((\d+\.\d+\.\d+)-\d+\)", changelog).group(1)
    for mode_name in MODES:
        data = json.loads((LNF / IDS[mode_name] / "metadata.json").read_text(encoding="utf-8"))
        assert data["KPlugin"]["Version"] == version


# -------------------------------------------------------------- contents/defaults

def test_defaults_keys(mode):
    d = read_defaults(LNF / IDS[mode] / "contents" / "defaults")
    spec = MODES[mode]
    assert d[("kdeglobals", "General")]["ColorScheme"] == spec["scheme"]
    assert d[("kdeglobals", "Icons")]["Theme"] == spec["icons"]
    assert d[("kdeglobals", "KDE")]["widgetStyle"] == "Breeze"
    assert d[("plasmarc", "Theme")]["name"] == spec["style"]
    assert d[("kcminputrc", "Mouse")]["cursorTheme"] == "breeze_cursors"
    deco = d[("kwinrc", "org.kde.kdecoration2")]
    assert (deco["library"], deco["theme"]) == ("org.kde.breeze", "Breeze")
    assert d[("ksplashrc", "KSplash")]["Theme"] == "None"


def test_defaults_color_scheme_exists(mode):
    scheme = MODES[mode]["scheme"]
    colors = read_ini(THEME / "color-schemes" / f"{scheme}.colors")
    assert colors["General"]["ColorScheme"] == scheme


def test_defaults_plasma_style_is_glass_of_the_mode(mode):
    """O Look and Feel liga o vidro; o danos-appearance troca para o opaco (blur off)."""
    style = MODES[mode]["style"]
    meta = json.loads((THEME / style / "metadata.json").read_text(encoding="utf-8"))
    assert meta["KPlugin"]["Id"] == style
    assert style == f"danos-glass-{mode}"
    assert (THEME / style / "plasmarc").read_text(encoding="utf-8").count("enabled=true") == 1


# Chaves de contents/defaults do Look and Feel do Breeze (org.kde.breezedark.desktop, plasma-workspace
# 6.6.7, Ubuntu resolute). O DanOS so muda valores; nao ha chave que o Breeze nao tenha.
BREEZE_KEYS = {
    ("kdeglobals", "KDE"): {"widgetStyle"},
    ("kdeglobals", "General"): {"ColorScheme"},
    ("kdeglobals", "Icons"): {"Theme"},
    ("plasmarc", "Theme"): {"name"},
    (None, "Wallpaper"): {"Image"},
    ("kcminputrc", "Mouse"): {"cursorTheme"},
    ("kwinrc", "org.kde.kdecoration2"): {"library", "theme"},
    ("ksplashrc", "KSplash"): {"Theme"},
}


def test_defaults_has_no_key_that_breeze_lacks(mode):
    d = read_defaults(LNF / IDS[mode] / "contents" / "defaults")
    assert {group: set(keys) for group, keys in d.items()} == BREEZE_KEYS


def test_defaults_leave_fonts_to_the_system_default(mode):
    """Decisao do dono: fontes ficam como o padrao do sistema (pendencia, C6). Sem chave de fonte,
    o plasma-workspace nao liga o contorno de fontes e o Look and Feel nao mexe nelas."""
    text = (LNF / IDS[mode] / "contents" / "defaults").read_text(encoding="utf-8")
    assert not re.search(r"^\s*(font|menuFont|toolBarFont|fixed|smallestReadableFont|activeFont)\s*=", text, re.M)
    assert "[kdeglobals][WM]" not in text

def test_defaults_only_pending_item_names_the_base_distribution():
    """So o papel de parede atual (pendente da #38) cita o nome da base; o resto fica limpo."""
    for mode_name in MODES:
        text = (LNF / IDS[mode_name] / "contents" / "defaults").read_text(encoding="utf-8")
        hits = [line for line in text.splitlines() if "ubuntu" in line.lower()]
        assert hits == ["Image=Kubuntu"]


def test_dark_and_light_differ_only_where_expected():
    dark = read_defaults(LNF / IDS["dark"] / "contents" / "defaults")
    light = read_defaults(LNF / IDS["light"] / "contents" / "defaults")
    assert dark.keys() == light.keys()
    diffs = {(g, k) for g in dark for k in dark[g] if dark[g][k] != light[g].get(k)}
    assert diffs == {
        (("kdeglobals", "General"), "ColorScheme"),
        (("kdeglobals", "Icons"), "Theme"),
        (("plasmarc", "Theme"), "name"),
    }


# ----------------------------------------------------------------- layout do painel

def layout_text(mode_name: str) -> str:
    return (LNF / IDS[mode_name] / LAYOUT).read_text(encoding="utf-8")


def test_layout_is_the_same_in_both_packages():
    assert layout_text("dark") == layout_text("light")


def test_layout_default_panel(mode):
    js = layout_text(mode)
    assert re.search(r"painel\.floating = true;", js)
    assert re.search(r"painel\.opacity = 'translucent';", js)
    assert re.search(r"painel\.location = 'bottom';", js)
    height = int(re.search(r"painel\.height = (\d+);", js).group(1))
    assert height == TOKENS["panel"]["height"]
    # Ordem: icones no centro (entre espacadores), bandeja depois, a direita.
    order = re.findall(r"addWidget\('(org\.kde\.plasma\.[a-z]+)'\)", js)
    assert order == [
        "org.kde.plasma.panelspacer",
        "org.kde.plasma.kickoff",
        "org.kde.plasma.icontasks",
        "org.kde.plasma.panelspacer",
        "org.kde.plasma.systemtray",
        "org.kde.plasma.digitalclock",
    ]


def test_layout_launcher_icon_is_not_the_base_distribution_one(mode):
    js = layout_text(mode)
    assert "writeConfig('icon', 'start-here-kde-symbolic')" in js
    assert "start-here-kubuntu" not in js


@pytest.mark.skipif(shutil.which("node") is None, reason="node nao instalado")
def test_layout_syntax(mode):
    path = LNF / IDS[mode] / LAYOUT
    result = subprocess.run(["node", "--check", str(path)], capture_output=True, text=True)
    assert result.returncode == 0, result.stderr


# ------------------------------------------------------------------ /etc/skel

def test_skel_selects_the_dark_look_and_feel():
    kdeglobals = read_ini(SKEL / "kdeglobals")
    assert kdeglobals["KDE"]["LookAndFeelPackage"] == IDS["dark"]
    assert kdeglobals["KDE"]["DefaultDarkLookAndFeel"] == IDS["dark"]
    assert kdeglobals["KDE"]["DefaultLightLookAndFeel"] == IDS["light"]
    assert kdeglobals["KDE"]["AutomaticLookAndFeel"] == "false"
    assert kdeglobals["General"]["ColorScheme"] == "DanOSDark"
    assert kdeglobals["Icons"]["Theme"] == "breeze-dark"
    assert read_ini(SKEL / "plasmarc")["Theme"]["name"] == "danos-glass-dark"


def test_skel_kdedefaults_match_the_dark_defaults():
    d = read_defaults(LNF / IDS["dark"] / "contents" / "defaults")
    defaults_dir = SKEL / "kdedefaults"
    assert (defaults_dir / "package").read_bytes() == IDS["dark"].encode()
    kdeglobals = read_ini(defaults_dir / "kdeglobals")
    assert kdeglobals["General"] == d[("kdeglobals", "General")]
    assert kdeglobals["Icons"] == d[("kdeglobals", "Icons")]
    assert kdeglobals["KDE"] == d[("kdeglobals", "KDE")]
    assert "WM" not in kdeglobals
    assert read_ini(defaults_dir / "plasmarc")["Theme"] == d[("plasmarc", "Theme")]
    assert read_ini(defaults_dir / "kcminputrc")["Mouse"] == d[("kcminputrc", "Mouse")]
    kwinrc = read_ini(defaults_dir / "kwinrc")
    assert "TabBox" not in kwinrc
    deco = d[("kwinrc", "org.kde.kdecoration2")]
    assert {k: kwinrc["org.kde.kdecoration2"][k] for k in deco} == deco
    # O Plasma 6.6 grava Engine=KSplashQML ao aplicar um tema (nao ha como pedir "nenhuma" no Look and
    # Feel); para usuario novo, antes da primeira troca, a pasta traz Engine=none.
    splash = read_ini(defaults_dir / "ksplashrc")["KSplash"]
    assert splash == {"Engine": "none", "Theme": d[("ksplashrc", "KSplash")]["Theme"]}


def test_skel_keeps_the_glass_default():
    """Usuario novo inicia com o vidro ligado (kwinrc ja existente) e o tema do shell de vidro."""
    kwinrc = read_ini(SKEL / "kwinrc")
    assert kwinrc["Plugins"]["blurEnabled"] == "true"


# ----------------------------------------------------------------- debian/

def test_debian_install_sources_exist_and_cover_the_theme():
    lines = [l.split() for l in (THEME / "debian" / "install").read_text(encoding="utf-8").splitlines() if l.strip()]
    for source, destination in lines:
        assert (THEME / source).exists(), source
        assert destination.startswith("usr/share/")
    installed = {Path(source).name for source, _ in lines}
    assert {"danos-glass-dark", "danos-glass-light", "danos-solid-dark", "danos-solid-light",
            "org.danos.dark", "org.danos.light", "DanOSDark.colors", "DanOSLight.colors"} == installed
    # Nenhum Plasma Style ou Look and Feel fica de fora do pacote.
    on_disk = {p.name for p in THEME.glob("danos-*") if p.is_dir() and p.name != "debian"}
    on_disk |= {p.name for p in LNF.iterdir()}
    on_disk |= {p.name for p in (THEME / "color-schemes").glob("*.colors")}
    assert on_disk == installed


def test_debian_control():
    control = (THEME / "debian" / "control").read_text(encoding="utf-8")
    assert re.search(r"^Source: danos-theme$", control, re.M)
    assert re.search(r"^Package: danos-theme$", control, re.M)
    assert re.search(r"^Architecture: all$", control, re.M)
    assert "debhelper-compat (= 13)" in control
    depends = control.split("Depends:", 1)[1].split("Description:", 1)[0]
    for package in ("plasma-workspace", "breeze", "breeze-cursor-theme", "breeze-icon-theme"):
        assert re.search(rf"\b{re.escape(package)}\b", depends), package
    # Fontes ficam como o padrao do sistema (decisao do dono): o tema nao depende delas.
    assert "fonts-" not in control
    # O layout usa o menu e a barra de tarefas do plasma-desktop (kickoff e icontasks).
    recommends = control.split("Recommends:", 1)[1].split("Description:", 1)[0]
    assert re.search(r"\bplasma-desktop\b", recommends)


def test_debian_changelog_and_copyright():
    changelog = (THEME / "debian" / "changelog").read_text(encoding="utf-8")
    assert re.match(r"danos-theme \(0\.1\.0-1\) unstable; urgency=low\n", changelog)
    assert re.search(r"^ -- .+ <.+>  Sat, 19 Dec 2026 00:00:00 \+0000$", changelog, re.M)
    copyright_text = (THEME / "debian" / "copyright").read_text(encoding="utf-8")
    assert copyright_text.startswith("Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/")
    assert re.search(r"^License: Expat$", copyright_text, re.M)
    assert re.search(r"^License: LGPL-2\.0\+$", copyright_text, re.M)
