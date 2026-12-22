# DanOS: layout de teclado da sessao Wayland (#25, lido pelo startplasma, POSIX sh).
# O KWin so le /etc/default/keyboard no login (greeter). Na sessao do usuario ele usa o kxkbrc e, se o kxkbrc nao tem layout (o live novo e
# um usuario novo, sem kxkbrc), cai em XKB_DEFAULT_LAYOUT e, sem ele, em us (kwin/src/xkb.cpp, applyEnvironmentRules). O casper grava o layout
# do menu de boot (keyboard-configuration/layoutcode=br) em /etc/default/keyboard; este arquivo o repassa ao KWin pelo ambiente. Com o kxkbrc
# preenchido (Configuracoes > Teclado) o KWin ignora estas variaveis, entao a escolha do usuario sempre vence.
# Modelo (R29-3): o /etc/default/keyboard do live tem XKBMODEL="abnt2" na entrada pt-BR. O KWin le XKB_DEFAULT_MODEL (applyEnvironmentRules) so
# quando o modelo do kxkbrc vem vazio; o kxkbrc do usuario com `Model=` preenchido vence, entao o modelo so e repassado sem ele (como o layout).
# Le o arquivo com sed (nunca com `.`/source, para nao executar nada) e so aceita valores de layout validos (letras, numeros, , _ - + :).
danos_kbd="${DANOS_KEYBOARD_FILE:-/etc/default/keyboard}"   # a variavel so existe para os testes
danos_kxkbrc="${DANOS_KXKBRC:-${XDG_CONFIG_HOME:-${HOME:-/nonexistent}/.config}/kxkbrc}"   # idem
if [ -r "$danos_kbd" ]; then
  danos_xkb() {
    sed -n "s/^$1=//p" "$danos_kbd" | tail -n 1 | tr -d "\"'" | grep -E '^[A-Za-z0-9_,:+-]+$' || true
  }
  danos_layout="$(danos_xkb XKBLAYOUT)"
  if [ -n "$danos_layout" ] && [ -z "${XKB_DEFAULT_LAYOUT:-}" ]; then
    export XKB_DEFAULT_LAYOUT="$danos_layout"
    danos_variant="$(danos_xkb XKBVARIANT)"
    if [ -n "$danos_variant" ]; then export XKB_DEFAULT_VARIANT="$danos_variant"; fi
    # Modelo: nome de modelo do XKB (letras, numeros, _ e -), so se o kxkbrc do usuario nao define `Model=` e o ambiente nao traz um.
    danos_model="$(danos_xkb XKBMODEL | grep -E '^[A-Za-z0-9_-]+$' || true)"
    if [ -n "$danos_model" ] && [ -z "${XKB_DEFAULT_MODEL:-}" ] && ! grep -Eq '^Model=.' "$danos_kxkbrc" 2> /dev/null; then
      export XKB_DEFAULT_MODEL="$danos_model"
    fi
  fi
  unset -f danos_xkb
  unset danos_layout danos_variant danos_model
fi
unset danos_kbd danos_kxkbrc
