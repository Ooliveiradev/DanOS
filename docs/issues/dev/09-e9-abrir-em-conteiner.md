---
key: E9
size: L
---
**Épico:** {{EE}}
**Requisitos:** RF25
**Dependências:** {{E4}}, {{E2}}

## Problema
Dev containers e ambientes isolados por projeto são comuns, e sistemas concorrentes oferecem atalhos para abrir uma pasta direto no ambiente certo. É um diferencial, mas só vale depois de a base de contêineres estar sólida.

## Escopo
Uma ação "Abrir terminal no ambiente do projeto" no gerenciador de arquivos, ligada ao Distrobox. Prioridade baixa, depois do restante do épico.

## Especificação (a refinar depois de {{E4}})
- **Menu de contexto do Dolphin** (*service menu*): "Abrir no ambiente de desenvolvimento". O caminho de instalação do *service menu* no KDE Frameworks 6 deve ser **confirmado** na documentação do KDE (no Plasma 5 era `kservices5/ServiceMenus`).
- **Descoberta do ambiente:** arquivo opcional `.danos-env` na raiz do projeto com o nome do contêiner Distrobox ou da imagem. Sem arquivo: pergunta ao usuário e oferece criar.
- **Ação:** abre o Konsole executando `distrobox enter <nome>` com o diretório do projeto como atual.
- **Segurança:** o arquivo `.danos-env` só lista nome de ambiente, nunca comandos. A ação nunca executa conteúdo do repositório automaticamente.
- **Compatibilidade futura:** avaliar leitura de `devcontainer.json` em uma issue posterior, sem prometer aqui.

## Tarefas
- [ ] Confirmar o caminho do *service menu* e escrever o arquivo `.desktop`
- [ ] Formato e leitura de `.danos-env`
- [ ] Testes em VM com Distrobox
- [ ] Documentar

## Critérios de aceite
- [ ] Clique direito em uma pasta abre o terminal dentro do contêiner indicado
- [ ] Sem `.danos-env`, a ação orienta sem falhar
- [ ] Nenhum comando do repositório é executado sem ação do usuário
