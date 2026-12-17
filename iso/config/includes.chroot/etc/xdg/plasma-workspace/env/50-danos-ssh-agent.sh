# DanOS: ambiente do agente SSH da sessao (lido pelo startplasma, POSIX sh).
# O agente em si e a unidade de usuario danos-ssh-agent.service.
if [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/danos-ssh-agent.socket"
fi
# ksshaskpass pede a senha da chave numa janela e pode guardar no KWallet.
# "prefer" usa o ksshaskpass mesmo quando ha terminal.
if command -v ksshaskpass >/dev/null 2>&1; then
  SSH_ASKPASS="$(command -v ksshaskpass)"
  export SSH_ASKPASS
  export SSH_ASKPASS_REQUIRE=prefer
fi