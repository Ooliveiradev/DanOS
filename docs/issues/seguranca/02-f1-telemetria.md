---
key: F1
size: M
---
**Épico:** {{EF}}
**Requisitos:** RNF06
**Dependências:** {{A3}}

## Problema
"Sem telemetria" é uma promessa do produto. Ela só vale se for **verificada**: o Ubuntu traz componentes que contatam serviços externos, e o Firefox e o KDE têm seus próprios mecanismos.

## Inventário inicial (a confirmar no sistema real)
| Componente | Pacote (existe em 24.04 e 26.04) | Comportamento esperado a confirmar |
|---|---|---|
| Relatório de hardware | `ubuntu-report` | Envia dados de hardware se o usuário aceitar |
| Relatório de falhas | `apport`, `whoopsie` | Envia relatórios de falha à Canonical se habilitado |
| Estatística de uso de pacotes | `popularity-contest` | Envia lista de pacotes se ativado |
| Notícias no terminal | `motd-news-config` | Busca mensagens em servidor externo |
| Avisos do Pro e do `apt` | `ubuntu-pro-client` | Pode consultar serviços da Canonical |
| Teste de conectividade | `network-manager-config-connectivity-ubuntu` | Requisições periódicas a um endereço da Canonical |
| Metadados de firmware | `fwupd` | Baixa metadados do LVFS (necessário, documentar) |
| Telemetria do navegador | Firefox ({{B2}}) | Dados técnicos e de uso da Mozilla |
| Feedback do KDE | KUserFeedback | Deve estar desligado por padrão; confirmar |

## Escopo
1. Descobrir o que o sistema contata sozinho.
2. Remover ou desligar o que não for essencial, sem quebrar a função do sistema.
3. Publicar a lista final de destinos e o motivo de cada um.

## Especificação
- **Captura:** instalar o DanOS em VM, deixar 30 minutos ocioso após o primeiro login e 10 minutos em uso normal, capturando com `tcpdump` na interface virtual. Listar destinos DNS e IP.
- **Firefox:** definir `policies.json` do Firefox para desligar a telemetria (política `DisableTelemetry`), confirmando o nome da política na documentação da Mozilla.
- **Conectividade:** decidir entre manter a verificação do NetworkManager (aponta para a Canonical) ou desligá-la (perde detecção de portal cativo). Se mantida, documentar.
- **Pacotes:** remover `ubuntu-report`, `popularity-contest`, `whoopsie`, `apport` e `motd-news-config` da imagem, se nada depender deles (verificar dependências reversas).
- **Documento público:** `docs/privacidade.md` com tabela "destino, motivo, como desligar".

## Tarefas
- [ ] Captura de tráfego em VM e análise por destino
- [ ] Dependências reversas dos pacotes de relatório
- [ ] Remover ou configurar cada item, com justificativa
- [ ] `policies.json` do Firefox e teste
- [ ] Teste automatizado: lista de destinos permitidos no CI de boot ({{A3}}), alerta se surgir destino novo
- [ ] Escrever `docs/privacidade.md`

## Critérios de aceite
- [ ] T-SYS-04: em 10 minutos ocioso, tráfego só para os repositórios `apt` e destinos documentados
- [ ] Nenhum pacote de relatório de falhas ou estatísticas na imagem
- [ ] `docs/privacidade.md` publicado e conferido por captura
