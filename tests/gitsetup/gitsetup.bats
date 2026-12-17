#!/usr/bin/env bats
# Testes do danos-git-setup e da configuracao de SSH/GPG da ISO (issue #60).
# Rodam com HOME temporario, sem rede e sem interface grafica.

load helpers

# ---- Git

@test "grava nome e e-mail em git config --global" {
  setup_basico
  [ "$status" -eq 0 ]
  [ "$(git config --global user.name)" = "Ana Teste" ]
  [ "$(git config --global user.email)" = "ana@exemplo.com" ]
}

@test "e-mail invalido falha e nao cria chave" {
  run bash "$SCRIPT" --name Ana --email invalido --no-gpg
  [ "$status" -ne 0 ]
  [[ "$output" == *"e-mail inválido"* ]]
  [ ! -e "$HOME/.ssh" ]
}

@test "nome vazio falha" {
  run bash "$SCRIPT" --name "" --email ana@exemplo.com --no-gpg </dev/null
  [ "$status" -ne 0 ]
  [[ "$output" == *"nome"* ]]
}

@test "pergunta nome, e-mail e GPG quando nao ha opcoes" {
  run bash "$SCRIPT" --no-open <<<$'Bia Souza\nbia@exemplo.com\nn\n'
  [ "$status" -eq 0 ]
  [ "$(git config --global user.name)" = "Bia Souza" ]
  [ "$(git config --global user.email)" = "bia@exemplo.com" ]
  [ -z "$(git config --global user.signingkey || true)" ]
}

@test "opcao desconhecida mostra o uso e sai com 2" {
  run bash "$SCRIPT" --nada
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso:"* ]]
}

# ---- SSH

@test "gera chave Ed25519 com senha" {
  setup_basico
  [ "$status" -eq 0 ]
  [ -f "$KEY" ] && [ -f "$KEY.pub" ]
  run "$REAL_SSH_KEYGEN" -l -f "$KEY.pub"
  [[ "$output" == *"ED25519"* ]]
  ! sem_senha "$KEY"
}

@test "permissoes: ~/.ssh 700, chave privada 600, publica 644" {
  setup_basico
  [ "$(perm "$HOME/.ssh")" = 700 ]
  [ "$(perm "$KEY")" = 600 ]
  [ "$(perm "$KEY.pub")" = 644 ]
}

@test "corrige permissoes frouxas de um ~/.ssh existente" {
  mkdir -p "$HOME/.ssh"; chmod 755 "$HOME/.ssh"
  setup_basico
  [ "$(perm "$HOME/.ssh")" = 700 ]
}

@test "chave sem senha e recusada e apagada" {
  export STUB_SSH_PASSES=""
  setup_basico
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem senha"* ]]
  [ ! -e "$KEY" ] && [ ! -e "$KEY.pub" ]
}

@test "recusa a chave sem senha e aceita na segunda tentativa" {
  export STUB_SSH_PASSES=":segredo"
  setup_basico
  [ "$status" -eq 0 ]
  [ -f "$KEY" ]
  ! sem_senha "$KEY"
  [ "$(<"$STUB_COUNT")" -eq 2 ]
}

@test "nunca sobrescreve uma chave existente" {
  mkdir -p "$HOME/.ssh"
  "$REAL_SSH_KEYGEN" -q -t ed25519 -N antiga -f "$KEY"
  antes=$(sha256sum "$KEY" "$KEY.pub")
  setup_basico
  [ "$status" -eq 0 ]
  [ "$antes" = "$(sha256sum "$KEY" "$KEY.pub")" ]
  [ ! -e "$STUB_COUNT" ]
}

@test "avisa quando a chave existente nao tem senha" {
  mkdir -p "$HOME/.ssh"
  "$REAL_SSH_KEYGEN" -q -t ed25519 -N "" -f "$KEY"
  setup_basico
  [ "$status" -eq 0 ]
  [[ "$output" == *"NÃO tem senha"* ]]
}

@test "chave existente sem arquivo .pub: erro claro, sem apagar a privada" {
  mkdir -p "$HOME/.ssh"
  "$REAL_SSH_KEYGEN" -q -t ed25519 -N antiga -f "$KEY"
  rm "$KEY.pub"
  setup_basico
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta"* ]]
  [ -f "$KEY" ]
}

@test "--key usa outro nome de arquivo e rejeita caminhos" {
  setup_basico --key id_trabalho
  [ -f "$HOME/.ssh/id_trabalho" ]
  run bash "$SCRIPT" --name Ana --email ana@exemplo.com --no-gpg --key ../fora
  [ "$status" -ne 0 ]
}

@test "mostra a chave publica e nunca a privada" {
  setup_basico
  [[ "$output" == *"$(cut -d' ' -f1,2 "$KEY.pub")"* ]]
  [[ "$output" != *"BEGIN OPENSSH PRIVATE KEY"* ]]
}

@test "abre as paginas de chave SSH do GitHub e do GitLab" {
  setup_basico
  grep -q 'github.com/settings/ssh/new' "$OPEN_LOG"
  grep -q 'gitlab.com/-/user_settings/ssh_keys' "$OPEN_LOG"
}

@test "--no-open nao abre o navegador mas mostra os links" {
  setup_basico --no-open
  [ ! -s "$OPEN_LOG" ]
  [[ "$output" == *"https://github.com/settings/ssh/new"* ]]
}

# ---- GPG

@test "--no-gpg nao cria chave GPG nem liga assinatura" {
  setup_basico
  [ ! -e "$HOME/.gnupg" ]
  [ -z "$(git config --global commit.gpgsign || true)" ]
}

@test "--gpg cria chave com senha e liga a assinatura de commits" {
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -eq 0 ]
  fpr=$(git config --global user.signingkey)
  [ -n "$fpr" ]
  [ "$(git config --global commit.gpgsign)" = true ]
  gpg --list-secret-keys "$fpr" >/dev/null
  ! printf x | gpg --batch --pinentry-mode error --local-user "$fpr" --clearsign >/dev/null 2>&1
}

@test "commit assinado e verificavel" {
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -eq 0 ]
  git init -q "$TMPD/repo"
  cd "$TMPD/repo"
  git -c gpg.program="$TMPD/bin/gpg-loopback" commit -q --allow-empty -m "teste"
  git verify-commit HEAD
  [ "$(git log -1 --format=%G?)" != N ]
}

@test "chave GPG sem senha e recusada e apagada" {
  export STUB_GPG_PASS=""
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem senha"* ]]
  [ -z "$(gpg --list-secret-keys --with-colons 2>/dev/null)" ]
  [ -z "$(git config --global user.signingkey || true)" ]
}

@test "gpg-agent.conf usa pinentry-qt e ~/.gnupg fica 700" {
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -eq 0 ]
  [ "$(perm "$HOME/.gnupg")" = 700 ]
  grep -qx "pinentry-program $TMPD/bin/pinentry-qt" "$HOME/.gnupg/gpg-agent.conf"
}

@test "nao troca o pinentry-program que o usuario ja definiu" {
  mkdir -p "$HOME/.gnupg"; chmod 700 "$HOME/.gnupg"
  echo "pinentry-program /usr/bin/pinentry-curses" > "$HOME/.gnupg/gpg-agent.conf"
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -eq 0 ]
  [ "$(grep -c '^pinentry-program' "$HOME/.gnupg/gpg-agent.conf")" -eq 1 ]
}

@test "reusa chave GPG existente do mesmo e-mail" {
  bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  antes=$(gpg --list-secret-keys --with-colons | grep -c '^sec')
  run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --gpg
  [ "$status" -eq 0 ]
  [ "$antes" -eq "$(gpg --list-secret-keys --with-colons | grep -c '^sec')" ]
}

# ---- Configuracao da ISO

@test "listas de pacotes: askpass e pinentry-qt presentes, sem servidor SSH" {
  lists="$ROOT/iso/config/package-lists"
  grep -qx ksshaskpass "$lists/dev.list.chroot"
  grep -qx pinentry-qt "$lists/dev.list.chroot"
  grep -qx gnupg "$lists/dev.list.chroot"
  ! grep -rqx 'openssh-server' "$lists"
}

@test "ssh_config da ISO liga AddKeysToAgent" {
  grep -qE '^[[:space:]]+AddKeysToAgent yes$' "$ROOT/iso/config/includes.chroot/etc/ssh/ssh_config.d/50-danos.conf"
}

@test "script de ambiente do Plasma aponta SSH_AUTH_SOCK para o agente da sessao" {
  env_sh="$ROOT/iso/config/includes.chroot/etc/xdg/plasma-workspace/env/50-danos-ssh-agent.sh"
  cp "$TMPD/bin/pinentry-qt" "$TMPD/bin/ksshaskpass"
  run env -i XDG_RUNTIME_DIR=/run/user/1000 PATH="$TMPD/bin:/usr/bin:/bin" \
    sh -c ". '$env_sh'; printf '%s\n' \"\$SSH_AUTH_SOCK\" \"\${SSH_ASKPASS_REQUIRE-}\""
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = /run/user/1000/danos-ssh-agent.socket ]
  [ "${lines[1]}" = prefer ]
}

@test "unidade systemd do agente usa o mesmo socket" {
  unit="$ROOT/iso/config/includes.chroot/usr/lib/systemd/user/danos-ssh-agent.service"
  grep -q 'ExecStart=/usr/bin/ssh-agent -D -a %t/danos-ssh-agent.socket' "$unit"
  grep -q 'WantedBy=default.target' "$unit"
}