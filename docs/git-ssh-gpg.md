# Git, SSH e GPG (issue #60)

O DanOS traz `danos-git-setup`, um assistente que deixa Git, chave SSH e (opcionalmente) assinatura GPG prontos na primeira sessão. Não é um gerenciador de senhas.

Requisitos: RF20 (ferramentas de desenvolvimento) e RNF06 (sem telemetria). Não há RF próprio para este tema.

## Uso
```sh
danos-git-setup                      # pergunta nome, e-mail e se quer assinar com GPG
danos-git-setup --name "Ana" --email ana@exemplo.com --gpg
danos-git-setup --no-open            # não abre o navegador
```
O assistente:
1. grava `user.name` e `user.email` em `git config --global`;
2. cria `~/.ssh/id_ed25519` (Ed25519) e **pede uma senha**. Chave sem senha é recusada e apagada, com até 3 tentativas;
3. mostra a chave pública e abre as páginas do GitHub e do GitLab para colá-la;
4. com `--gpg`: cria uma chave GPG de assinatura (Ed25519, 2 anos, com senha), liga `commit.gpgsign` e mostra a chave pública para o GitHub e o GitLab.

Chaves que já existem **nunca são trocadas**. Se uma delas não tiver senha, o assistente avisa e mostra o comando para protegê-la (`ssh-keygen -p -f ~/.ssh/id_ed25519` ou `gpg --edit-key <chave> passwd`).

## Como funciona o agente SSH
| Peça | Arquivo na ISO |
|---|---|
| Agente de usuário no socket `$XDG_RUNTIME_DIR/danos-ssh-agent.socket` | `usr/lib/systemd/user/danos-ssh-agent.service`, habilitado por `systemctl --global enable` no hook `0110-git-ssh-gpg.hook.chroot` |
| `SSH_AUTH_SOCK`, `SSH_ASKPASS=ksshaskpass`, `SSH_ASKPASS_REQUIRE=prefer` (a janela aparece também para pedidos feitos no terminal) | `etc/xdg/plasma-workspace/env/50-danos-ssh-agent.sh` (lido pelo `startplasma`, que também procura em `XDG_CONFIG_DIRS`) |
| `AddKeysToAgent yes` | `etc/ssh/ssh_config.d/50-danos.conf` |
| Serviço de segredos `org.freedesktop.secrets` (o que o `ksshaskpass` usa para lembrar a senha) | `usr/share/dbus-1/services/org.freedesktop.secrets.service` (ativador D-Bus que inicia o `/usr/bin/ksecretd`) e `etc/xdg/kwalletrc` (carteira ligada), conferidos pelo hook `0240-segredos.hook.chroot` |

Fluxo: no primeiro `ssh`, `git clone git@...` ou `git push`, o `ksshaskpass` abre uma janela pedindo a senha da chave. A chave entra no agente e fica desbloqueada até o fim da sessão. Se você marcar a opção de lembrar, a senha vai para o KWallet e as próximas sessões desbloqueiam sem digitar, desde que o KWallet abra no login (PAM, com a mesma senha da conta). Caso contrário, ele pede a senha da carteira uma vez por sessão.

## Serviço de segredos (KWallet) e o "lembrar a senha"
O `ksshaskpass` guarda a senha pelo QtKeychain, que fala com o nome D-Bus `org.freedesktop.secrets` (API Secret Service). No Plasma 6.6 do Kubuntu 26.04 o pacote `kwallet6` traz o `/usr/bin/ksecretd`, que registra esse nome quando roda (`kwalletrc`, grupo `[org.freedesktop.secrets]`, `apiEnabled` já é `true` por padrão), mas só entrega ativadores D-Bus para `org.kde.kwalletd5/6`, `org.kde.secretservicecompat` e o portal. Nenhum é para `org.freedesktop.secrets`, e o PAM só inicia o `ksecretd` no login com senha. O resultado, medido na VM (issue #60, passo 4): o `ksshaskpass` mostrava `The name org.freedesktop.secrets was not provided by any .service files` e a senha não era guardada.

O teste de boot da ISO mostrou uma segunda causa: o pacote `kubuntu-default-settings` traz `/usr/share/kubuntu-default-settings/kf5-settings/kwalletrc` com `[Wallet] Enabled=false`, e essa pasta está no `XDG_CONFIG_DIRS` da sessão. Com ele o `ksecretd` sobe, vê a carteira desligada e sai com código 255 sem responder (o mesmo acontecia com o portal `org.freedesktop.impl.portal.desktop.kwallet`).

A correção é só configuração de sistema, sem pacote novo: a ISO leva o ativador `org.freedesktop.secrets.service` (`Exec=/usr/bin/ksecretd`) e `/etc/xdg/kwalletrc` com `[Wallet] Enabled=true`, `[KSecretD] Enabled=true` e `[org.freedesktop.secrets] apiEnabled=true`. `/etc/xdg` vem antes da pasta do Kubuntu no `XDG_CONFIG_DIRS`, então esses valores valem; quem não quiser a carteira desliga no próprio `~/.config/kwalletrc` (`[Wallet]` `Enabled=false`). Efeito colateral: outros apps que guardam senha (por exemplo a senha do Wi-Fi pelo `plasma-nm`) passam a usar o KWallet, como no KDE padrão. O primeiro pedido de senha na sessão (ou o `ksshaskpass` com "Lembrar") inicia o `ksecretd` pelo D-Bus. Na primeira vez o KDE abre o assistente da carteira (`kdewallet`); use a **mesma senha da conta** para ela abrir sozinha nos próximos logins. Com login automático (sessão live) não há senha para o PAM e o KWallet pergunta a senha da carteira uma vez por sessão.

Outro provedor de segredos: se o usuário instalar depois o `gnome-keyring`, o pacote dele traz um `org.freedesktop.secrets.service` no mesmo caminho do ativador da ISO (arquivo que nenhum pacote da base possui), e o dpkg o substitui, então o `gnome-keyring` passa a atender o nome e o KWallet deixa de ser usado para ele. Se o usuário remover esse pacote depois, o arquivo some junto e o nome volta a ficar sem ativador; basta reinstalar o ativador (`/usr/share/dbus-1/services/org.freedesktop.secrets.service` com `Exec=/usr/bin/ksecretd`). Dois ativadores com o mesmo nome em arquivos diferentes quebram a sessão, e o hook `0240` reprova a build nesse caso.

Conferências automáticas: hook `0240-segredos` (reprova a build sem ativador, com `Exec` errado, com nome duplicado, sem o `/etc/xdg/kwalletrc` ligando a carteira e o `ksecretd`, ou com um `kwalletrc` do `/etc/skel` desligando algo), `tests/iso/segredos.bats`, o workflow `secrets-plasma` (sobe o `ksecretd` real numa sessão D-Bus: sem o ativador falha como na VM, com o `kwalletrc` do Kubuntu sai sem responder como na ISO, e com a configuração da ISO `OpenSession` responde) e a sonda `DANOS-SEGREDOS` do teste de boot (ativador na imagem, nome ativável e `OpenSession` na sessão do usuário). O desbloqueio da carteira no login com a senha da conta (PAM) depende de sessão real: roteiro abaixo (passo 4).

Ainda não foi conferido se a base Ubuntu já traz uma unidade de usuário do `ssh-agent`. O DanOS leva a sua, com nome e socket próprios (`danos-ssh-agent`), para não conflitar com uma eventual unidade da base. Conferir na primeira ISO (ver *Roteiro de teste*).

## GPG
- O `pinentry-qt` é o padrão do sistema (`update-alternatives --set pinentry /usr/bin/pinentry-qt` no hook) e, para quem usa o assistente, também fica em `~/.gnupg/gpg-agent.conf` (`pinentry-program`). Se você já tem esse arquivo com `pinentry-program`, ele não é alterado.
- `~/.gnupg` fica com modo 700.
- O `kleopatra` não vem instalado. Para uma interface gráfica: `sudo apt install kleopatra`.
- Verificar um commit: `git log --show-signature -1` ou `git verify-commit HEAD`.

## Credenciais HTTPS
O pacote `git-credential-libsecret` não existe nos arquivos do Ubuntu 24.04 e 26.04 (só o código-fonte, em `/usr/share/doc/git/contrib/credential/libsecret`). Opções:

| Opção | Como | Observação |
|---|---|---|
| **Recomendada: GitHub CLI** | `sudo apt install gh && gh auth login && gh auth setup-git` | Usa token OAuth, sem senha da conta. Cobre `github.com`. O `gh` (35 MiB) **não** vem na ISO. |
| Chave SSH | `git clone git@github.com:...` | Já pronta pelo assistente. Cobre GitHub e GitLab. |
| `ksshaskpass` como `core.askPass` | `git config --global core.askPass ksshaskpass` | Guarda usuário e token no KWallet. **Não validado**: entra no roteiro de teste abaixo. |
| `credential.helper cache` | `git config --global credential.helper 'cache --timeout=3600'` | Só em memória, esquece sozinho. |
| `credential.helper store` | — | **Evite**: grava a senha em texto puro em `~/.git-credentials`. |

Para GitLab por HTTPS use um *personal access token* no lugar da senha.

## Segurança
- Nunca é criada chave sem senha por padrão. A verificação roda depois da criação: SSH com `ssh-keygen -y -P ''` e GPG assinando com `--pinentry-mode error` (só tem sucesso se a chave não tem senha).
- `~/.ssh` com 700 e chaves privadas com 600.
- O `openssh-server` **não** é instalado. O teste automático falha se ele aparecer em alguma lista de pacotes.
- O socket do agente fica em `$XDG_RUNTIME_DIR` (modo 700, só o seu usuário). Evite `ssh -A` (encaminhamento do agente) para máquinas em que você não confia.
- Chaves de hardware (`yubikey-manager`, `libfido2-1`) ficam sob demanda, na issue #56.

## Pacotes adicionados (`dev.list.chroot`)
| Pacote | Por quê | Impacto |
|---|---|---|
| `gnupg`, `gpg-agent` | assinatura de commits (já costumam vir na base; explícitos para não depender disso) | nenhum extra |
| `pinentry-qt` | pedido de senha integrado ao Plasma | pequeno, libs Qt já presentes |
| `ksshaskpass` | pede a senha da chave SSH e guarda no KWallet | pequeno, libs KDE já presentes |
| `kwallet6` | traz o `ksecretd` (serviço `org.freedesktop.secrets`); já vem na base, declarado para não depender disso (#60) | nenhum extra |

## Testes
- Automáticos: `bats tests/gitsetup/` (HOME temporário, sem rede, `ssh-keygen` e `gpg` reais com senha injetada por stubs). Cobrem arquivos gerados, permissões, recusa de chave sem senha, commit assinado e verificável, e a configuração da ISO.
- **Roteiro de teste para o dono** (precisa de ISO instalada ou sessão Plasma 6 em VM e depois em hardware real):
  1. Login novo. `echo $SSH_AUTH_SOCK` mostra `/run/user/<uid>/danos-ssh-agent.socket` e `systemctl --user status danos-ssh-agent` está ativo. Se o `startplasma` não ler `/etc/xdg/plasma-workspace/env`, copiar o script para `/etc/skel/.config/plasma-workspace/env/`.
  2. Na sessão Wayland: `ssh-add -l` responde (sem chaves) e não "Could not open a connection".
  3. `danos-git-setup`, senha forte, adicionar a chave no GitHub. `ssh -T git@github.com` abre a janela do `ksshaskpass`, marcar *lembrar*.
  4. `git clone git@github.com:<seu-repo-privado>` sem pedir a senha de novo. Antes, `busctl --user call org.freedesktop.secrets /org/freedesktop/secrets org.freedesktop.Secret.Service OpenSession sv plain s ""` responde (inicia o `ksecretd`) e `busctl --user list --activatable | grep secrets` lista o nome. Sair e entrar: continua sem pedir (KWallet abre no login com a senha da conta, e a carteira foi criada com ela). Sem o KWallet aberto, ele pergunta a senha da carteira uma vez. Em hardware real, repetir com login por senha (não automático).
  5. `danos-git-setup --gpg`, `git commit --allow-empty -m teste -S`, `git log --show-signature -1` mostra *Good signature*. A janela do `pinentry-qt` aparece.
  6. `gh auth setup-git` e um `git clone https://...` privado; depois testar `core.askPass ksshaskpass` e anotar o resultado aqui.
  7. `ls -ld ~/.ssh ~/.gnupg` (700), `ls -l ~/.ssh/id_ed25519` (600), `ssh-keygen -y -P '' -f ~/.ssh/id_ed25519` falha.
  8. `systemctl status ssh` não encontra o serviço (sem servidor SSH).