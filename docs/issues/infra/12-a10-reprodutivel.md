---
key: A10
size: L
---
**Épico:** {{EA}}
**Requisitos:** RNF05
**Dependências:** {{A1}}

## Problema
Dois builds do mesmo commit podem diferir porque os repositórios do Ubuntu mudam todo dia. Sem fixar as fontes, não dá para reproduzir um defeito nem auditar uma release.

## Dados verificados
`https://snapshot.ubuntu.com/` respondeu `HTTP 200` na consulta feita durante a especificação. O formato exato das URLs de instantâneo e o histórico disponível **precisam ser confirmados** na documentação do serviço antes de implementar. `diffoscope` existe nas duas bases (259 no 24.04, 314 no 26.04) e `squashfs-tools` também (4.6.1 e 4.7.5).

## Escopo
Tornar a lista de pacotes e suas versões determinística por build, e medir quanto da ISO é reproduzível bit a bit.

## Especificação
Camadas, da mais fácil à mais difícil:
1. **Entrada fixa:** espelho de instantâneo por data (`snapshot.ubuntu.com`), imagem base do contêiner por *digest* (`ubuntu@sha256:...`) e versão da ferramenta de build registrada.
2. **Manifesto:** a build grava `manifest.txt` com cada pacote e versão, e o hash da ISO.
3. **Saída determinística:** `SOURCE_DATE_EPOCH` definido a partir do commit, ordenação estável de arquivos, `mksquashfs` com tempos fixos (opções a confirmar na versão do `squashfs-tools` da base).
4. **Comparação:** gerar a ISO duas vezes e comparar com `diffoscope`. Listar o que difere (UUIDs, carimbos de data, ordem).

Meta realista: níveis 1 e 2 obrigatórios. Níveis 3 e 4 melhoram o que for viável e documentam o resto como diferença conhecida.

## Tarefas
- [ ] Parametrizar a data do instantâneo em `scripts/build-iso.sh` e fixar o *digest* da imagem base
- [ ] Gerar `manifest.txt` e incluir como artefato
- [ ] Definir `SOURCE_DATE_EPOCH` e testar as opções determinísticas
- [ ] Rodar duas builds e comparar com `diffoscope`, registrando as diferenças
- [ ] Documentar o procedimento de reprodução em `docs/08-releases.md`

## Critérios de aceite
- [ ] Qualquer release traz o manifesto e a data do instantâneo
- [ ] Relatório de diferenças entre duas builds anexado à issue
- [ ] Reconstruir uma release antiga com o manifesto gera o mesmo conjunto de pacotes
