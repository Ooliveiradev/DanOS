---
key: B1
size: M
---
**Épico:** {{EB}}
**Requisitos:** RF02
**Dependências:** {{A1}}

## Problema
A ISO precisa iniciar sozinha no desktop live, sem tela de login e sem senha, para que o usuário teste o sistema e instale. O sistema instalado, ao contrário, não pode manter esse comportamento ({{B8}}).

## Escopo
Configurar a sessão live: usuário, login automático, sessão Wayland, atalho de instalação e ajustes de energia.

## Especificação
- **Login automático só na sessão live:** arquivo `/etc/sddm.conf.d/` com `[Autologin]`, `User=<usuário live>` e `Session=<arquivo da sessão Wayland do Plasma>`. O nome do arquivo de sessão deve ser **confirmado** em `/usr/share/wayland-sessions/` da base escolhida. No 26.04 a sessão vem do pacote `plasma-session-wayland`.
- **Usuário live:** sem senha. Criado pelo mecanismo de live da ferramenta escolhida em {{A11}} (por exemplo, o `casper`, que existe nas duas bases: 1.498 e 26.04.2).
- **Desktop live:** atalho "Instalar DanOS" na área de trabalho e no painel. Confirmado no CI (R9-3, #11): o atalho é `kubuntu-calamares.desktop` (de `calamares-settings-kubuntu`), com o nome trocado para "Install DanOS" pelo hook `0130-marca`. A tela de boas-vindas do Kubuntu (`kubuntu-installer-prompt`) foi removida por decisão do dono, então o live abre direto no Plasma, sem escolha de idioma e rede antes do desktop.
- **Energia e bloqueio:** desativar bloqueio de tela, suspensão e proteção de tela na sessão live, para que a instalação não seja interrompida.
- **Mensagens:** aviso discreto, na primeira tela, de que se trata de uma sessão de teste e de que alterações não persistem.
- **Idioma:** seguir o idioma escolhido no menu de boot ({{B5}}).
- **Sem rede obrigatória:** a sessão live deve iniciar sem internet.

## Tarefas
- [ ] Definir o usuário live e a configuração do `sddm` conforme a ferramenta de {{A11}}
- [ ] Atalho de instalação no desktop e no painel
- [ ] Ajustes de energia e bloqueio específicos do live (em arquivo separado, que não vai para o sistema instalado)
- [ ] Teste: boot em QEMU UEFI e BIOS chega ao desktop sem interação ({{A3}})
- [ ] Documentar como o live difere do sistema instalado

## Critérios de aceite
- [ ] T-BLD-03 passa
- [ ] O desktop live aparece sem tela de login e sem pedido de senha
- [ ] Os arquivos de configuração do live ficam em um local único, facilitando {{B8}}
