# Contribuindo com o DanOS

Obrigado por querer ajudar. Este guia explica como.

## Antes de começar
- Leia `docs/01-visao.md` e `docs/02-requisitos.md`. Toda mudança deve atender a um requisito (RF/RNF) ou propor um novo.
- Abra uma issue antes de mudanças grandes, para alinhar o escopo.
- Siga o `CODE_OF_CONDUCT.md`.

## Ambiente
Você precisa de Linux com Docker ou Podman. No Windows, use WSL2 com Docker. Também dá para deixar o CI gerar a ISO (workflow `build-iso`).

```sh
./scripts/build-iso.sh          # gera .build/danos-*.iso
```

Teste a ISO em uma VM (QEMU/virt-manager ou VirtualBox, com UEFI) antes de abrir o PR.

## Estrutura
| Pasta | Conteúdo |
|---|---|
| `iso/auto/` | Configuração do `live-build`. |
| `iso/config/package-lists/` | Pacotes instalados (`*.list.chroot`). |
| `iso/config/includes.chroot/` | Arquivos copiados para dentro do sistema. |
| `iso/config/hooks/` | Scripts executados durante o build. |
| `artwork/` | Arte própria (CC BY-SA 4.0). |
| `docs/` | Especificações e guias. |
| `scripts/` | Automação de build. |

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
| `lint` | todo PR e push em `main` | `reuse` e `shellcheck` |
| `dco` | todo PR | `Signed-off-by` em cada commit |
| `tracker` | issue aberta, fechada, reaberta, apagada ou transferida, e uma vez por dia | atualiza a issue fixada "Tracker de progresso" |
| `build-iso` | **somente manual**, até a primeira ISO compilar | gera a ISO. Volta a rodar em PRs que toquem `iso/**` quando a build passar |

**Política de atualização de dependências (inclui as actions do CI):**
- O Dependabot **não** abre PRs de atualização de versão. Só as de **segurança** ficam ativas, que aparecem quando há uma vulnerabilidade conhecida em algo que usamos.
- Atualizar uma action sem vulnerabilidade só vale com **motivo concreto**: aviso de runtime descontinuado nos runs, correção de bug que nos afeta, ou recurso de que precisamos. "Há versão nova" não é motivo.
- Toda atualização manual de action: ler as notas de versão, conferir que o **SHA fixado corresponde à tag oficial**, verificar se o aviso que motivou a mudança sumiu e confirmar que o CI passa. Registrar o motivo no PR.
- Actions continuam **fixadas por SHA**, com a tag em comentário, e só as permitidas pelo repositório (as do GitHub e `fsfe/reuse-action`).
- Revisão manual **uma vez por trimestre**: abrir a aba Actions, ler as anotações de aviso dos últimos runs e decidir o que, se algo, atualizar.

## Licença e DCO
O código é MIT e a arte é CC BY-SA 4.0 (ver `REUSE.toml`). Ao enviar uma contribuição, você declara que tem o direito de enviá-la sob essas licenças, conforme o [Developer Certificate of Origin](https://developercertificate.org/). Use `git commit -s`, que adiciona a linha `Signed-off-by`.

Arquivos derivados de terceiros mantêm a licença original e devem ser listados em `THIRD-PARTY.md`.

## Conformidade REUSE (RNF08)
O repositório segue a especificação [REUSE](https://reuse.software/). O job `reuse` do workflow `lint` reprova o PR se algum arquivo ficar sem licença ou se um identificador SPDX não tiver texto em `LICENSES/`.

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

**Verificação local.** Opcional, pois o CI já roda a verificação:
```sh
pipx run reuse lint        # recomendado: o REUSE.toml exige reuse 4.0 ou mais novo
```
O pacote `reuse` do Ubuntu 24.04 é o 2.1, que não lê `REUSE.toml` e reportaria todos os arquivos sem licença; no 26.04 (`sudo apt install reuse`, versão 5.0) funciona. Alternativa: `docker run --rm -v "$PWD:/data" fsfe/reuse lint`. Rode antes de abrir qualquer PR que adicione pasta ou arquivo de terceiros.

## Checklist do PR
- [ ] A ISO compila (CI verde).
- [ ] Testei em VM (descreva como).
- [ ] Atualizei docs e `CHANGELOG.md`.
- [ ] Commits assinados (`-s`).
- [ ] Não adiciona Snap nem telemetria.
