# Contribuindo com o DanOS

Obrigado por querer ajudar. Este guia explica como.

## Antes de começar
- Leia `docs/01-visao.md` e `docs/02-requisitos.md`. Toda mudança deve atender a um requisito (RF/RNF) ou propor um novo.
- Abra uma issue antes de mudanças grandes, para alinhar o escopo.
- Siga o `CODE_OF_CONDUCT.md`.

## Ambiente
A ISO é gerada pelo CI (workflow `build-iso`), que remasteriza a ISO oficial do Kubuntu 26.04.1 (ADR 0002). **Não rode a build na sua máquina**: ela baixa cerca de 5 GiB, usa cerca de 25 GiB de disco e precisa de `sudo` (mount e chroot). Quem precisa rodar mesmo assim usa Ubuntu ou Debian com `xorriso`, `squashfs-tools` e `curl`:

```sh
DANOS_ALLOW_LOCAL=1 ./scripts/build-iso.sh   # gera .build/danos-dev-amd64.iso
./scripts/check-packages.sh                  # leve: confere as listas de pacotes contra o índice da base
```

Teste a ISO em uma VM (QEMU/virt-manager ou VirtualBox, com UEFI) antes de abrir o PR.

## Testes
Os testes usam [bats](https://bats-core.readthedocs.io/) e rodam sem KDE, com stubs no lugar de `kwriteconfig`, `plasma-apply-*` e `dbus-send`.

```sh
sudo apt install bats       # Ubuntu 24.04 e 26.04
bats -r tests/               # roda toda a suite
shellcheck tests/appearance/stubs/* tests/appearance/helpers.bash
```
Use `-r` para entrar nas subpastas. Teste que falha por defeito conhecido do script vira `skip` com o motivo e a issue que o corrige.

Os testes em Python (gerador de esquemas de cores) usam `pytest`:
```sh
sudo apt install python3-pytest   # Ubuntu 24.04 e 26.04
python3 -m pytest tests/colorscheme
python3 tools/gen-colorscheme.py --check   # esquemas instalados em dia com design/tokens.json
```

## Estrutura
| Pasta | Conteúdo |
|---|---|
| `iso/base.conf` | ISO base fixada (versão, URL, SHA-256) e opções de boot do `xorriso`. |
| `iso/config/package-lists/` | Pacotes instalados (`*.list.chroot`). |
| `iso/config/purge.list` | Pacotes removidos da ISO do Kubuntu antes de instalar os nossos. |
| `iso/config/includes.chroot/` | Arquivos copiados para dentro do sistema. |
| `iso/config/hooks/` | Scripts executados durante o build. |
| `artwork/` | Arte própria (CC BY-SA 4.0). |
| `docs/` | Especificações e guias. |
| `tests/` | Testes automatizados (`bats`), com comandos do KDE simulados. |
| `scripts/` | Automação de build. |
| `design/` | Tokens visuais (`tokens.json`), fonte única das cores e medidas. |
| `tools/` | Geradores a partir dos tokens (`gen-colorscheme.py`). |

## Fluxo
1. Faça um fork e crie uma branch: `feat/nome`, `fix/nome` ou `docs/nome`.
2. Faça commits pequenos, seguindo [Conventional Commits](https://www.conventionalcommits.org/pt-br/): `feat: ...`, `fix: ...`, `docs: ...`, `chore: ...`.
3. Assine os commits com `git commit -s` (DCO, abaixo).
4. Abra o PR usando o template. Cite os requisitos atendidos (ex.: `RF11`).
5. Atualize `CHANGELOG.md` (seção *Não lançado*) e a documentação afetada.

## Regras de código
- Scripts shell: `#!/usr/bin/env bash` com `set -euo pipefail`, ou `#!/bin/sh` quando precisar ser POSIX. Devem passar em `shellcheck`.
- Mensagens ao usuário em pt-BR. Identificadores e comentários técnicos podem ser em pt-BR ou en-US, mas seja consistente no arquivo.
- Não adicione telemetria, rastreadores nem serviços que enviem dados (RNF06).
- Não adicione Snap (RF32).
- Pacote novo: justifique em uma frase no PR (por que é necessário, tamanho instalado, impacto em RAM). O DanOS é leve de propósito.
- Fixe versões e fontes de tudo que vier de fora da base Ubuntu (RNF05).

## CI e dependências
O CI é pequeno de propósito, e cada execução precisa ter motivo.

| Workflow | Quando roda | Para quê |
|---|---|---|
| `lint` | todo PR e push em `main` | jobs `reuse`, `shellcheck`, `workflows` (cadeia de suprimentos do CI) e `signoff` (DCO, só em PR) |
| `tests` | todo PR e push em `main` | jobs `tests` (`bats`, `tests/`) e `colorscheme` (`pytest` e `gen-colorscheme.py --check`) |
| `tracker` | issue aberta, fechada, reaberta, apagada ou transferida, e uma vez por dia | atualiza a issue fixada "Tracker de progresso" |
| `build-iso` | manual, PR e push em `main` que toquem `iso/**`, `scripts/build-iso.sh`, `scripts/check-packages.sh`, `scripts/boot-test.sh`, `scripts/brand-tree.sh`, `scripts/check-brand.sh` ou o próprio workflow | jobs `packages`, `build` (ISO e resumo; artefato de 14 dias) e `boot-test` (QEMU em BIOS e UEFI, com captura de tela). Nightly fica para depois |

### Desenho do pipeline e como reproduzir cada job
Jobs com responsabilidades separadas. Nenhum job de PR usa segredos, e todos têm `timeout-minutes`.

| Job | Workflow | Reproduzir localmente |
|---|---|---|
| `kcm` | PR e push em `main` que tocam `kcm/`, `scripts/build-kcm.sh` ou o workflow | jobs `motor` (Qt Core, testes) e `modulo` (KCM, QML, `.deb` em contêiner Ubuntu 26.04) |
| `reuse` | `lint` | `fsfe/reuse-action` v6 (imagem `fsfe/reuse:6`, equivale a `pipx run reuse lint` com reuse 6.x) |
| `shellcheck` | `lint` | `shellcheck scripts/*.sh spikes/iso-build/*.sh iso/config/includes.chroot/usr/bin/danos-appearance tests/appearance/stubs/* tests/appearance/helpers.bash iso/config/includes.chroot/usr/bin/danos-detect-3d tests/sem3d/stubs/* iso/config/includes.chroot/usr/bin/danos-git-setup tests/gitsetup/stubs/* tests/gitsetup/helpers.bash iso/config/hooks/normal/*.hook.chroot` |
| `workflows` | `lint` | `scripts/audit-workflows.sh` (regras e roteiro em `docs/seguranca-ci.md`) |
| `signoff` | `lint` | `git log --no-merges --format=%B origin/main..HEAD \| grep -c '^Signed-off-by:'` deve igualar o número de commits |
| `packages` | `build-iso` | `scripts/check-packages.sh` (baixa o índice `Packages.gz` da base, poucos MiB) |
| `build` | `build-iso` | só no CI. Local: `DANOS_ALLOW_LOCAL=1 ./scripts/build-iso.sh` (~5 GiB de download, ~25 GiB de disco, `sudo`) |
| `boot-test` | `build-iso` | `scripts/boot-test.sh <iso-de-teste> bios\|uefi` (precisa de QEMU e OVMF; a ISO de teste vem de `DANOS_BUILD_TEST_ISO=1`) |
| `measure` | `build-iso` (futuro, #17) | a definir em #17, depois de `boot-test` |

Detalhes do `build`:
- **Base fixada:** a ISO do Kubuntu é baixada a cada execução e conferida contra o SHA-256 de `iso/base.conf`; se não bater, a build falha. Não há cache de ISO (cota de 10 GiB do repositório; o download leva menos de 1 min no runner).
- **Disco:** o trabalho fica em `/mnt` (`DANOS_WORK_DIR`), com .NET, Android, GHC e CodeQL removidos do runner. O job registra `df -h` antes e depois, e o resumo traz o mínimo de disco livre medido.
- **Resumo:** `$GITHUB_STEP_SUMMARY` mostra tamanho da ISO, SHA-256, número de pacotes e tempo de cada etapa.
- **Artefatos:** `danos-iso` (ISO, SHA-256, manifesto de pacotes, fontes da build e relatório; 14 dias; ver [reproducibilidade](docs/reproducibilidade.md)), `danos-iso-boot-test` (ISO só para o teste de boot, com console serial; 1 dia) e `boot-bios` e `boot-uefi` (captura de tela e log serial; 14 dias). Mudou a lista de pacotes, o instantâneo ou o Firefox fixado? Atualize `iso/packages.lock` (ver [reproducibilidade](docs/reproducibilidade.md)).
- **Limites:** `timeout-minutes: 60` no `build`; medido no spike: 13 a 16 min.
- **Proteção do `main`:** `reuse`, `shellcheck` e `signoff` são obrigatórios. Incluir `packages`, `build` e `boot-test` depois que a build ficar estável no `main`.

**Política de atualização de dependências (inclui as actions do CI):**
- O Dependabot **não** abre PRs de atualização de versão. Só as de **segurança** ficam ativas, que aparecem quando há uma vulnerabilidade conhecida em algo que usamos.
- Atualizar uma action sem vulnerabilidade só vale com **motivo concreto**: aviso de runtime descontinuado nos runs, correção de bug que nos afeta, ou recurso de que precisamos. "Há versão nova" não é motivo.
- Toda atualização manual de action: ler as notas de versão, conferir que o **SHA fixado corresponde à tag oficial**, verificar se o aviso que motivou a mudança sumiu e confirmar que o CI passa. Registrar o motivo no PR.
- Actions continuam **fixadas por SHA**, com a tag em comentário, e só as permitidas pelo repositório (as do GitHub e `fsfe/reuse-action`).
- Revisão manual **uma vez por trimestre**: abrir a aba Actions, ler as anotações de aviso dos últimos runs e decidir o que, se algo, atualizar. O roteiro completo (avisos, permissões, segredos) está em [docs/seguranca-ci.md](docs/seguranca-ci.md).
- Nenhum `run:` interpola `${{ ... }}`: dado de evento entra por `env:` e o script usa a variável do shell. O job `workflows` reprova o PR que violar isso.
- Download externo no build (chave, binário) exige hash ou impressão digital verificada no script.

## Licença e DCO
O código é MIT e a arte é CC BY-SA 4.0 (ver `REUSE.toml`). Ao enviar uma contribuição, você declara que tem o direito de enviá-la sob essas licenças, conforme o [Developer Certificate of Origin](https://developercertificate.org/). Use `git commit -s`, que adiciona a linha `Signed-off-by`.

Arquivos derivados de terceiros mantêm a licença original e devem ser listados em `THIRD-PARTY.md`.

## Conformidade REUSE (RNF08)
O repositório segue a especificação [REUSE](https://reuse.software/). O job `reuse` do workflow `lint` reprova o PR se algum arquivo ficar sem licença ou se um identificador SPDX não tiver texto em `LICENSES/`. Ele roda reuse **6.x** de propósito: o reuse 5.x (action v5) não checa expressões SPDX inválidas e deixou passar o caso da #82, que o serviço api.reuse.software reprova. Ao atualizar a action, confira que a imagem `fsfe/reuse:N` continua na mesma série do serviço. O selo "REUSE status" no topo do `README.md` vem desse serviço; se ficar "non-compliant", abra a página de detalhes (link do selo) para ver os arquivos apontados.

**Texto `SPDX-License-Identifier` dentro de string ou exemplo.** O reuse lê o arquivo inteiro e trata toda linha com essa etiqueta como cabeçalho do próprio arquivo, mesmo dentro de uma string de código. Quando um script gerar cabeçalhos ou citar a etiqueta, envolva o trecho em `REUSE-IgnoreStart` e `REUSE-IgnoreEnd` (em comentários), como em `tools/gen-colorscheme.py`.

**Pasta nova.** O padrão `**` do `REUSE.toml` já cobre qualquer pasta nova com MIT (código e documentação: `design/`, `tools/`, `tests/`, `packages/`, `docs/`). Só `artwork/**` usa CC BY-SA 4.0. Não é preciso editar o `REUSE.toml` para pastas MIT.

**Arquivo de terceiros com outra licença** (por exemplo, derivado do Breeze, LGPL/GPL):
1. Baixe o texto da licença para `LICENSES/` com `reuse download <identificador SPDX>`, ou copie-o de https://spdx.org/licenses/.
2. Declare a licença **específica** no `REUSE.toml`, com `precedence = "override"` e o caminho exato do arquivo ou pasta copiada. Coloque a anotação **no fim** do `REUSE.toml`: quando vários blocos casam com o mesmo arquivo, só o último vale, e `**` e `artwork/**` também casam com a pasta nova:
   ```toml
   [[annotations]]
   path = "artwork/icones/breeze-derivado/**"
   precedence = "override"
   SPDX-FileCopyrightText = "KDE Community"
   SPDX-License-Identifier = "LGPL-2.1-or-later"
   ```
3. Registre o arquivo, a origem e a licença na tabela de obras derivadas de `THIRD-PARTY.md`, no mesmo PR.

**Pacote Debian** em `packages/<nome>/debian/`: o arquivo `copyright` usa o formato [DEP-5](https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/) e declara as mesmas licenças do `REUSE.toml`.

**Pacotes gerados por CPack** (`settings/`, `kcm/appearance/`): o `copyright` (DEP-5) e o `changelog.Debian.gz` saem de `cmake/DanosDebDocs.cmake` e `cmake/danos-copyright`, e o app com executável leva também a página de manual em `man1`. Se um pacote passar a levar arte ou arquivo de terceiros, acrescente o parágrafo `Files:` e a licença em `cmake/danos-copyright`. O `lintian` do CI reprova o job por `no-copyright-file`, `no-changelog` e `no-manual-page`.

**Verificação local.** Opcional, pois o CI já roda a verificação:
```sh
pipx run reuse lint        # recomendado: o REUSE.toml exige reuse 4.0 ou mais novo; use 6.0 ou mais novo, como o CI
```
O pacote `reuse` do Ubuntu 24.04 é o 2.1, que não lê `REUSE.toml` e reportaria todos os arquivos sem licença; no 26.04 (`sudo apt install reuse`, versão 5.0) funciona. Alternativa: `docker run --rm -v "$PWD:/data" fsfe/reuse lint`. Rode antes de abrir qualquer PR que adicione pasta ou arquivo de terceiros.

## Checklist do PR
- [ ] A ISO compila (CI verde).
- [ ] Testei em VM (descreva como).
- [ ] Atualizei docs e `CHANGELOG.md`.
- [ ] Commits assinados (`-s`).
- [ ] Não adiciona Snap nem telemetria.
