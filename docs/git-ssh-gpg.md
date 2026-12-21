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
| Serviço de segredos `org.freedesktop.secrets` (o que o `ksshaskpass` usa para lembrar a senha), **só sob demanda** | `usr/share/dbus-1/services/org.freedesktop.secrets.service` (ativador D-Bus que inicia `/usr/lib/danos/danos-ksecretd`, que liga a carteira só para o `ksecretd` ativado por um app com `usr/share/danos/ksecretd-xdg/kwalletrc`) e `etc/xdg/kwalletrc` (carteira desligada no login), conferidos pelo hook `0240-segredos.hook.chroot` |

Fluxo: no primeiro `ssh`, `git clone git@...` ou `git push`, o `ksshaskpass` abre uma janela pedindo a senha da chave. A chave entra no agente e fica desbloqueada até o fim da sessão. Se você marcar a opção de lembrar, a senha vai para o KWallet e as próximas sessões desbloqueiam sem digitar, e a carteira guarda a senha da chave. A carteira **não abre no login** (decisão do dono): a primeira vez que um app pedir na sessão, o KWallet pergunta a senha da carteira (uma vez por sessão) e o `ksshaskpass` preenche a senha da chave sozinho.

## Serviço de segredos (KWallet) e o "lembrar a senha"
O `ksshaskpass` guarda a senha pelo QtKeychain, que fala com o nome D-Bus `org.freedesktop.secrets` (API Secret Service). No Plasma 6.6 do Kubuntu 26.04 o pacote `kwallet6` traz o `/usr/bin/ksecretd`, que registra esse nome quando roda (`kwalletrc`, grupo `[org.freedesktop.secrets]`, `apiEnabled` já é `true` por padrão), mas só entrega ativadores D-Bus para `org.kde.kwalletd5/6`, `org.kde.secretservicecompat` e o portal. Nenhum é para `org.freedesktop.secrets`, e o PAM só inicia o `ksecretd` no login com senha. O resultado, medido na VM (issue #60, passo 4): o `ksshaskpass` mostrava `The name org.freedesktop.secrets was not provided by any .service files` e a senha não era guardada.

O teste de boot da ISO mostrou uma segunda causa: o pacote `kubuntu-default-settings` traz `/usr/share/kubuntu-default-settings/kf5-settings/kwalletrc` com `[Wallet] Enabled=false`, e essa pasta está no `XDG_CONFIG_DIRS` da sessão (`~/.config/kdedefaults:/etc/xdg:/usr/share/kubuntu-default-settings/kf5-settings`). Com ele o `ksecretd` sobe, vê a carteira desligada e sai com código 255 sem responder.

**Decisão do dono (carteira só sob demanda).** A carteira do KDE **não é aberta nem criada no login**; ela só sobe quando um app pedir (`ksshaskpass`, `plasma-nm`, navegador). O `ksecretd` que o `pam_kwallet5` inicia no login com a senha da conta cria a carteira `kdewallet` (se não existir) e a abre com essa senha (código `KSecretD::pamOpen` do KWallet), a menos que leia `[Wallet] Enabled=false`. O `XDG_CONFIG_DIRS` com a pasta do Kubuntu só é montado quando a sessão começa, depois do PAM, então a ISO não depende dele: leva `/etc/xdg/kwalletrc` com `[Wallet] Enabled=false` (`/etc/xdg` é o padrão do XDG e vale também sem a variável). Com isso o `ksecretd` do login sai na hora sem criar nem abrir nada. A ISO leva:
- o ativador `usr/share/dbus-1/services/org.freedesktop.secrets.service` com `Exec=/usr/lib/danos/danos-ksecretd`;
- `usr/lib/danos/danos-ksecretd`, que põe `/usr/share/danos/ksecretd-xdg` na frente do `XDG_CONFIG_DIRS` e executa o `/usr/bin/ksecretd`;
- `usr/share/danos/ksecretd-xdg/kwalletrc` com `[Wallet] Enabled=true`, `[KSecretD] Enabled=true` e `[org.freedesktop.secrets] apiEnabled=true`;
- `etc/xdg/kwalletrc` com `[Wallet] Enabled=false` (carteira desligada para o `ksecretd` do login).
Assim a carteira fica ligada só para o `ksecretd` ativado por um app pelo D-Bus. Quem quiser a carteira desligada de vez cria `~/.config/kwalletrc` com `[Wallet]` `Enabled=false` (o `~/.config` vem antes de tudo). Apps que usam a API antiga do KWallet direto (e não o `org.freedesktop.secrets`) leem a carteira como desligada, como já acontecia no Kubuntu. Quem quiser a carteira aberta no login com a senha da conta (como no KDE padrão) cria `~/.config/kwalletrc` com `[Wallet]` `Enabled=true` e `[KSecretD]` `Enabled=true`; é preciso a senha da carteira igual à da conta.

**Como fica o uso.** No primeiro pedido de senha da sessão o `ksecretd` sobe pelo D-Bus e, na primeira vez, o KDE abre o assistente da carteira (`kdewallet`): escolha uma senha. Nas sessões seguintes a carteira não abre sozinha: o primeiro app que precisar dela mostra a janela de senha da carteira (uma vez por sessão), e depois disso o `ksshaskpass` lembra a senha da chave sem perguntar de novo, inclusive em novos `git push` na mesma sessão. Ou seja, "lembrar" continua funcionando depois da primeira vez; o que muda é a janela da carteira uma vez por sessão, em vez de abrir sozinha no login. Na sessão live (login automático) também não há senha da conta para o PAM, então o comportamento é o mesmo.

**Efeito no `plasma-nm` e no Wi-Fi.** O Wi-Fi conecta normalmente. O `plasma-nm` do Plasma 6.6 guarda segredos pelo mesmo QtKeychain (`org.freedesktop.secrets`, serviço "Network Management"), e só para conexões cujo segredo é do usuário ("agent-owned"): senhas de conexões gravadas para todos os usuários ficam no NetworkManager, no sistema, e não tocam na carteira (código `kded/secretagent.cpp` do plasma-nm). Com a carteira só sob demanda, uma conexão com a senha guardada "só para este usuário" faz o `plasma-nm` pedir o serviço de segredos na hora de conectar: o `ksecretd` sobe e a janela da carteira aparece (inclusive no login, se a conexão for automática). Para o Wi-Fi conectar sem janela da carteira, grave a senha para todos os usuários. Este comportamento, em especial a janela no login com Wi-Fi automático só do usuário, depende de sessão real e entra no roteiro (passo 4) e na issue #212.

Outro provedor de segredos: se o usuário instalar depois o `gnome-keyring`, o pacote dele traz um `org.freedesktop.secrets.service` no mesmo caminho do ativador da ISO (arquivo que nenhum pacote da base possui), e o dpkg o substitui, então o `gnome-keyring` passa a atender o nome e o KWallet deixa de ser usado para ele. Se o usuário remover esse pacote depois, o arquivo some junto e o nome volta a ficar sem ativador; basta reinstalar o ativador (`/usr/share/dbus-1/services/org.freedesktop.secrets.service` com `Exec=/usr/lib/danos/danos-ksecretd`). Dois ativadores com o mesmo nome em arquivos diferentes quebram a sessão, e o hook `0240` reprova a build nesse caso.

Conferências automáticas: hook `0240-segredos` (reprova a build sem ativador, com `Exec` diferente do `danos-ksecretd`, com nome duplicado, sem o `kwalletrc` do `ksecretd-xdg` ligando a carteira, **sem `/etc/xdg/kwalletrc` com `[Wallet] Enabled=false`**, ou com um `kwalletrc` do `/etc/skel` desligando o serviço ou ligando a carteira no login), `tests/iso/segredos.bats`, o workflow `secrets-plasma` (sobe o `ksecretd` real numa sessão D-Bus: sem o ativador falha como na VM; iniciado como no login pelo PAM, só com o `/etc/xdg/kwalletrc` da ISO, sai sem responder e sem criar a carteira; com o ativador o nome não tem dono antes do pedido e `OpenSession` o ativa, sem criar a carteira) e a sonda `DANOS-SEGREDOS` do teste de boot (`servico=ok ativavel=ok sobdemanda=ok sessao=ok`: ativador na imagem, nome ativável, **sem dono antes do pedido** e `OpenSession` na sessão do usuário o ativa). O desbloqueio com a senha da conta no login (PAM) e a janela da carteira dependem de sessão real: roteiro abaixo (passo 4).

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
  4. `git clone git@github.com:<seu-repo-privado>` sem pedir a senha de novo. Antes de tudo, logo após o login: `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.secrets` responde `b false` (a carteira não abriu no login) e `ls ~/.local/share/kwalletd` não mostra `kdewallet.kwl` em uma conta nova. Depois `busctl --user list --activatable | grep secrets` lista o nome e `busctl --user call org.freedesktop.secrets /org/freedesktop/secrets org.freedesktop.Secret.Service OpenSession sv plain s ""` responde (inicia o `ksecretd`). Ao marcar "lembrar" no `ksshaskpass` o assistente da carteira cria a `kdewallet`. Sair e entrar: a carteira não abre sozinha; o primeiro `git clone` pede a senha **da carteira** (uma vez) e não pede a da chave. Conferir também o `plasma-nm`: Wi-Fi gravado para todos os usuários conecta sem janela da carteira, e Wi-Fi gravado só para o usuário abre a janela da carteira ao conectar. Em hardware real, repetir com login por senha (não automático) e confirmar que a carteira continua fechada no login.
  5. `danos-git-setup --gpg`, `git commit --allow-empty -m teste -S`, `git log --show-signature -1` mostra *Good signature*. A janela do `pinentry-qt` aparece.
  6. `gh auth setup-git` e um `git clone https://...` privado; depois testar `core.askPass ksshaskpass` e anotar o resultado aqui.
  7. `ls -ld ~/.ssh ~/.gnupg` (700), `ls -l ~/.ssh/id_ed25519` (600), `ssh-keygen -y -P '' -f ~/.ssh/id_ed25519` falha.
  8. `systemctl status ssh` não encontra o serviço (sem servidor SSH).