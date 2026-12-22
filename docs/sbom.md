# SBOM e licenças por release

O CI gera, para cada ISO, um **SBOM** (lista de tudo o que está na imagem) e um **relatório de licenças por pacote** (#67, RNF08). Servem para conformidade e para responder "estou afetado?" quando sai uma vulnerabilidade.

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `danos-<versão>-sbom.spdx.json` | SBOM em **SPDX 2.3, JSON**. |
| `danos-<versão>-licencas.md` | Resumo por licença e tabela com uma linha por pacote. |

No CI (workflow `build-iso`, job `build`) os dois saem no artefato `danos-sbom`, por 14 dias. Na release, sobem junto da ISO e entram no `SHA256SUMS` (ver [08-releases.md](08-releases.md)). Ainda não existe workflow de release: até lá, quem publica baixa o artefato do build da tag e anexa os dois arquivos.

## O que o SBOM contém

- **A ISO**: nome, versão e hash SHA-256 (o mesmo do arquivo `.sha256`; o CI confere).
- **Cada pacote Debian instalado** (estado `install ok installed` no `dpkg` da imagem): nome, versão, arquitetura, pacote-fonte, mantenedor (`originator`), página inicial, licença declarada e um `purl` (`pkg:deb/ubuntu/<nome>@<versão>?arch=...&distro=<codinome>`), que é o que os scanners de vulnerabilidade usam.
- **Os arquivos próprios do DanOS** (`git ls-files`), cada um com SHA-1, SHA-256 e a licença do `REUSE.toml` (o último bloco que casa com o caminho vence, como no REUSE). O cabeçalho `SPDX-License-Identifier` dentro dos arquivos não é lido: o `reuse lint` do CI já garante que cobertura e `REUSE.toml` estão em dia.

## Como a licença de um pacote é decidida

O gerador lê `/usr/share/doc/<pacote>/copyright` **da própria ISO** (seguindo os links entre pacotes sem sair do rootfs) e converte os nomes do formato DEP-5 para identificadores SPDX por uma tabela fixa (`GPL-2+` vira `GPL-2.0-or-later`, `Expat` vira `MIT`). Vários blocos `Files` viram `AND`; `or` dentro de um bloco vira `OR`.

O valor é **`NOASSERTION`** quando o arquivo falta, não está em DEP-5, não declara licença ou usa um nome fora da tabela (`public-domain`, "with exception", nomes locais). Nunca se presume licença. A coluna "Nomes no copyright" do relatório mostra o que estava escrito, para quem quiser conferir à mão. `licenseConcluded` é sempre `NOASSERTION`: o DanOS declara o que o pacote diz, não faz análise jurídica.

Os arquivos `copyright` precisam continuar na imagem, mesmo que um corte de documentação (#78) remova o resto de `/usr/share/doc`.

### Resultado medido (ISO do CI, build 321)

2315 pacotes Debian: 624 com licença SPDX e 1691 com `NOASSERTION`. Causas: 1398 usam nome de licença sem identificador SPDX direto (`public-domain`, `GPL` sem versão, `GPL-3 with Qt-1.0 exception`, `LicenseRef-KDE-Accepted-*`, `GFDL-NIV-1.3`, `Unicode`, `Artistic or GPL-1+`), 291 têm `copyright` em texto livre (fora de DEP-5) e 2 não têm o arquivo: `firefox` e `firefox-l10n-pt-br`, do repositório da Mozilla, sem `/usr/share/doc/<pacote>/copyright` na imagem. O relatório lista os nomes originais de cada um. Reduzir esse número exigiria decidir como registrar nomes sem identificador SPDX (por exemplo `LicenseRef-` com o texto do `copyright`); a spec manda `NOASSERTION`, então ficou assim.

## O que reprova no CI

`scripts/sbom-iso.sh` falha o job `build` se o SBOM não for gerado, estiver vazio, tiver campo obrigatório do SPDX 2.3 ausente, SPDXID repetido, relação para ID inexistente, licença com caractere fora de uma expressão SPDX, SHA-256 diferente do `.sha256` da ISO, ou número de pacotes diferente do que o próprio `dpkg` da imagem conta. Os testes (`python3 -m unittest discover -v tests/sbom`, job `sbom` do workflow `tests`) cobrem esses casos.

A validação do build confere os campos obrigatórios e os tipos do esquema SPDX 2.3 e as regras acima, sem instalar ferramenta (o SBOM é gerado só com a biblioteca padrão do Python no runner; nada vai para a ISO). A ferramenta oficial, `pyspdxtools` (`spdx-tools` 0.8.5 do PyPI), roda no job `sbom` do workflow `tests` sobre um SBOM de exemplo e reprova qualquer violação semântica do SPDX 2.3 (por exemplo, pacote com `filesAnalyzed` falso que contém arquivos). Para conferir o SBOM de uma release à mão: `pyspdxtools -i danos-<versão>-sbom.spdx.json`.

## Como consultar o SBOM de uma release

```sh
# Pacotes e versões
jq -r '.packages[] | select(.SPDXID | startswith("SPDXRef-Package-")) | "\(.name) \(.versionInfo)"' danos-<versão>-sbom.spdx.json

# Estou afetado por um pacote?
jq -r '.packages[] | select(.name == "openssl") | "\(.name) \(.versionInfo) \(.licenseDeclared)"' danos-<versão>-sbom.spdx.json

# Pacotes sem licença identificada
jq -r '.packages[] | select(.licenseDeclared == "NOASSERTION") | .name' danos-<versão>-sbom.spdx.json

# Hash da ISO
jq -r '.packages[] | select(.SPDXID == "SPDXRef-DanOS-ISO") | .checksums[] | select(.algorithm == "SHA256") | .checksumValue' danos-<versão>-sbom.spdx.json
```

O relatório `danos-<versão>-licencas.md` abre em qualquer editor ou na página da release.

## Rodar localmente

O gerador precisa de Python 3.11+ e de um rootfs com `var/lib/dpkg` e `usr/share/doc`. Para uma ISO já construída (Linux, `xorriso` e `squashfs-tools`):

```sh
scripts/sbom-iso.sh .build/danos-<versão>-amd64.iso <versão> /tmp/sbom
```

Não rode a build da ISO na máquina de uso diário; baixe o artefato `danos-iso` do CI.

## Fora do escopo

- CycloneDX: avaliação futura (a especificação fixa SPDX).
- Assinatura do SBOM: depende da chave de release (#65). Enquanto isso, os arquivos entram no `SHA256SUMS`, que é assinado.