#!/usr/bin/env python3
"""SBOM em SPDX 2.3 (JSON) e relatorio de licencas da ISO do DanOS (#67, RNF08).

Usa so a biblioteca padrao do Python 3.11+ (nada de syft nem de pacote novo na ISO: roda no runner).

  scripts/gen-sbom.py gerar --rootfs DIR --iso ARQUIVO.iso --versao V --saida-sbom ARQ.json --saida-licencas ARQ.md
                      [--repo DIR] [--criado AAAA-MM-DDTHH:MM:SSZ]
  scripts/gen-sbom.py verificar ARQ.json [--sha256 HEX] [--esperado-pacotes N]

`gerar` le o rootfs da ISO (var/lib/dpkg/status e usr/share/doc/<pacote>/copyright; o runner extrai os dois do squashfs
da ISO final) e os arquivos proprios do DanOS (git ls-files, com a licenca do REUSE.toml). A licenca de cada pacote vem
do arquivo copyright no formato DEP-5; sem formato legivel ou com nome de licenca desconhecido o valor e NOASSERTION.
Nunca se inventa licenca. `verificar` reprova SBOM ausente, vazio, invalido ou com contagem diferente da esperada.
"""
import argparse
import datetime
import hashlib
import json
import os
import re
import subprocess
import sys
import tomllib
import urllib.parse

VERSAO_FERRAMENTA = "1.0"
NOASSERTION = "NOASSERTION"
RAIZ_DOC = "SPDXRef-DOCUMENT"
ID_ISO = "SPDXRef-DanOS-ISO"
ID_FONTES = "SPDXRef-DanOS-Fontes"
RE_SPDXID = re.compile(r"^SPDXRef-[A-Za-z0-9.\-]+$")
RE_EXPR = re.compile(r"^[A-Za-z0-9.+\-() ]+$")

# Nome de licenca do DEP-5 (sem diferenciar maiusculas) para o identificador SPDX. O que nao estiver aqui
# (inclusive "public-domain", "X with exception" e nomes locais) vira NOASSERTION.
_DEP5 = {
    "expat": "MIT", "mit": "MIT", "x11": "X11", "isc": "ISC", "zlib": "Zlib", "bsl-1.0": "BSL-1.0", "boost": "BSL-1.0",
    "gpl-1": "GPL-1.0-only", "gpl-1+": "GPL-1.0-or-later", "gpl-2": "GPL-2.0-only", "gpl-2+": "GPL-2.0-or-later",
    "gpl-3": "GPL-3.0-only", "gpl-3+": "GPL-3.0-or-later",
    "lgpl-2": "LGPL-2.0-only", "lgpl-2+": "LGPL-2.0-or-later", "lgpl-2.1": "LGPL-2.1-only",
    "lgpl-2.1+": "LGPL-2.1-or-later", "lgpl-3": "LGPL-3.0-only", "lgpl-3+": "LGPL-3.0-or-later",
    "agpl-3": "AGPL-3.0-only", "agpl-3+": "AGPL-3.0-or-later",
    "gfdl-1.2": "GFDL-1.2-only", "gfdl-1.2+": "GFDL-1.2-or-later", "gfdl-1.3": "GFDL-1.3-only",
    "gfdl-1.3+": "GFDL-1.3-or-later",
    "apache-2.0": "Apache-2.0", "apache-2": "Apache-2.0", "mpl-1.1": "MPL-1.1", "mpl-2.0": "MPL-2.0",
    "bsd-2-clause": "BSD-2-Clause", "bsd-3-clause": "BSD-3-Clause", "bsd-4-clause": "BSD-4-Clause",
    "cc0-1.0": "CC0-1.0", "cc-by-3.0": "CC-BY-3.0", "cc-by-4.0": "CC-BY-4.0", "cc-by-sa-3.0": "CC-BY-SA-3.0",
    "cc-by-sa-4.0": "CC-BY-SA-4.0", "ofl-1.1": "OFL-1.1", "unlicense": "Unlicense", "artistic-2.0": "Artistic-2.0",
    "fsfap": "FSFAP",
    "python-2.0": "Python-2.0", "openssl": "OpenSSL", "unicode-dfs-2016": "Unicode-DFS-2016",
    "gpl-2.0-only": "GPL-2.0-only", "gpl-2.0-or-later": "GPL-2.0-or-later", "gpl-3.0-only": "GPL-3.0-only",
    "gpl-3.0-or-later": "GPL-3.0-or-later", "lgpl-2.1-only": "LGPL-2.1-only", "lgpl-2.1-or-later": "LGPL-2.1-or-later",
    "lgpl-3.0-only": "LGPL-3.0-only", "lgpl-3.0-or-later": "LGPL-3.0-or-later", "agpl-3.0-only": "AGPL-3.0-only",
    "agpl-3.0-or-later": "AGPL-3.0-or-later", "lgpl-2.0-only": "LGPL-2.0-only", "lgpl-2.0-or-later": "LGPL-2.0-or-later",
}


class Erro(Exception):
    """Falha esperada: vira mensagem em pt-BR e codigo de saida 1."""


# ---------------------------------------------------------------------------------------------------------------------
# dpkg
# ---------------------------------------------------------------------------------------------------------------------
def paragrafos(texto):
    """Divide um arquivo no formato deb822 em paragrafos de campos (primeira linha de cada campo)."""
    for bloco in re.split(r"\n[ \t]*\n", texto.replace("\r\n", "\n")):
        campos, ultimo = {}, None
        for linha in bloco.split("\n"):
            if not linha.strip() or linha.startswith("#"):
                continue
            if linha[0] in " \t":
                if ultimo is not None:
                    campos[ultimo + "\0corpo"] = campos.get(ultimo + "\0corpo", "") + linha.strip() + "\n"
                continue
            nome, sep, valor = linha.partition(":")
            if not sep:
                continue
            ultimo = nome.strip().lower()
            campos[ultimo] = valor.strip()
        if campos:
            yield campos


def pacotes_instalados(rootfs):
    """Pacotes com estado `install ok installed` do dpkg do rootfs, ordenados por nome e arquitetura."""
    status = resolver(rootfs, "/var/lib/dpkg/status")
    if not status:
        raise Erro(f"sem var/lib/dpkg/status em {rootfs}: nao e um rootfs")
    with open(status, encoding="utf-8", errors="replace") as f:
        texto = f.read()
    saida = []
    for p in paragrafos(texto):
        if p.get("status", "").split()[-1:] != ["installed"] or "package" not in p or "version" not in p:
            continue
        saida.append(p)
    saida.sort(key=lambda p: (p["package"], p.get("architecture", "")))
    return saida


def resolver(rootfs, caminho):
    """Resolve `caminho` (absoluto dentro do rootfs) seguindo links simbolicos sem sair do rootfs; None se nao existir."""
    raiz = os.path.realpath(rootfs)
    pendentes = [c for c in caminho.split("/") if c]
    atual = []
    saltos = 0
    while pendentes:
        c = pendentes.pop(0)
        if c == ".":
            continue
        if c == "..":
            if atual:
                atual.pop()
            continue
        alvo = os.path.join(raiz, *atual, c)
        if os.path.islink(alvo):
            saltos += 1
            if saltos > 40:
                return None
            destino = os.readlink(alvo)
            if destino.startswith("/"):
                atual = []
            pendentes = [x for x in destino.split("/") if x] + pendentes
            continue
        atual.append(c)
    final = os.path.join(raiz, *atual)
    return final if os.path.isfile(final) else None


# ---------------------------------------------------------------------------------------------------------------------
# copyright (DEP-5)
# ---------------------------------------------------------------------------------------------------------------------
def licenca_dep5(nome_bruto):
    """Converte o valor de `License:` (primeira linha) em expressao SPDX, ou None se algo for desconhecido."""
    partes = nome_bruto.split()
    if not partes:
        return None
    saida = []
    esperando_nome = True
    for t in partes:
        if esperando_nome:
            spdx = _DEP5.get(t.lower())
            if spdx is None:
                return None
            saida.append(spdx)
            esperando_nome = False
        else:
            op = t.lower()
            if op not in ("and", "or"):
                return None
            saida.append(op.upper())
            esperando_nome = True
    if esperando_nome:
        return None
    return " ".join(saida)


def analisar_copyright(texto):
    """Retorna (expressao SPDX ou NOASSERTION, nomes brutos de licenca encontrados, motivo)."""
    blocos = list(paragrafos(texto))
    if not blocos or not any(m in blocos[0].get("format", "").lower() for m in ("copyright-format", "dep5")):
        return NOASSERTION, [], "copyright fora do formato DEP-5"
    brutos, expressoes, desconhecidos = [], [], False
    for i, b in enumerate(blocos):
        # Paragrafos sem `Files` so definem o texto da licenca; o cabecalho (i == 0) pode declarar a licenca geral.
        if "license" not in b or ("files" not in b and i != 0):
            continue
        nome = b["license"]
        brutos.append(nome)
        expr = licenca_dep5(nome)
        if expr is None:
            desconhecidos = True
        elif expr not in expressoes:
            expressoes.append(expr)
    if not brutos:
        return NOASSERTION, [], "DEP-5 sem campo License"
    if desconhecidos:
        return NOASSERTION, sorted(set(brutos)), "nome de licenca sem identificador SPDX conhecido"
    expressoes.sort()
    if len(expressoes) == 1:
        return expressoes[0], sorted(set(brutos)), "DEP-5"
    return " AND ".join(f"({e})" if " OR " in e else e for e in expressoes), sorted(set(brutos)), "DEP-5"


# ---------------------------------------------------------------------------------------------------------------------
# REUSE.toml
# ---------------------------------------------------------------------------------------------------------------------
def glob_reuse(padrao):
    """Glob do REUSE.toml: `**` cobre qualquer coisa, inclusive `/`; `*` nao atravessa `/`."""
    re_s, i = "", 0
    while i < len(padrao):
        if padrao.startswith("**/", i):
            re_s += "(?:.*/)?"
            i += 3
        elif padrao.startswith("**", i):
            re_s += ".*"
            i += 2
        elif padrao[i] == "*":
            re_s += "[^/]*"
            i += 1
        elif padrao[i] == "?":
            re_s += "[^/]"
            i += 1
        else:
            re_s += re.escape(padrao[i])
            i += 1
    return re.compile("^" + re_s + "$")


def carregar_reuse(repo):
    arq = os.path.join(repo, "REUSE.toml")
    if not os.path.isfile(arq):
        raise Erro(f"sem REUSE.toml em {repo}")
    with open(arq, "rb") as f:
        dados = tomllib.load(f)
    regras = []
    for a in dados.get("annotations", []):
        caminhos = a.get("path", [])
        caminhos = [caminhos] if isinstance(caminhos, str) else caminhos
        lic = a.get("SPDX-License-Identifier")
        lic = " AND ".join(lic) if isinstance(lic, list) else lic
        copia = a.get("SPDX-FileCopyrightText")
        copia = "\n".join(copia) if isinstance(copia, list) else copia
        regras.append(([glob_reuse(c) for c in caminhos], lic, copia))
    return regras


def info_reuse(regras, caminho):
    """Licenca e copyright do ultimo bloco do REUSE.toml que casa com o arquivo (o ultimo vence)."""
    achado = (None, None)
    for globs, lic, copia in regras:
        if any(g.match(caminho) for g in globs):
            achado = (lic, copia)
    return achado


def arquivos_do_repo(repo):
    try:
        if not os.path.exists(os.path.join(repo, ".git")):
            raise OSError("fora de um clone git")
        saida = subprocess.run(["git", "-C", repo, "ls-files", "-z"], check=True, capture_output=True).stdout
        return sorted(p for p in saida.decode("utf-8").split("\0") if p)
    except (OSError, subprocess.CalledProcessError):
        achados = []
        for dirpath, dirnames, nomes in os.walk(repo):
            dirnames[:] = [d for d in dirnames if d not in (".git", ".build")]
            achados += [os.path.relpath(os.path.join(dirpath, n), repo).replace(os.sep, "/") for n in nomes]
        return sorted(achados)


def hashes(caminho):
    s1, s256 = hashlib.sha1(), hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            s1.update(bloco)
            s256.update(bloco)
    return s1.hexdigest(), s256.hexdigest()


# ---------------------------------------------------------------------------------------------------------------------
# SPDX
# ---------------------------------------------------------------------------------------------------------------------
def id_pacote(nome, arq, usados):
    base = "SPDXRef-Package-" + re.sub(r"[^A-Za-z0-9.\-]", "-", f"{nome}-{arq}" if arq else nome)
    cand, n = base, 1
    while cand in usados:
        n += 1
        cand = f"{base}-{n}"
    usados.add(cand)
    return cand


def os_release(rootfs):
    dados = {}
    for rel in ("etc/os-release", "usr/lib/os-release"):
        arq = resolver(rootfs, "/" + rel)
        if arq:
            with open(arq, encoding="utf-8", errors="replace") as f:
                for linha in f:
                    k, sep, v = linha.strip().partition("=")
                    if sep:
                        dados[k] = v.strip('"')
            break
    return dados


def originador(maint):
    m = re.match(r"^(.*?)\s*<([^>]+)>\s*$", maint or "")
    if m and m.group(1):
        return f"Person: {m.group(1)} ({m.group(2)})"
    return None


def montar(rootfs, iso, versao, repo, criado):
    pkgs = pacotes_instalados(rootfs)
    if not pkgs:
        raise Erro("nenhum pacote instalado encontrado no rootfs")
    osr = os_release(rootfs)
    distro = osr.get("UBUNTU_CODENAME") or osr.get("VERSION_CODENAME") or ""
    iso_sha1, iso_sha256 = hashes(iso)
    nome_iso = os.path.basename(iso)
    usados = {RAIZ_DOC, ID_ISO, ID_FONTES}
    lista, linhas_lic, relacoes = [], [], []

    lista.append({
        "SPDXID": ID_ISO, "name": nome_iso, "versionInfo": versao, "downloadLocation": NOASSERTION,
        "filesAnalyzed": False, "licenseConcluded": NOASSERTION, "licenseDeclared": NOASSERTION,
        "copyrightText": NOASSERTION, "primaryPackagePurpose": "OPERATING-SYSTEM",
        "checksums": [{"algorithm": "SHA256", "checksumValue": iso_sha256},
                      {"algorithm": "SHA1", "checksumValue": iso_sha1}],
        "comment": "Imagem do DanOS. A licenca de cada componente esta nos pacotes contidos.",
    })
    relacoes.append({"spdxElementId": RAIZ_DOC, "relationshipType": "DESCRIBES", "relatedSpdxElement": ID_ISO})

    for p in pkgs:
        nome, arq = p["package"], p.get("architecture", "")
        rel = f"/usr/share/doc/{nome}/copyright"
        arq_cr = resolver(rootfs, rel)
        if arq_cr:
            with open(arq_cr, encoding="utf-8", errors="replace") as f:
                expr, brutos, motivo = analisar_copyright(f.read())
        else:
            expr, brutos, motivo = NOASSERTION, [], "arquivo copyright ausente na imagem"
        sid = id_pacote(nome, arq, usados)
        origem = p.get("source", "").split(" ")[0] or nome
        purl = f"pkg:deb/ubuntu/{urllib.parse.quote(nome)}@{urllib.parse.quote(p['version'], safe='~')}" + "?" + "&".join(
            x for x in (f"arch={arq}" if arq else "", f"distro={distro}" if distro else "") if x)
        entrada = {
            "SPDXID": sid, "name": nome, "versionInfo": p["version"], "downloadLocation": NOASSERTION,
            "filesAnalyzed": False, "licenseConcluded": NOASSERTION, "licenseDeclared": expr,
            "copyrightText": NOASSERTION, "sourceInfo": f"Pacote-fonte Debian: {origem}",
            "comment": f"Licenca: {motivo}" + (f"; nomes no copyright: {', '.join(brutos)}" if brutos else ""),
            "externalRefs": [{"referenceCategory": "PACKAGE-MANAGER", "referenceType": "purl",
                              "referenceLocator": purl}],
        }
        if arq:
            entrada["comment"] += f"; arquitetura: {arq}"
        if p.get("homepage"):
            entrada["homepage"] = p["homepage"]
        if originador(p.get("maintainer")):
            entrada["originator"] = originador(p["maintainer"])
        lista.append(entrada)
        relacoes.append({"spdxElementId": ID_ISO, "relationshipType": "CONTAINS", "relatedSpdxElement": sid})
        linhas_lic.append((nome, p["version"], arq, expr, ", ".join(brutos), motivo))

    regras = carregar_reuse(repo)
    lista.append({
        "SPDXID": ID_FONTES, "name": "danos", "versionInfo": versao, "downloadLocation":
        "git+https://github.com/Ooliveiradev/DanOS", "filesAnalyzed": True, "licenseConcluded": NOASSERTION,
        "licenseDeclared": "MIT", "copyrightText": NOASSERTION,
        "comment": "Arquivos proprios do DanOS; a licenca de cada um vem do REUSE.toml.",
    })
    fontes = lista[-1]
    relacoes.append({"spdxElementId": ID_ISO, "relationshipType": "GENERATED_FROM", "relatedSpdxElement": ID_FONTES})
    arquivos, sha1s, licencas_arq = [], [], set()
    for i, caminho in enumerate(arquivos_do_repo(repo), 1):
        real = os.path.join(repo, caminho)
        if not os.path.isfile(real):
            continue
        lic, copia = info_reuse(regras, caminho)
        sha1, sha256 = hashes(real)
        fid = f"SPDXRef-File-{i}"
        sha1s.append(sha1)
        licencas_arq.update(re.findall(r"[A-Za-z0-9.+\-]+", re.sub(r"\b(?:AND|OR|WITH)\b", " ", lic or "")))
        arquivos.append({
            "SPDXID": fid, "fileName": "./" + caminho,
            "checksums": [{"algorithm": "SHA1", "checksumValue": sha1}, {"algorithm": "SHA256", "checksumValue": sha256}],
            "licenseConcluded": NOASSERTION, "licenseInfoInFiles": [lic or NOASSERTION],
            "copyrightText": copia or NOASSERTION,
        })
        relacoes.append({"spdxElementId": ID_FONTES, "relationshipType": "CONTAINS", "relatedSpdxElement": fid})

    # SPDX 2.3, 7.9: com filesAnalyzed verdadeiro o pacote leva o codigo de verificacao (SHA-1 dos SHA-1 dos arquivos
    # em ordem) e as licencas encontradas nos arquivos; sem isso, CONTAINS para arquivos so e valido com filesAnalyzed.
    codigo = hashlib.sha1("".join(sorted(sha1s)).encode()).hexdigest()
    fontes["packageVerificationCode"] = {"packageVerificationCodeValue": codigo}
    fontes["licenseInfoFromFiles"] = sorted(licencas_arq) or [NOASSERTION]

    doc = {
        "spdxVersion": "SPDX-2.3", "dataLicense": "CC0-1.0", "SPDXID": RAIZ_DOC,
        "name": f"DanOS {versao}",
        "documentNamespace": f"https://github.com/Ooliveiradev/DanOS/spdx/{re.sub(r'[^A-Za-z0-9.-]', '-', versao)}-{iso_sha256[:16]}",
        "creationInfo": {"created": criado, "creators": [f"Tool: danos-gen-sbom-{VERSAO_FERRAMENTA}"]},
        "packages": lista, "files": arquivos, "relationships": relacoes,
    }
    return doc, linhas_lic


def esc(s):
    return s.replace("|", "\\|")


def relatorio_licencas(doc, linhas):
    resumo = {}
    for _, _, _, expr, _, _ in linhas:
        resumo[expr] = resumo.get(expr, 0) + 1
    sem = resumo.get(NOASSERTION, 0)
    out = [f"# Licencas dos pacotes da ISO ({doc['name']})", "",
           f"Pacotes Debian: {len(linhas)}. Sem licenca identificada (`{NOASSERTION}`): {sem}. "
           "`NOASSERTION` significa que o arquivo `copyright` do pacote nao permitiu determinar a licenca; "
           "nada foi presumido. Os nomes originais do `copyright` aparecem na coluna \"Nomes no copyright\".", "",
           "## Resumo por licenca", "", "| Licenca (SPDX) | Pacotes |", "|---|---|"]
    for expr, n in sorted(resumo.items(), key=lambda kv: (-kv[1], kv[0])):
        out.append(f"| `{expr}` | {n} |")
    out += ["", "## Por pacote", "", "| Pacote | Versao | Arq. | Licenca (SPDX) | Nomes no copyright | Origem da informacao |",
            "|---|---|---|---|---|---|"]
    for nome, ver, arq, expr, brutos, motivo in linhas:
        out.append(f"| `{esc(nome)}` | `{esc(ver)}` | {arq} | `{esc(expr)}` | {esc(brutos)} | {motivo} |")
    return "\n".join(out) + "\n"


# ---------------------------------------------------------------------------------------------------------------------
# Validacao (campos obrigatorios e tipos do esquema SPDX 2.3 JSON, mais as regras do DanOS)
# ---------------------------------------------------------------------------------------------------------------------
def validar(doc, sha256_iso=None, esperado_pacotes=None):
    """Lista de problemas (vazia se o SBOM e valido e nao esta vazio)."""
    erros = []

    def exige(obj, campo, tipo, onde):
        if not isinstance(obj, dict) or campo not in obj:
            erros.append(f"{onde}: falta `{campo}`")
            return False
        if not isinstance(obj[campo], tipo):
            erros.append(f"{onde}: `{campo}` com tipo inesperado")
            return False
        return True

    if not isinstance(doc, dict):
        return ["o SBOM nao e um objeto JSON"]
    if doc.get("spdxVersion") != "SPDX-2.3":
        erros.append("spdxVersion deve ser SPDX-2.3")
    if doc.get("dataLicense") != "CC0-1.0":
        erros.append("dataLicense deve ser CC0-1.0")
    if doc.get("SPDXID") != RAIZ_DOC:
        erros.append(f"SPDXID do documento deve ser {RAIZ_DOC}")
    exige(doc, "name", str, "documento")
    exige(doc, "documentNamespace", str, "documento")
    if exige(doc, "creationInfo", dict, "documento"):
        if exige(doc["creationInfo"], "created", str, "creationInfo") and not re.match(
                r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$", doc["creationInfo"]["created"]):
            erros.append("creationInfo.created fora do formato AAAA-MM-DDTHH:MM:SSZ")
        if exige(doc["creationInfo"], "creators", list, "creationInfo") and not doc["creationInfo"]["creators"]:
            erros.append("creationInfo.creators vazio")
    pacotes = doc.get("packages")
    if not isinstance(pacotes, list) or not pacotes:
        erros.append("SBOM sem pacotes (lista `packages` ausente ou vazia)")
        pacotes = []
    arquivos = doc.get("files", [])
    if not isinstance(arquivos, list):
        erros.append("`files` deve ser uma lista")
        arquivos = []
    ids = set()

    def registra(sid, onde):
        if not isinstance(sid, str) or not RE_SPDXID.match(sid):
            erros.append(f"{onde}: SPDXID invalido ({sid!r})")
        elif sid in ids:
            erros.append(f"{onde}: SPDXID repetido ({sid})")
        else:
            ids.add(sid)

    def licenca_ok(v, onde, campo):
        if not isinstance(v, str) or not v.strip() or (v != NOASSERTION and v != "NONE" and not RE_EXPR.match(v)):
            erros.append(f"{onde}: `{campo}` invalido ({v!r})")

    debs = 0
    iso_ok = False
    for p in pacotes:
        onde = f"pacote {p.get('name', '?') if isinstance(p, dict) else '?'}"
        if not isinstance(p, dict):
            erros.append("pacote que nao e objeto")
            continue
        registra(p.get("SPDXID"), onde)
        exige(p, "name", str, onde)
        exige(p, "downloadLocation", str, onde)
        for campo in ("licenseConcluded", "licenseDeclared"):
            if campo in p:
                licenca_ok(p[campo], onde, campo)
        for c in p.get("checksums", []):
            if not (isinstance(c, dict) and isinstance(c.get("algorithm"), str) and isinstance(c.get("checksumValue"), str)):
                erros.append(f"{onde}: checksum malformado")
        if p.get("SPDXID") == ID_ISO:
            vals = {c.get("algorithm"): c.get("checksumValue") for c in p.get("checksums", []) if isinstance(c, dict)}
            iso_ok = bool(re.match(r"^[0-9a-f]{64}$", vals.get("SHA256", "")))
            if not iso_ok:
                erros.append("o pacote da ISO nao tem checksum SHA256 valido")
            elif sha256_iso and vals["SHA256"] != sha256_iso.lower():
                erros.append("o SHA256 da ISO no SBOM difere do SHA256 informado")
        elif str(p.get("SPDXID", "")).startswith("SPDXRef-Package-"):
            debs += 1
            if "licenseDeclared" not in p:
                erros.append(f"{onde}: falta `licenseDeclared`")
    if not iso_ok and not any("SHA256 valido" in e for e in erros):
        erros.append("falta o pacote da ISO (hash SHA256)")
    if debs == 0:
        erros.append("SBOM sem nenhum pacote Debian")
    if esperado_pacotes is not None and debs != esperado_pacotes:
        erros.append(f"o SBOM lista {debs} pacotes Debian, mas o dpkg do rootfs tem {esperado_pacotes}")
    for a in arquivos:
        onde = f"arquivo {a.get('fileName', '?') if isinstance(a, dict) else '?'}"
        if not isinstance(a, dict):
            erros.append("arquivo que nao e objeto")
            continue
        registra(a.get("SPDXID"), onde)
        exige(a, "fileName", str, onde)
        if not any(isinstance(c, dict) and c.get("algorithm") == "SHA1" for c in a.get("checksums", [])):
            erros.append(f"{onde}: falta checksum SHA1")
    rels = doc.get("relationships", [])
    if not isinstance(rels, list):
        erros.append("`relationships` deve ser uma lista")
        rels = []
    sem_arquivos = {p.get("SPDXID") for p in pacotes if isinstance(p, dict) and p.get("filesAnalyzed") is False}
    ids_arquivos = {a.get("SPDXID") for a in arquivos if isinstance(a, dict)}
    for r in rels:
        if isinstance(r, dict) and r.get("relationshipType") == "CONTAINS" and r.get("spdxElementId") in sem_arquivos \
                and r.get("relatedSpdxElement") in ids_arquivos:
            erros.append(f"{r['spdxElementId']} tem filesAnalyzed falso mas contem arquivos (SPDX 2.3, 7.8)")
            break
    for r in rels:
        if not (isinstance(r, dict) and all(isinstance(r.get(k), str) for k in
                                            ("spdxElementId", "relationshipType", "relatedSpdxElement"))):
            erros.append("relacao malformada")
        elif r["spdxElementId"] not in ids | {RAIZ_DOC} or r["relatedSpdxElement"] not in ids | {RAIZ_DOC}:
            erros.append(f"relacao aponta para SPDXID inexistente ({r['spdxElementId']} -> {r['relatedSpdxElement']})")
    return erros


# ---------------------------------------------------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------------------------------------------------
def cmd_gerar(a):
    if not os.path.isfile(a.iso):
        raise Erro(f"ISO nao encontrada: {a.iso}")
    criado = a.criado or datetime.datetime.fromtimestamp(
        int(os.environ.get("SOURCE_DATE_EPOCH", datetime.datetime.now(datetime.timezone.utc).timestamp())),
        datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    doc, linhas = montar(a.rootfs, a.iso, a.versao, a.repo, criado)
    problemas = validar(doc)
    if problemas:
        raise Erro("o SBOM gerado e invalido:\n  " + "\n  ".join(problemas[:20]))
    with open(a.saida_sbom, "w", encoding="utf-8", newline="\n") as f:
        json.dump(doc, f, indent=2, ensure_ascii=False)
        f.write("\n")
    with open(a.saida_licencas, "w", encoding="utf-8", newline="\n") as f:
        f.write(relatorio_licencas(doc, linhas))
    sem = sum(1 for l in linhas if l[3] == NOASSERTION)
    print(f"SBOM: {len(linhas)} pacotes Debian ({sem} sem licenca identificada), {len(doc['files'])} arquivos do DanOS.")


def cmd_verificar(a):
    if not os.path.isfile(a.sbom) or os.path.getsize(a.sbom) == 0:
        raise Erro(f"SBOM ausente ou vazio: {a.sbom}")
    try:
        with open(a.sbom, encoding="utf-8") as f:
            doc = json.load(f)
    except ValueError as e:
        raise Erro(f"SBOM nao e JSON valido: {e}")
    problemas = validar(doc, a.sha256, a.esperado_pacotes)
    if problemas:
        raise Erro("SBOM reprovado:\n  " + "\n  ".join(problemas[:20]))
    n = sum(1 for p in doc["packages"] if p["SPDXID"].startswith("SPDXRef-Package-"))
    print(f"SBOM aprovado: SPDX 2.3, {n} pacotes Debian.")


def main(argv=None):
    ap = argparse.ArgumentParser(description="SBOM SPDX e relatorio de licencas da ISO do DanOS (#67).")
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("gerar")
    g.add_argument("--rootfs", required=True)
    g.add_argument("--iso", required=True)
    g.add_argument("--versao", required=True)
    g.add_argument("--repo", default=".")
    g.add_argument("--saida-sbom", required=True)
    g.add_argument("--saida-licencas", required=True)
    g.add_argument("--criado")
    g.set_defaults(fn=cmd_gerar)
    v = sub.add_parser("verificar")
    v.add_argument("sbom")
    v.add_argument("--sha256")
    v.add_argument("--esperado-pacotes", type=int)
    v.set_defaults(fn=cmd_verificar)
    args = ap.parse_args(argv)
    try:
        args.fn(args)
    except Erro as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
