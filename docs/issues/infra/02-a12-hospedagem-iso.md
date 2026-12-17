---
key: A12
parent: EA
title: Definir onde hospedar as ISOs (limite de 2 GiB por arquivo em Releases)
labels: type: docs | area: ci | priority: high | status: needs-decision
milestone: 0
size: M
---
**Épico:** {{EA}}
**Requisitos:** RNF02, RF01
**Dependências:** {{A11}}

## Problema
A documentação do GitHub informa que cada arquivo anexado a uma Release deve ter **menos de 2 GiB** (sem limite no total nem na banda). A meta de tamanho da ISO é de até 3,5 GiB (RNF02). Uma ISO típica de desktop com Plasma não cabe como anexo único. `docs/08-releases.md` assume Releases do GitHub para tudo.

## Escopo
Decidir onde as ISOs ficam, como o usuário as baixa e como verifica a integridade, sem perder a rastreabilidade com a tag da release.

## Alternativas
| Alternativa | Prós | Contras |
|---|---|---|
| ISO menor que 2 GiB | Resolve tudo no GitHub | Pode forçar cortar pacotes; conflita com "pronto para desenvolver". |
| Arquivo dividido em partes (`.part1`, `.part2`) | Fica no GitHub | Experiência ruim, exige montar e verificar. |
| Hospedagem externa de binários (armazenamento de objetos com CDN, ou SourceForge) | Sem limite de 2 GiB | Custo (ou dependência de terceiro) e conta a manter. |
| BitTorrent com *web seed* | Reduz a carga em quem hospeda | Exige seed confiável e instruções ao usuário. |
| Espelhos de terceiros (universidades) | Gratuito e rápido no Brasil | Depende de aceitação do projeto, só viável com tração. |

A Release do GitHub continua carregando: notas, `SHA256SUMS`, assinatura, SBOM e **links** para os arquivos grandes.

## Tarefas
- [ ] Medir o tamanho real da primeira ISO ({{A1}}) e decidir se um corte de pacotes é aceitável
- [ ] Levantar custo e limites de pelo menos 3 opções externas, com preço atual conferido no site de cada uma
- [ ] Definir o fluxo: o CI gera a ISO, calcula o hash, envia ao destino e atualiza a Release
- [ ] Definir como segredos de upload são guardados (segredo de ambiente com aprovação, nunca disponível a PRs de forks)
- [ ] Atualizar `docs/08-releases.md` e `docs/09-guia-usuario.md` com o novo caminho de download
- [ ] Registrar a decisão em um ADR

## Critérios de aceite
- [ ] Decisão registrada, com custo mensal estimado
- [ ] Um arquivo de teste de pelo menos 3 GiB sobe e baixa pelo caminho escolhido, com hash conferido
- [ ] Guia do usuário aponta o local correto de download

## Segurança
O token de publicação só pode ser usado por jobs de `main` ou de tags, com ambiente protegido. Nenhum job disparado por PR de fork pode ler esse segredo.
