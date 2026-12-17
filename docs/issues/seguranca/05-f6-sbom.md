---
key: F6
size: L
---
**Épico:** {{EF}}
**Requisitos:** RNF08
**Dependências:** {{A1}}, {{A10}}

## Problema
Quem instala o DanOS merece saber exatamente o que está na imagem, com versões e licenças. Isso também é útil para conformidade e para responder a vulnerabilidades ("estou afetado?").

## Dados verificados
`syft`, `trivy`, `cyclonedx-python` e `spdx-tools` **não existem** nos arquivos do 24.04 e do 26.04. Existem `reuse` (2.1 e 5.0), `diffoscope` e `gitleaks`. O manifesto de pacotes (`dpkg-query`) já é necessário em {{A10}}.

## Opções
| Opção | Prós | Contras |
|---|---|---|
| **A. Script próprio** a partir do `dpkg` e dos `copyright` | Sem dependência externa, controle total | Esforço para ler licenças (arquivos `copyright` no formato DEP-5) |
| B. Binário do `syft` baixado da release oficial | Pronto e completo | Dependência externa: exige hash e assinatura verificados no script |
| C. Só o manifesto de pacotes, sem SBOM formal | Trivial | Não é formato padrão |

**Proposta:** começar com C (já feito por {{A10}}), evoluir para A.

## Especificação
- Formato: **SPDX 2.3 em JSON** (alinha com o ecossistema REUSE/SPDX do projeto). CycloneDX fica como avaliação futura.
- Conteúdo: cada pacote Debian (nome, versão, arquitetura, origem, licença declarada), os arquivos próprios do DanOS (com a licença do `REUSE.toml`) e o hash da ISO.
- Licença de cada pacote: ler `/usr/share/doc/<pacote>/copyright` e registrar `NOASSERTION` quando não for possível determinar. **Nunca inventar** licença.
- Gerar no CI a cada release e anexar à Release, com assinatura ({{F4}}).
- **Manter a legalidade:** os arquivos `copyright` devem permanecer na imagem, mesmo que {{H4}} corte documentação.

## Tarefas
- [ ] Script `scripts/gen-sbom.py` (Python 3) com testes sobre um conjunto pequeno de pacotes
- [ ] Parser básico de `copyright` (DEP-5) com fallback `NOASSERTION`
- [ ] Validação do JSON contra o esquema do SPDX
- [ ] Integrar ao fluxo de release ({{A5}} e `docs/08-releases.md`)
- [ ] Documentar como consultar o SBOM de uma release

## Critérios de aceite
- [ ] SBOM de uma ISO de teste lista todos os pacotes instalados
- [ ] Pacotes sem licença identificável aparecem como `NOASSERTION`
- [ ] Arquivo validado e anexado à release
