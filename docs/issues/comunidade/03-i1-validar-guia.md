---
key: I1
size: M
---
**Épico:** {{EI}}
**Dependências:** {{A1}}, {{D2}}

## Problema
`docs/09-guia-usuario.md` foi escrito antes de existir qualquer ISO e diz isso no topo. Cada comando, nome de menu e caminho precisa ser executado e conferido, ou o guia induz a erro.

## Escopo
Validar o guia inteiro contra uma ISO real, corrigir o texto e remover o aviso de status.

## Especificação
- **Método:** em VM limpa, seguir o guia **literalmente**, sem conhecimento prévio. Cada passo recebe: executou como descrito, executou com ajuste (anotar o ajuste), ou não funcionou (abrir issue).
- **Itens a conferir:** gravação do pendrive (`dd`, balenaEtcher, Ventoy: links, comandos e opções); menu de boot; instalação; nomes reais dos menus (Configurações, Discover, Konsole); `danos-appearance`; ferramentas de desenvolvimento ({{E1}}); atualizações; privacidade ({{F1}}); problemas comuns.
- **Capturas de tela:** substituir descrições por imagens, em `docs/img/`, nos dois temas.
- **Links externos:** verificar cada um na data da revisão, anotar a data.
- **Pessoa de fora:** idealmente, uma pessoa que não participou do projeto segue o guia e relata onde travou.

## Tarefas
- [ ] Roteiro de validação com uma linha por passo do guia
- [ ] Executar em VM UEFI e BIOS
- [ ] Corrigir o texto e acrescentar capturas
- [ ] Verificar links externos e anotar a data
- [ ] Remover o aviso "não foi compilado nem testado"
- [ ] Teste com uma pessoa externa

## Critérios de aceite
- [ ] Todos os passos executados com sucesso ou convertidos em issues
- [ ] Aviso de status removido
- [ ] Guia aponta para o local real de download ({{A12}})
