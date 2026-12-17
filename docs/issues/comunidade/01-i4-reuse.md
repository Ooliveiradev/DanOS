---
key: I4
size: S
---
**Épico:** {{EI}}
**Requisitos:** RNF08
**Dependências:** nenhuma

## Problema
O repositório declara licenças por pasta no `REUSE.toml`. À medida que entram pastas e pacotes novos (`design/`, `tools/`, `tests/`, `packages/`, `artwork/`), é fácil esquecer de cobri-los, ou incluir arquivos de terceiros com outra licença.

## Estado atual
O job `reuse` (`fsfe/reuse-action`) passa nos PRs #90 e #107. A conformidade existe hoje e precisa ser **mantida**.

## Especificação
- **Cobertura por pasta:** conferir que `REUSE.toml` cobre cada pasta nova com a licença certa (MIT para código e documentação, CC BY-SA 4.0 para `artwork/`).
- **Arquivos de terceiros:** quando um arquivo copiado tiver outra licença (por exemplo, derivados do Breeze, LGPL/GPL), declarar a licença **específica** com `precedence = "override"` e incluir o texto em `LICENSES/`. Registrar também em `THIRD-PARTY.md`.
- **Pacotes Debian:** cada pacote em `packages/<nome>/debian/` com `copyright` no formato DEP-5, coerente com o `REUSE.toml`.
- **Textos de licença:** todo identificador SPDX usado precisa de um arquivo em `LICENSES/`. O CI do REUSE já verifica.
- **Distintivo:** adicionar o distintivo de conformidade REUSE ao `README.md` se houver serviço público para isso (verificar o requisito de registro).
- **Pré-commit opcional:** documentar como rodar `reuse lint` localmente (`reuse` existe no 24.04 em 2.1 e no 26.04 em 5.0, mas o CI usa a action).

## Tarefas
- [ ] Revisar a cobertura do `REUSE.toml` para pastas planejadas
- [ ] Documentar a regra para arquivos de terceiros em `CONTRIBUTING.md`
- [ ] Documentar a verificação local
- [ ] Distintivo no README (se aplicável)

## Critérios de aceite
- [ ] `reuse lint` verde após cada PR que adiciona pasta
- [ ] Regra para terceiros documentada
