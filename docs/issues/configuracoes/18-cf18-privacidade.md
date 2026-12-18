---
key: CF18
parent: ECF
title: Página Privacidade do DanOS: estado dos coletores e desligar tudo
labels: type: feature | area: security | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF18, RNF06, RF26 (tarefa RF26-30).
**Dependências:** {{CF22}}, {{CF02}}, {{F1}}

> **Ajuste R8-1 (ADR 0005):** a página é do app de Configurações ({{CF22}}), na página "Privacidade e segurança", que a {{CF34}} estende (firewall, bloqueio, permissões e criptografia). O arquivo declarativo de coletores vive em `settings/pages/privacidade/coletores.json` (caminho **provisório**, segue a estrutura do {{CF22}}), no lugar de `kcm/privacidade/`.

## Problema
"Nenhuma telemetria" (RNF06) é uma promessa. O usuário precisa poder **ver** que ela é cumprida, em uma página só, e desligar sozinho qualquer coletor que apareça depois (por exemplo, numa atualização).

## Dados verificados
Fonte: lista `kcm_*` extraída do `Contents-amd64` do `resolute` (pesquisa de 2026-12-17) e `docs/issues/seguranca/02-f1-telemetria.md`.
- `kcm_feedback` existe no pacote `plasma-workspace` (KUserFeedback do KDE, coleta de uso).
- `kcm_whoopsie` existe no pacote `kde-config-whoopsie` 15.10ubuntu6 (relatórios de erro do Ubuntu). **Atenção:** o plugin está em `usr/lib/x86_64-linux-gnu/qt5/plugins/` e o pacote depende de bibliotecas `libkf5*` e `libqt5*`, ou seja, é um módulo **Qt 5/KF5**. Se o `systemsettings` 6.6 o carrega **não foi verificado**.
- A {{F1}} é a auditoria que decide o que é removido da imagem (`ubuntu-report`, `popularity-contest`, `whoopsie`, `apport`, `motd-news-config`). Se `whoopsie` for removido, o módulo dele some.
- **A confirmar:** onde cada coletor guarda o estado (por exemplo, arquivo de configuração do KUserFeedback, serviços `systemd` de relatórios) e como desligá-lo sem privilégios de administrador.

## Escopo
Uma página que lista cada coletor conhecido com seu **estado real** (ligado, desligado, ausente), mostra o motivo e oferece "Desligar tudo".

## Fora de escopo
A auditoria de tráfego (é da {{F1}}). Remover pacotes. Permissões de aplicativos Flatpak (já existem em `kcm_app-permissions`, a confirmar na pergunta 11).

## Especificação
- **Lista de coletores:** arquivo declarativo em `settings/pages/privacidade/coletores.json` (caminho provisório) (`id`, nome pt-BR e en-US, como ler o estado, como desligar). Cada entrada traz o comando exato, **sem shell** (lista de argumentos).
- **Estados:** `ligado`, `desligado`, `ausente` (pacote não instalado) e `desconhecido` (falha na leitura). Qualquer falha de leitura aparece como `desconhecido`, nunca como `desligado`.
- **Desligar tudo:** desliga os coletores `ligado` e relê o estado. Só ações que não pedem administrador na primeira versão; as que pedem aparecem com aviso e ação separada **[decisão do DanOSeiro antes de implementar]**.
- **Sem rede:** a página não faz nenhuma requisição de rede nem abre link externo automaticamente (RNF06).
- **Pergunta 9 (em aberto):** esconder as páginas de coleta do KDE ou mostrá-las desligadas. Esta issue **mostra** o estado dentro da página própria e não esconde nada; a decisão do dono muda só um indicador de configuração.
- Textos por `i18n()` em pt-BR e en-US.

## Tarefas
- [ ] Levantar, no Plasma real, onde cada coletor guarda estado e como desligá-lo (ver {{F1}})
- [ ] Esquema e validação do `coletores.json`, com testes
- [ ] Leitura de estado com os quatro estados, falhas tratadas como `desconhecido`
- [ ] Botão "Desligar tudo" com releitura
- [ ] Texto da página: o que cada coletor envia, e onde isso está documentado (`docs/privacidade.md` da {{F1}})
- [ ] Teste em Plasma real ({{CF04}}) e teste unitário com coletores simulados

## Critérios de aceite
- [ ] Com um coletor simulado ligado, a página mostra "ligado"; "Desligar tudo" muda para "desligado" e a releitura confirma (teste automatizado)
- [ ] Pacote ausente aparece como "ausente"; falha de leitura aparece como "desconhecido", nunca como "desligado" (testes)
- [ ] A página não gera tráfego de rede (captura em 60 s com a página aberta: nenhuma conexão de saída aberta pelo processo do módulo, atribuída por PID)
- [ ] Nenhuma entrada de `coletores.json` usa shell (revisão e teste do esquema)
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
- Pergunta 9: mostrar ou esconder as páginas de coleta do KDE.
- Linguagem do aviso de privacidade e uso de ícones de estado (cores de sucesso e aviso de `design/tokens.json` só se o dono aprovar; provisório).
- Se a página fica em "Contas e Segurança" (nome provisório).

## Riscos
- Dar falsa sensação de privacidade se a leitura de estado estiver errada. Mitigação: falha vira "desconhecido" e a {{F1}} confirma por captura de tráfego.
- O módulo Qt 5 `kcm_whoopsie` não carregar no Plasma 6. Mitigação: esta página não depende dele, só lê o estado do serviço.
- Dependência da {{F1}}: sem o inventário final, a lista inicial é parcial. Mitigação: começar com os itens do inventário atual e acrescentar conforme a {{F1}} concluir.
