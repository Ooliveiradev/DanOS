---
key: E8
size: M
---
**Épico:** {{EE}}
**Dependências:** {{E1}}

## Problema
A primeira configuração de um desenvolvedor sempre repete: nome e e-mail do Git, chave SSH, agente, GPG para assinar commits e armazenamento seguro de senhas. Cada passo mal feito vira frustração ou um risco (chave sem senha, agente exposto).

## Dados verificados (24.04 e 26.04)
Existem: `git`, `openssh-client`, `gnupg`, `gpg-agent`, `ksshaskpass`, `pinentry-qt`, `pinentry-gnome3`, `kleopatra`, `kwalletmanager`, `ssh-askpass`, `keychain`, `libpam-kwallet5`, `yubikey-manager`, `libfido2-1` e `gh` (35 MiB). `git-credential-libsecret` **não existe** como pacote separado nos arquivos consultados.

## Escopo
Um assistente simples, e a integração do KWallet com o agente SSH. **Não** é um gerenciador de senhas.

## Especificação
- **`danos-git-setup`:** pergunta nome e e-mail, grava em `git config --global`, gera uma chave SSH **Ed25519 com senha**, mostra a chave pública e abre o link para adicioná-la ao GitHub e ao GitLab.
- **Agente SSH:** `ssh-agent` iniciado pela sessão de usuário e integrado ao KWallet com `ksshaskpass` (`SSH_ASKPASS`). Testar o fluxo no Plasma 6. Verificar se o `ssh-agent` já tem unidade `systemd` de usuário na base.
- **GPG:** `pinentry-qt` como padrão (`gpg-agent.conf`), assinatura de commits opcional, com opção no assistente. Interface gráfica: `kleopatra` sob demanda.
- **Credenciais HTTPS:** confirmar a opção de *credential helper* disponível sem `git-credential-libsecret` (por exemplo, `gh auth setup-git` ou o helper do KWallet).
- **Segurança:** nunca gerar chave sem senha por padrão. Permissões corretas em `~/.ssh` (700) e chaves (600). Sem `ssh` server ativo (o `openssh-server` não é instalado por padrão).
- **Chaves de hardware:** `yubikey-manager` e `libfido2-1` ficam sob demanda ({{E4}}).

## Tarefas
- [ ] Spike do agente SSH com o KWallet no Plasma 6, em VM e hardware real
- [ ] Script `danos-git-setup` com testes de arquivos gerados em diretório temporário
- [ ] Configuração padrão de `gpg-agent` e `pinentry-qt`
- [ ] Verificar helpers de credencial HTTPS e documentar a opção recomendada
- [ ] Documentar no guia, com os cuidados de segurança

## Critérios de aceite
- [ ] Do zero a um `git clone git@...` sem digitar a senha da chave a cada vez (desbloqueio uma vez por sessão)
- [ ] Commit assinado verificável
- [ ] Nenhuma chave sem senha criada
