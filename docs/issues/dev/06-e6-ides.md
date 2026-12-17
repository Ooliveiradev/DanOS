---
key: E6
size: S
---
**Épico:** {{EE}}
**Dependências:** {{E5}}, {{B2}}

## Problema
Quem desenvolve quer o editor ou a IDE favorita em poucos cliques e, no Ubuntu, a forma padrão de instalar muitos deles é o Snap, que o DanOS não usa. É preciso mostrar o caminho certo, sem inventar um canal de distribuição próprio.

## Escopo
Documentação e atalhos para instalar IDEs e editores populares pelos canais **oficiais** de cada projeto, sem Snap. Não distribuímos nem empacotamos esses programas.

## Especificação
Para cada ferramenta, registrar o canal oficial **verificado na data da redação**, a forma de atualização e a licença:
| Ferramenta | Canais a verificar |
|---|---|
| Visual Studio Code | Repositório APT oficial da Microsoft, ou Flatpak |
| VSCodium | Repositório APT do projeto, ou Flatpak |
| IDEs da JetBrains | Flatpak ou o instalador oficial da JetBrains |
| Neovim, Kate | Já incluídos ou no arquivo do Ubuntu |
| Zed, Sublime Text, etc. | Conforme o canal oficial de cada um |

Regras:
- Fonte externa de `apt` só com chave verificada por impressão digital, e arquivo em `/etc/apt/keyrings/` com `Signed-By`.
- Registrar em `THIRD-PARTY.md` que o DanOS **não** distribui o software.
- Nenhum item recomendado deve exigir Snap.
- Integrar ao `danos-dev` ({{E4}}) como stacks "IDEs", quando existir.

## Tarefas
- [ ] Verificar os canais oficiais atuais e anotar a data da conferência
- [ ] Escrever `docs/guia-ides.md` com passo a passo
- [ ] Testar cada instalação em máquina limpa
- [ ] Entrada de menu "Instalar uma IDE" que abre o guia ou o Discover (opcional)

## Critérios de aceite
- [ ] Cada IDE do guia instalada e iniciada em VM
- [ ] Guia com a data da última verificação
