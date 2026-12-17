---
key: EI
---
Documentação que confere com a realidade, em dois idiomas, com registros de teste e canais para a comunidade. Sem documentação confiável, ninguém instala nem contribui.

## Definição de pronto do épico
- [ ] Cada passo de `docs/09-guia-usuario.md` foi executado em uma ISO real e confere.
- [ ] README, guia do usuário e CONTRIBUTING existem em pt-BR e en-US, com processo para manter sincronizados.
- [ ] Cada release tem um registro de testes em `docs/testes/`.
- [ ] `reuse lint` passa em todo o repositório, inclusive pastas novas.
- [ ] Há um canal de conversa e um modelo de governança escrito.
- [ ] Site público com download verificável e documentação.

## Fatos verificados que moldam este épico
- O `reuse lint` já passa no CI (PRs #90 e #107). A conformidade REUSE precisa ser **mantida** à medida que o repositório cresce.
- `hugo` (0.123.7 no 24.04 e 0.154.5 no 26.04), `mkdocs` (1.5.3 e 1.6.1) e `po4a` (0.69 e 0.73) existem nos arquivos do Ubuntu. O site e as traduções podem usar ferramentas empacotadas e fixas por versão da base.
- Discussões do GitHub estão **desligadas** hoje no repositório.
- O guia do usuário descreve comportamento **planejado** e avisa isso no topo. Só vira verdade depois de {{I1}}.

## Ordem sugerida
{{I4}} REUSE, {{I3}} registro de testes, {{I1}} validar o guia (depende da primeira ISO), {{I5}} comunidade, {{I2}} inglês, {{I6}} site.

## Riscos
- Documentação defasada é pior que nenhuma. Cada PR que muda comportamento deve atualizar o texto correspondente (já exigido no `CONTRIBUTING.md`).
