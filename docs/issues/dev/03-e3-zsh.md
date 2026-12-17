---
key: E3
size: S
---
**Épico:** {{EE}}
**Requisitos:** RF20, RF22
**Dependências:** {{E1}}

## Problema
O shell é a interface principal de quem desenvolve. Um `zsh` bem configurado de fábrica (histórico, completar, prompt útil) impressiona, mas não deve exigir *frameworks* pesados nem mudar o comportamento de scripts do sistema.

## Dados verificados (24.04 e 26.04)
Existem: `zsh` (5.9), `zsh-autosuggestions` (0.7), `zsh-syntax-highlighting` (0.7 e 0.8), `fzf`, `zoxide`, `bat`, `eza`, `direnv`. `starship` existe **só no 26.04** (1.22). A configuração de referência do Kubuntu define `user.shell: /bin/bash`.

## Decisões
1. **Shell de login do usuário:** `zsh` para o usuário criado pelo instalador (`users.conf`, campo `user.shell`). `root` e contas de sistema mantêm `bash`. Scripts continuam com `#!/bin/sh` e `#!/usr/bin/env bash`, sem depender do `zsh`.
2. **Prompt:** simples e rápido, definido em `zshrc` do `/etc/skel`. `starship` (só no 26.04) é opcional, sem exigir. Padrão: prompt próprio com usuário, diretório, ramo do Git e código de saída, sem *plugins* lentos.
3. **Plugins:** `zsh-autosuggestions` e `zsh-syntax-highlighting` dos pacotes do Ubuntu, carregados de `/usr/share/`. Sem Oh My Zsh.
4. **Atalhos:** histórico com `fzf` (Ctrl+R), navegação com `zoxide` (`z`), `ls` colorido (`eza` ou o `ls` com cores).

## Especificação
- `/etc/skel/.zshrc` com: histórico grande e compartilhado, `compinit` com cache, aliases (`fd`, `bat`, `ll`), carregamento condicional dos plugins (só se o arquivo existir), integração `fzf` e `zoxide` condicional.
- Tempo de inicialização do shell abaixo de 100 ms em máquina de referência (medir com `time zsh -i -c exit`).
- Konsole abre `zsh` como padrão (perfil de {{C5}}).
- `bash` mantém `.bashrc` equivalente para quem trocar.

## Tarefas
- [ ] `.zshrc` e `.bashrc` em `/etc/skel` (pacote `danos-defaults`, {{A9}})
- [ ] `user.shell` no `users.conf` ({{D2}})
- [ ] Medir o tempo de inicialização e registrar
- [ ] Teste: scripts de sistema não são afetados
- [ ] Documentar como voltar ao `bash` (`chsh -s /bin/bash`)

## Critérios de aceite
- [ ] Primeiro terminal já tem histórico, sugestões, realce e prompt com Git
- [ ] `zsh -i -c exit` abaixo de 100 ms
- [ ] `bash` continua utilizável
