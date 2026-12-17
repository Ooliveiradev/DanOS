---
key: I6
size: L
---
**Épico:** {{EI}}
**Dependências:** {{C12}}, {{A12}}, {{F4}}

## Problema
O DanOS precisa de uma página pública onde o usuário entende o produto, baixa a ISO com segurança e encontra a documentação. O download verificado (hash e assinatura) é o ponto mais sensível.

## Dados verificados
`hugo` (0.123.7 e 0.154.5) e `mkdocs` (1.5.3 e 1.6.1) existem nas duas bases, e `po4a` também. O site pode ser gerado no CI com ferramentas do arquivo do Ubuntu, de versão conhecida. As actions de publicação no GitHub Pages **do próprio GitHub** são compatíveis com nossa lista de actions permitidas, mas os nomes e versões exatos devem ser conferidos na hora da implementação. Os limites de tamanho e banda do GitHub Pages devem ser **conferidos** na documentação do GitHub.

## Escopo
Site estático, rápido, sem rastreadores, em pt-BR e en-US.

## Especificação
- **Páginas:** início (proposta de valor e capturas), recursos, download, documentação (guia, FAQ), privacidade ({{F1}}), como contribuir, governança ({{I5}}).
- **Download:** link para a ISO conforme {{A12}}, hash SHA-256, assinatura e **impressão digital da chave** de release ({{F4}}), com as instruções de verificação. Sem botão de download direto sem esse bloco.
- **Privacidade:** sem Google Analytics e sem CDN de terceiros. Fontes (Inter) servidas localmente, imagens otimizadas. Se houver métricas, usar solução auto-hospedada ou agregada e documentar.
- **Acessibilidade e desempenho:** contraste AA, navegação por teclado, páginas leves (meta de poucos centenas de KiB).
- **Identidade:** logo e paleta de {{C12}} e `design/tokens.json` ({{C1}}).
- **Domínio:** decidir entre `github.io` e domínio próprio, e registrar custo. O domínio só depois da busca de marca ({{C12}}).
- **Segurança do site:** HTTPS obrigatório, cabeçalhos aplicáveis em Pages, conteúdo gerado só por CI a partir de `main`.

## Tarefas
- [ ] Escolher o gerador (`hugo` ou `mkdocs`) e registrar o motivo
- [ ] Estrutura do site e tema com os tokens do DanOS
- [ ] Páginas e textos em pt-BR e en-US
- [ ] Bloco de download com verificação, depois de {{A12}} e {{F4}}
- [ ] Workflow de publicação com permissões mínimas
- [ ] Teste de acessibilidade e de desempenho (Lighthouse ou equivalente), e verificação de ausência de requisições a terceiros

## Critérios de aceite
- [ ] Site publicado, sem requisições a domínios de terceiros
- [ ] Download com hash, assinatura e impressão digital visíveis
- [ ] Acessibilidade e desempenho dentro dos limites definidos
