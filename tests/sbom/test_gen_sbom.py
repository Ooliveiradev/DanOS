"""Testes do scripts/gen-sbom.py (SBOM SPDX e relatorio de licencas, #67).

Rodam com `python3 -m pytest tests/sbom` ou `python3 -m unittest discover tests/sbom`, sobre um rootfs pequeno montado
em diretorio temporario. Reprovam se o SBOM nao for gerado, estiver vazio ou invalido.
"""
import contextlib
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SCRIPT = os.path.join(RAIZ, "scripts", "gen-sbom.py")
_spec = importlib.util.spec_from_file_location("gen_sbom", SCRIPT)
sbom = importlib.util.module_from_spec(_spec)
sys.modules["gen_sbom"] = sbom
_spec.loader.exec_module(sbom)

STATUS = """Package: coreutils
Status: install ok installed
Architecture: amd64
Version: 9.4-3ubuntu6
Source: coreutils (9.4-3ubuntu6)
Maintainer: Michael Stone <mstone@debian.org>
Homepage: https://www.gnu.org/software/coreutils/
Description: GNU core utilities
 Linhas de continuacao nao viram campos.

Package: libfoo1
Status: install ok installed
Architecture: amd64
Version: 1.0-1
Source: foo
Maintainer: Ubuntu Developers <ubuntu-devel-discuss@lists.ubuntu.com>

Package: semlicenca
Status: install ok installed
Architecture: all
Version: 2.0

Package: removido
Status: deinstall ok config-files
Architecture: amd64
Version: 3.0

Package: livre
Status: install ok installed
Architecture: all
Version: 4.0
"""

COPYRIGHT_DEP5 = """Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: coreutils

Files: *
Copyright: 2020 FSF
License: GPL-3+

Files: src/x.c
Copyright: 2020 Fulano
License: Expat

License: GPL-3+
 Texto da licenca. Este paragrafo so define o texto e nao conta como licenca.

License: Expat
 Texto.
"""

COPYRIGHT_OU = """Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/

Files: *
Copyright: x
License: GPL-2+ or MIT
"""

COPYRIGHT_DESCONHECIDA = """Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/

Files: *
Copyright: x
License: Licenca-Inventada-Local
"""

REUSE = """version = 1

[[annotations]]
path = "**"
precedence = "aggregate"
SPDX-FileCopyrightText = "2026 DanOS contributors"
SPDX-License-Identifier = "MIT"

[[annotations]]
path = "artwork/**"
precedence = "override"
SPDX-FileCopyrightText = "2026 DanOS contributors"
SPDX-License-Identifier = "CC-BY-SA-4.0"
"""


def escreve(caminho, texto):
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "w", encoding="utf-8", newline="\n") as f:
        f.write(texto)


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.tmp = self._tmp.name
        self.rootfs = os.path.join(self.tmp, "rootfs")
        self.repo = os.path.join(self.tmp, "repo")
        escreve(os.path.join(self.rootfs, "var/lib/dpkg/status"), STATUS)
        escreve(os.path.join(self.rootfs, "usr/lib/os-release"), 'ID=ubuntu\nUBUNTU_CODENAME=resolute\n')
        escreve(os.path.join(self.rootfs, "usr/share/doc/coreutils/copyright"), COPYRIGHT_DEP5)
        escreve(os.path.join(self.rootfs, "usr/share/doc/livre/copyright"), COPYRIGHT_OU)
        escreve(os.path.join(self.rootfs, "usr/share/doc/libfoo1/copyright"), COPYRIGHT_DESCONHECIDA)
        escreve(os.path.join(self.repo, "REUSE.toml"), REUSE)
        escreve(os.path.join(self.repo, "scripts/a.sh"), "echo a\n")
        escreve(os.path.join(self.repo, "artwork/logo.svg"), "<svg/>\n")
        self.iso = os.path.join(self.tmp, "danos-teste-amd64.iso")
        with open(self.iso, "wb") as f:
            f.write(b"iso de mentira")
        self.sbom = os.path.join(self.tmp, "sbom.spdx.json")
        self.lic = os.path.join(self.tmp, "licencas.md")

    def gerar(self, *extra):
        return self.main("gerar", "--rootfs", self.rootfs, "--iso", self.iso, "--versao", "teste", "--repo", self.repo,
                         "--saida-sbom", self.sbom, "--saida-licencas", self.lic, "--criado", "2026-01-01T00:00:00Z", *extra)

    def main(self, *args):
        err = io.StringIO()
        with contextlib.redirect_stderr(err), contextlib.redirect_stdout(io.StringIO()):
            codigo = sbom.main(list(args))
        return codigo, err.getvalue()

    def doc(self):
        with open(self.sbom, encoding="utf-8") as f:
            return json.load(f)

    def pacote(self, nome):
        return next(p for p in self.doc()["packages"] if p["name"] == nome)


class TestGerar(Base):
    def test_lista_todos_os_pacotes_instalados_e_so_eles(self):
        self.assertEqual(self.gerar()[0], 0)
        nomes = {p["name"] for p in self.doc()["packages"] if p["SPDXID"].startswith("SPDXRef-Package-")}
        self.assertEqual(nomes, {"coreutils", "libfoo1", "semlicenca", "livre"})

    def test_licenca_dep5_vira_expressao_spdx(self):
        self.gerar()
        self.assertEqual(self.pacote("coreutils")["licenseDeclared"], "GPL-3.0-or-later AND MIT")
        self.assertEqual(self.pacote("livre")["licenseDeclared"], "GPL-2.0-or-later OR MIT")

    def test_sem_copyright_ou_licenca_desconhecida_e_noassertion(self):
        self.gerar()
        self.assertEqual(self.pacote("semlicenca")["licenseDeclared"], "NOASSERTION")
        self.assertEqual(self.pacote("libfoo1")["licenseDeclared"], "NOASSERTION")
        self.assertIn("Licenca-Inventada-Local", self.pacote("libfoo1")["comment"])

    def test_copyright_que_nao_e_dep5_e_noassertion(self):
        escreve(os.path.join(self.rootfs, "usr/share/doc/livre/copyright"), "Licenca GPL, texto livre.\n")
        self.gerar()
        self.assertEqual(self.pacote("livre")["licenseDeclared"], "NOASSERTION")

    def test_copyright_por_link_simbolico_dentro_do_rootfs(self):
        os.remove(os.path.join(self.rootfs, "usr/share/doc/livre/copyright"))
        os.rmdir(os.path.join(self.rootfs, "usr/share/doc/livre"))
        try:
            os.symlink("/usr/share/doc/coreutils", os.path.join(self.rootfs, "usr/share/doc/livre"))
        except (OSError, NotImplementedError):
            self.skipTest("sem suporte a link simbolico")
        self.gerar()
        self.assertEqual(self.pacote("livre")["licenseDeclared"], "GPL-3.0-or-later AND MIT")

    def test_link_simbolico_nao_sai_do_rootfs(self):
        fora = os.path.join(self.tmp, "fora")
        escreve(os.path.join(fora, "copyright"), COPYRIGHT_OU)
        os.remove(os.path.join(self.rootfs, "usr/share/doc/livre/copyright"))
        os.rmdir(os.path.join(self.rootfs, "usr/share/doc/livre"))
        try:
            os.symlink("../../../../fora", os.path.join(self.rootfs, "usr/share/doc/livre"))
        except (OSError, NotImplementedError):
            self.skipTest("sem suporte a link simbolico")
        self.gerar()
        self.assertEqual(self.pacote("livre")["licenseDeclared"], "NOASSERTION")

    def test_purl_codifica_epoca_e_mais(self):
        escreve(os.path.join(self.rootfs, "var/lib/dpkg/status"),
                "Package: libstdc++6\nStatus: install ok installed\nArchitecture: amd64\nVersion: 1:14.2+r1~a\n")
        self.gerar()
        self.assertEqual(self.pacote("libstdc++6")["externalRefs"][0]["referenceLocator"],
                         "pkg:deb/ubuntu/libstdc%2B%2B6@1%3A14.2%2Br1~a?arch=amd64&distro=resolute")

    def test_hash_da_iso_e_origem(self):
        self.gerar()
        iso = self.pacote("danos-teste-amd64.iso")
        sha = {c["algorithm"]: c["checksumValue"] for c in iso["checksums"]}
        import hashlib
        self.assertEqual(sha["SHA256"], hashlib.sha256(b"iso de mentira").hexdigest())
        cu = self.pacote("coreutils")
        self.assertEqual(cu["originator"], "Person: Michael Stone (mstone@debian.org)")
        self.assertEqual(cu["externalRefs"][0]["referenceLocator"],
                         "pkg:deb/ubuntu/coreutils@9.4-3ubuntu6?arch=amd64&distro=resolute")
        self.assertIn("Pacote-fonte Debian: foo", self.pacote("libfoo1")["sourceInfo"])

    def test_arquivos_do_danos_com_licenca_do_reuse_toml(self):
        self.gerar()
        por_nome = {a["fileName"]: a for a in self.doc()["files"]}
        self.assertEqual(por_nome["./scripts/a.sh"]["licenseInfoInFiles"], ["MIT"])
        self.assertEqual(por_nome["./artwork/logo.svg"]["licenseInfoInFiles"], ["CC-BY-SA-4.0"])
        self.assertEqual(por_nome["./REUSE.toml"]["licenseInfoInFiles"], ["MIT"])

    def test_relatorio_de_licencas(self):
        self.gerar()
        with open(self.lic, encoding="utf-8") as f:
            texto = f.read()
        self.assertIn("Pacotes Debian: 4", texto)
        self.assertIn("`NOASSERTION` | 2", texto)
        self.assertIn("| `coreutils` | `9.4-3ubuntu6` | amd64 | `GPL-3.0-or-later AND MIT` |", texto)

    def test_saida_deterministica(self):
        self.gerar()
        with open(self.sbom, "rb") as f:
            a = f.read()
        self.gerar()
        with open(self.sbom, "rb") as f:
            self.assertEqual(a, f.read())

    def test_rootfs_sem_dpkg_falha(self):
        os.remove(os.path.join(self.rootfs, "var/lib/dpkg/status"))
        codigo, err = self.gerar()
        self.assertEqual(codigo, 1)
        self.assertIn("nao e um rootfs", err)

    def test_rootfs_sem_pacote_instalado_falha(self):
        escreve(os.path.join(self.rootfs, "var/lib/dpkg/status"), "Package: x\nStatus: purge ok not-installed\nVersion: 1\n")
        codigo, err = self.gerar()
        self.assertEqual(codigo, 1)
        self.assertIn("nenhum pacote instalado", err)
        self.assertFalse(os.path.exists(self.sbom))

    def test_iso_inexistente_falha(self):
        os.remove(self.iso)
        self.assertEqual(self.gerar()[0], 1)


class TestDep5(unittest.TestCase):
    def test_conversoes(self):
        casos = {
            "GPL-2+": "GPL-2.0-or-later", "Expat": "MIT", "BSD-3-clause": "BSD-3-Clause",
            "LGPL-2.1+ and MIT": "LGPL-2.1-or-later AND MIT", "MPL-2.0 or GPL-2+": "MPL-2.0 OR GPL-2.0-or-later",
        }
        for bruto, esperado in casos.items():
            self.assertEqual(sbom.licenca_dep5(bruto), esperado, bruto)

    def test_desconhecidos_viram_none(self):
        for bruto in ("public-domain", "GPL-2+ with OpenSSL exception", "GPL-2+, MIT", "GPL-2+ and", "", "GPL"):
            self.assertIsNone(sbom.licenca_dep5(bruto), bruto)

    def test_and_entre_paragrafos_com_or_leva_parenteses(self):
        texto = ("Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/\n\n"
                 "Files: a\nLicense: GPL-2+ or MIT\n\nFiles: b\nLicense: ISC\n")
        self.assertEqual(sbom.analisar_copyright(texto)[0], "(GPL-2.0-or-later OR MIT) AND ISC")


class TestVerificar(Base):
    def test_sbom_valido_passa(self):
        self.gerar()
        self.assertEqual(self.main("verificar", self.sbom, "--esperado-pacotes", "4")[0], 0)

    def test_sbom_ausente_reprova(self):
        codigo, err = self.main("verificar", os.path.join(self.tmp, "nao-existe.json"))
        self.assertEqual(codigo, 1)
        self.assertIn("ausente ou vazio", err)

    def test_arquivo_vazio_reprova(self):
        open(self.sbom, "w").close()
        self.assertEqual(self.main("verificar", self.sbom)[0], 1)

    def test_json_invalido_reprova(self):
        escreve(self.sbom, "{ isto nao e json")
        codigo, err = self.main("verificar", self.sbom)
        self.assertEqual(codigo, 1)
        self.assertIn("nao e JSON", err)

    def test_sbom_sem_pacotes_reprova(self):
        self.gerar()
        d = self.doc()
        d["packages"] = []
        escreve(self.sbom, json.dumps(d))
        codigo, err = self.main("verificar", self.sbom)
        self.assertEqual(codigo, 1)
        self.assertIn("sem pacotes", err)

    def test_sbom_so_com_a_iso_reprova(self):
        self.gerar()
        d = self.doc()
        d["packages"] = [p for p in d["packages"] if p["SPDXID"] == sbom.ID_ISO]
        escreve(self.sbom, json.dumps(d))
        codigo, err = self.main("verificar", self.sbom)
        self.assertEqual(codigo, 1)
        self.assertIn("nenhum pacote Debian", err)

    def test_contagem_diferente_da_esperada_reprova(self):
        self.gerar()
        codigo, err = self.main("verificar", self.sbom, "--esperado-pacotes", "5")
        self.assertEqual(codigo, 1)
        self.assertIn("lista 4 pacotes Debian", err)

    def test_sha256_diferente_reprova(self):
        self.gerar()
        codigo, err = self.main("verificar", self.sbom, "--sha256", "0" * 64)
        self.assertEqual(codigo, 1)
        self.assertIn("difere", err)

    def test_campo_obrigatorio_ausente_reprova(self):
        self.gerar()
        d = self.doc()
        del d["documentNamespace"]
        escreve(self.sbom, json.dumps(d))
        self.assertIn("documentNamespace", self.main("verificar", self.sbom)[1])

    def test_relacao_para_id_inexistente_reprova(self):
        self.gerar()
        d = self.doc()
        d["relationships"].append({"spdxElementId": sbom.ID_ISO, "relationshipType": "CONTAINS",
                                   "relatedSpdxElement": "SPDXRef-Nao-Existe"})
        escreve(self.sbom, json.dumps(d))
        self.assertIn("inexistente", self.main("verificar", self.sbom)[1])

    def test_licenca_com_caractere_invalido_reprova(self):
        self.gerar()
        d = self.doc()
        d["packages"][1]["licenseDeclared"] = "MIT; rm -rf /"
        escreve(self.sbom, json.dumps(d))
        self.assertIn("licenseDeclared", self.main("verificar", self.sbom)[1])

    def test_pacote_sem_filesanalyzed_nao_contem_arquivos(self):
        self.gerar()
        d = self.doc()
        next(p for p in d["packages"] if p["SPDXID"] == sbom.ID_FONTES)["filesAnalyzed"] = False
        escreve(self.sbom, json.dumps(d))
        self.assertIn("filesAnalyzed", self.main("verificar", self.sbom)[1])

    def test_pacote_de_fontes_tem_codigo_de_verificacao(self):
        self.gerar()
        fontes = next(p for p in self.doc()["packages"] if p["SPDXID"] == sbom.ID_FONTES)
        self.assertTrue(fontes["filesAnalyzed"])
        self.assertRegex(fontes["packageVerificationCode"]["packageVerificationCodeValue"], r"^[0-9a-f]{40}$")
        self.assertEqual(fontes["licenseInfoFromFiles"], ["CC-BY-SA-4.0", "MIT"])

    @unittest.skipUnless(shutil.which("pyspdxtools") or os.environ.get("DANOS_EXIGE_PYSPDXTOOLS"),
                         "pyspdxtools nao instalado (o job sbom do CI instala e exige)")
    def test_ferramenta_oficial_pyspdxtools_aceita_o_sbom(self):
        self.gerar()
        r = subprocess.run(["pyspdxtools", "-i", self.sbom], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_linha_de_comando_real(self):
        self.gerar()
        ok = subprocess.run([sys.executable, SCRIPT, "verificar", self.sbom], capture_output=True, text=True)
        self.assertEqual(ok.returncode, 0, ok.stderr)
        ruim = subprocess.run([sys.executable, SCRIPT, "verificar", os.path.join(self.tmp, "x.json")],
                              capture_output=True, text=True)
        self.assertEqual(ruim.returncode, 1)


if __name__ == "__main__":
    unittest.main()
