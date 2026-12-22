# DanOS: Processo de release

## Versionamento
SemVer: `MAJOR.MINOR.PATCH`. Antes da v1.0, mudanças incompatíveis podem ocorrer em `MINOR`.

| Tipo | Quando |
|---|---|
| `MAJOR` | Troca da base Ubuntu LTS ou mudança incompatível de configuração. |
| `MINOR` | Novas funcionalidades do roadmap. |
| `PATCH` | Correções e atualizações de segurança. |

Pré-lançamentos: `0.2.0-rc.1`, `0.2.0-beta.1`.

## Artefatos de cada release
| Arquivo | Descrição |
|---|---|
| `danos-<versão>-amd64.iso` | Imagem instalável e live. |
| `danos-<versão>-sbom.spdx.json` | SBOM da ISO em SPDX 2.3 (JSON). Ver [sbom.md](sbom.md). |
| `danos-<versão>-licencas.md` | Relatório de licenças por pacote. |
| `danos-<versão>-manifest.txt` | Pacotes e versões da ISO, em ordem estável (build reproduzível, #20). Ver [reproducibilidade.md](reproducibilidade.md). |
| `danos-<versão>-fontes.txt` | Commit, data do instantâneo do Ubuntu, versão do Firefox, `SOURCE_DATE_EPOCH`, hash da ISO base e da ISO final e versões das ferramentas. |
| `SHA256SUMS` | Hashes de todos os artefatos. |
| `SHA256SUMS.sig` | Assinatura GPG do arquivo de hashes. |
| `CHANGELOG` da versão | Trecho do `CHANGELOG.md`. |

## Passo a passo
1. **Congelar:** só correções entram na branch `release/x.y`.
2. **Atualizar** `CHANGELOG.md` (mover *Não lançado* para a nova versão) e a versão em `DANOS_VERSION` (workflow `build-iso`) e nos pacotes `danos-*`. Atualize também o `SNAPSHOT_ID` e o `MOZILLA_FIREFOX_VERSION` de `iso/base.conf` e o `iso/packages.lock` (passo 8).
3. **Gerar a ISO** no CI, a partir da tag candidata (`vX.Y.Z-rc.N`).
4. **Testar** a matriz completa de `07-testes.md`. Registrar em `docs/testes/<versão>.md`, copiando o modelo [`docs/testes/_modelo.md`](testes/_modelo.md) (casos `não executado` levam o motivo). Nenhum caso de prioridade M pode falhar.
5. **Medir** RNF01 a RNF04 e registrar.
6. **Tag final** `vX.Y.Z`, assinada (`git tag -s`).
7. **SBOM e licenças:** o build da tag já gera os dois arquivos (artefato `danos-sbom`, job `build`; ver [sbom.md](sbom.md)). Baixe-os e confira que o job passou: ele reprova SBOM ausente, vazio ou com contagem de pacotes diferente da do `dpkg`. Anexe-os à release junto da ISO.
8. **Manifesto e fontes:** o artefato `danos-iso` traz `danos-<versão>-manifest.txt` e `danos-<versão>-fontes.txt`. Anexe os dois à release. O job `build` já reprovou se o manifesto diferir de `iso/packages.lock`. Antes da tag, confira se há Firefox mais novo que o fixado (`scripts/repro.sh firefox-novo`) e, se houver, atualize `MOZILLA_FIREFOX_VERSION` e o lockfile. O instantâneo do Ubuntu também congela as correções de segurança: troque o `SNAPSHOT_ID` por um instante recente antes da release (`docs/reproducibilidade.md`).
9. **Gerar `SHA256SUMS`** (inclui o SBOM, o relatório, o manifesto e as fontes), assinar com a chave de release e publicar tudo na página de Releases do GitHub.
10. **Publicar o anúncio** com destaques, problemas conhecidos e instruções de upgrade.

## Reproduzir uma release
Cada release traz o manifesto e o `fontes.txt`, que registra o instantâneo do Ubuntu (`snapshot_ubuntu`), a versão do Firefox, o commit e o `SOURCE_DATE_EPOCH`. Para reconstruir uma release antiga: faça o checkout do `commit` do `fontes.txt`, rode o workflow `build-iso` e compare o manifesto novo com o da release (`scripts/repro.sh conferir`). O conjunto de pacotes deve ser o mesmo; comparar a ISO exige a mesma `DANOS_VERSION` (passo 3 de reproducibilidade.md). O procedimento completo e as diferenças conhecidas entre duas builds estão em [reproducibilidade.md](reproducibilidade.md).

## Chave de release
Uma chave GPG dedicada, com a impressão digital publicada no README e no site. Guardada fora do CI, em dispositivo seguro. Rotação anual.

## Verificação pelo usuário
```sh
sha256sum -c SHA256SUMS --ignore-missing
gpg --verify SHA256SUMS.sig SHA256SUMS
```

## Atualizações de segurança
- Os pacotes do Ubuntu chegam pelo `apt` e pelo Discover (RF35), sem nova ISO.
- Pacotes próprios do DanOS são publicados em um repositório apt próprio (a definir na v0.2).
- Falhas críticas no que o DanOS adiciona: `PATCH` em até 7 dias após a correção.

## Suporte
Cada `MINOR` é suportado até o próximo `MINOR` sair. A partir da v1.0, acompanha o ciclo de suporte da base Ubuntu LTS.

## Revisão de licenças
Antes de cada release, rodar `reuse lint` e revisar `THIRD-PARTY.md` com os pacotes novos.
