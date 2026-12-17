---
key: B6
size: M
---
**Épico:** {{EB}}
**Requisitos:** RF35
**Dependências:** {{B1}}

## Problema
O usuário precisa receber correções de segurança sem esforço, sem ser obrigado a reiniciar no meio do trabalho e sem atualizações automáticas que o surpreendam.

## Dados verificados (24.04 e 26.04)
Existem: `plasma-discover`, `plasma-discover-notifier`, `plasma-discover-backend-flatpak`, `plasma-discover-backend-fwupd`, `packagekit`, `fwupd` e `unattended-upgrades`. `packagekit-tools` existe no 24.04 e **não** no 26.04.

## Especificação
- **Discover** como central de atualizações, com o notificador `plasma-discover-notifier` ativo e backends de Flatpak e firmware (`fwupd`).
- **Sem reinício forçado:** atualizações aplicadas com o sistema em uso. O Discover avisa quando um reinício é recomendado. Não usar atualização "offline" que obrigue reiniciar, a menos que o usuário escolha.
- **Segurança automática (opcional):** `unattended-upgrades` configurado **apenas** para o canal de segurança (`${distro_id}:${distro_codename}-security`), desligado por padrão. O usuário liga nas Configurações. Confirmar o texto exato do arquivo `50unattended-upgrades` na base.
- **Firmware:** o `fwupd` apresenta atualizações no Discover. Para Secure Boot e `dbx`, ver {{N7}}.
- **Origem dos pacotes:** apenas repositórios do Ubuntu, da Mozilla ({{B2}}) e do DanOS ({{A8}}). Nada além disso por padrão.
- **Privacidade:** sem envio de relatórios. Ver {{F1}}.

## Tarefas
- [ ] Configurar o Discover e o notificador no painel
- [ ] Configurar `unattended-upgrades` (desligado por padrão) e a opção nas Configurações
- [ ] Definir a frequência de verificação (padrão diário) sem consumir bateria
- [ ] Teste T-SYS-03 em VM com pacotes desatualizados propositalmente
- [ ] Documentar atualizações no guia do usuário

## Critérios de aceite
- [ ] T-SYS-03 passa: Discover mostra e aplica atualizações sem reinício forçado
- [ ] Com a opção ligada, apenas atualizações de segurança são aplicadas sozinhas
- [ ] Nenhum serviço de relatório está ativo
