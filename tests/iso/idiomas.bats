#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Idiomas pt-BR e en-US e teclados ABNT2 e US (#25, RNF07): o hook 0270-idiomas confere a imagem (locales, traducoes do KDE e do Ubuntu,
# dicionarios, Firefox pt-BR, layouts br e us) e scripts/locale-tree.sh coloca no menu de boot as entradas Portugues (Brasil), ABNT2
# (padrao) e English (US). O hook roda sobre um rootfs de mentira, sem root. Os testes de menu usam copias reais dos arquivos da base
# (tests/iso/fixtures/base-grub.cfg e base-loopback.cfg, lidos da ISO oficial do Kubuntu 26.04.1).

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0270-idiomas.hook.chroot"
LISTA="$RAIZ/iso/config/package-lists/idiomas.list.chroot"
ENVKBD="$RAIZ/iso/config/includes.chroot/etc/xdg/plasma-workspace/env/51-danos-teclado.sh"
LOCALE_TREE="$RAIZ/scripts/locale-tree.sh"
BRAND_TREE="$RAIZ/scripts/brand-tree.sh"
SONDA="$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
FIX="$BATS_TEST_DIRNAME/fixtures"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/var/lib/locales/supported.d" "$RF/usr/share/locale/pt_BR/LC_MESSAGES" "$RF/usr/share/locale-langpack/pt/LC_MESSAGES" \
    "$RF/usr/share/hunspell" "$RF/usr/share/hyphen" "$RF/usr/lib/firefox/distribution/extensions" \
    "$RF/usr/share/X11/xkb/symbols" "$RF/usr/share/X11/xkb/rules" "$RF/etc/default"
  printf 'pt_BR.UTF-8 UTF-8\npt_PT.UTF-8 UTF-8\n' > "$RF/var/lib/locales/supported.d/pt"
  printf 'en_US.UTF-8 UTF-8\nen_GB.UTF-8 UTF-8\n' > "$RF/var/lib/locales/supported.d/en"
  for d in dolphin konsole plasmashell systemsettings kcm_regionandlang; do echo mo > "$RF/usr/share/locale/pt_BR/LC_MESSAGES/$d.mo"; done
  echo mo > "$RF/usr/share/locale-langpack/pt/LC_MESSAGES/apt.mo"
  for f in pt_BR.dic pt_BR.aff en_US.dic en_US.aff; do echo dic > "$RF/usr/share/hunspell/$f"; done
  echo dic > "$RF/usr/share/hyphen/hyph_pt_BR.dic"
  echo xpi > "$RF/usr/lib/firefox/distribution/extensions/langpack-pt-BR@firefox.mozilla.org.xpi"
  printf 'default partial alphanumeric_keys\nxkb_symbols "abnt2" {\n  key <AC10> { [ ccedilla, Ccedilla ] };\n};\n' > "$RF/usr/share/X11/xkb/symbols/br"
  printf 'default partial alphanumeric_keys\nxkb_symbols "basic" { };\nxkb_symbols "intl" { };\n' > "$RF/usr/share/X11/xkb/symbols/us"
  printf '<xkbConfigRegistry><layoutList>\n<layout><configItem><name>br</name></configItem></layout>\n<layout><configItem><name>us</name></configItem></layout>\n</layoutList></xkbConfigRegistry>\n' \
    > "$RF/usr/share/X11/xkb/rules/evdev.xml"
  printf 'LANG=en_US.UTF-8\n' > "$RF/etc/default/locale"
  mkdir -p "$RF/etc/xdg/plasma-workspace/env"
  cp "$ENVKBD" "$RF/etc/xdg/plasma-workspace/env/"
}

aplicar() { DANOS_IDIOMAS_ROOT="$RF" sh "$HOOK"; }

@test "T-IDIOMA-01: a imagem completa passa" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"pt_BR.UTF-8 e en_US.UTF-8"* ]]
}

@test "T-IDIOMA-02: sem o locale pt_BR na lista do language-pack-pt-base, reprova" {
  printf 'pt_PT.UTF-8 UTF-8\n' > "$RF/var/lib/locales/supported.d/pt"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao lista pt_BR.UTF-8"* ]]
}

@test "T-IDIOMA-03: sem o language-pack-pt-base, reprova" {
  rm "$RF/var/lib/locales/supported.d/pt"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"language-pack-pt-base"* ]]
}

@test "T-IDIOMA-04: sem o locale en_US, reprova" {
  printf 'en_GB.UTF-8 UTF-8\n' > "$RF/var/lib/locales/supported.d/en"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao lista en_US.UTF-8"* ]]
}

@test "T-IDIOMA-05: sem a traducao pt_BR de um aplicativo do KDE, reprova e diz qual" {
  for d in dolphin konsole plasmashell systemsettings kcm_regionandlang; do
    mv "$RF/usr/share/locale/pt_BR/LC_MESSAGES/$d.mo" "$BATS_TEST_TMPDIR/$d.mo"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"traducao pt_BR de $d"* ]]
    mv "$BATS_TEST_TMPDIR/$d.mo" "$RF/usr/share/locale/pt_BR/LC_MESSAGES/$d.mo"
  done
}

@test "T-IDIOMA-06: a traducao do KDE no locale-langpack tambem vale" {
  mkdir -p "$RF/usr/share/locale-langpack/pt_BR/LC_MESSAGES"
  mv "$RF/usr/share/locale/pt_BR/LC_MESSAGES/dolphin.mo" "$RF/usr/share/locale-langpack/pt_BR/LC_MESSAGES/dolphin.mo"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-IDIOMA-07: catalogo vazio (arquivo .mo sem conteudo) nao conta" {
  : > "$RF/usr/share/locale/pt_BR/LC_MESSAGES/konsole.mo"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"konsole"* ]]
}

@test "T-IDIOMA-08: sem catalogos do language-pack-pt-base, reprova" {
  rm "$RF/usr/share/locale-langpack/pt/LC_MESSAGES/apt.mo"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"locale-langpack sem catalogos"* ]]
}

@test "T-IDIOMA-09: sem cada dicionario do corretor, reprova" {
  for f in pt_BR.dic pt_BR.aff en_US.dic en_US.aff; do
    mv "$RF/usr/share/hunspell/$f" "$BATS_TEST_TMPDIR/$f"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"/usr/share/hunspell/$f"* ]]
    mv "$BATS_TEST_TMPDIR/$f" "$RF/usr/share/hunspell/$f"
  done
}

@test "T-IDIOMA-10: sem a hifenizacao pt_BR, reprova" {
  rm "$RF/usr/share/hyphen/hyph_pt_BR.dic"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"hyph_pt_BR.dic"* ]]
}

@test "T-IDIOMA-11: sem o pacote de idioma pt-BR do Firefox, reprova" {
  rm "$RF/usr/lib/firefox/distribution/extensions/langpack-pt-BR@firefox.mozilla.org.xpi"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"firefox-l10n-pt-br"* ]]
}

@test "T-IDIOMA-12: o layout br precisa do cedilha e da variante abnt2" {
  printf 'xkb_symbols "abnt2" { };\n' > "$RF/usr/share/X11/xkb/symbols/br"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"cedilha"* ]]
  printf 'xkb_symbols "basic" { key <AC10> { [ ccedilla ] }; };\n' > "$RF/usr/share/X11/xkb/symbols/br"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"abnt2"* ]]
}

@test "T-IDIOMA-13: o layout us precisa da variante internacional" {
  printf 'xkb_symbols "basic" { };\n' > "$RF/usr/share/X11/xkb/symbols/us"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"intl"* ]]
}

@test "T-IDIOMA-14: br e us precisam estar na lista de layouts (evdev.xml)" {
  printf '<layout><configItem><name>us</name></configItem></layout>\n' > "$RF/usr/share/X11/xkb/rules/evdev.xml"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"layout br"* ]]
  printf '<layout><configItem><name>br</name></configItem></layout>\n' > "$RF/usr/share/X11/xkb/rules/evdev.xml"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"layout us"* ]]
}

@test "T-IDIOMA-15: a imagem nao pode fixar o portugues em /etc/default/locale" {
  printf 'LANG=pt_BR.UTF-8\n' > "$RF/etc/default/locale"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"fixa o portugues"* ]]
  printf 'LANG="pt_BR.UTF-8"\n' > "$RF/etc/default/locale"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-IDIOMA-16: sem /etc/default/locale a imagem passa (o casper o grava no boot)" {
  rm "$RF/etc/default/locale"
  run aplicar
  [ "$status" -eq 0 ]
}

# ---- Lista de pacotes -------------------------------------------------------------------------------------------------------------

@test "T-IDIOMA-17: idiomas.list.chroot lista os pacotes de pt-BR e en-US" {
  for p in locales language-pack-pt language-pack-pt-base language-pack-gnome-pt language-pack-gnome-pt-base language-pack-kde-pt \
           language-pack-en language-pack-en-base language-pack-gnome-en language-pack-gnome-en-base language-pack-kde-en \
           hunspell-pt-br hunspell-en-us hyphen-pt-br; do
    grep -Eqx "$p" "$LISTA"
  done
}

@test "T-IDIOMA-18: a lista nao traz Snap, LibreOffice, ibus nem fcitx (fora do escopo)" {
  run grep -Ev '^[[:space:]]*(#|$)' "$LISTA"
  [ "$status" -eq 0 ]
  [[ "$output" != *snap* ]]
  [[ "$output" != *libreoffice* ]]
  [[ "$output" != *ibus* ]]
  [[ "$output" != *fcitx* ]]
}

@test "T-IDIOMA-19: o hook usa a faixa 0270 e e executavel pelo sh" {
  [ -f "$HOOK" ]
  sh -n "$HOOK"
}

# ---- Menu de boot -----------------------------------------------------------------------------------------------------------------

arvore() {
  T="$BATS_TEST_TMPDIR/arvore"
  mkdir -p "$T/boot/grub" "$T/.disk"
  cp "$FIX/base-grub.cfg" "$T/boot/grub/grub.cfg"
  cp "$FIX/base-loopback.cfg" "$T/boot/grub/loopback.cfg"
  printf 'Kubuntu\n' > "$T/.disk/info"
}

@test "T-IDIOMA-20: a base crua nao passa na conferencia (so uma entrada, em ingles)" {
  arvore
  run "$LOCALE_TREE" check "$T"
  [ "$status" -eq 1 ]
}

@test "T-IDIOMA-21: com a marca e o idioma aplicados, o menu tem pt-BR/ABNT2 primeiro e English (US) em seguida" {
  arvore
  run "$BRAND_TREE" "$T" 0.0.0
  [ "$status" -eq 0 ]
  run "$LOCALE_TREE" apply "$T"
  [ "$status" -eq 0 ]
  run "$LOCALE_TREE" check "$T"
  [ "$status" -eq 0 ]
  mapfile -t entradas < <(grep -E '^[[:space:]]*menuentry ' "$T/boot/grub/grub.cfg")
  [[ "${entradas[0]}" == *"Português do Brasil, teclado ABNT2"* ]]
  [[ "${entradas[1]}" == *"English (US), US keyboard"* ]]
  mapfile -t linhas < <(grep -E '^[[:space:]]*linux[[:space:]]+/casper/vmlinuz' "$T/boot/grub/grub.cfg")
  [[ "${linhas[0]}" == *" locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br "*"--- quiet splash" ]]
  [[ "${linhas[1]}" == *" locale=en_US.UTF-8 keyboard-configuration/layoutcode=us "*"--- quiet splash" ]]
  [ "${#linhas[@]}" -eq 4 ]
}

@test "T-IDIOMA-22: os parametros ficam antes de --- (o que vem depois e copiado para o sistema instalado)" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  run grep -E 'vmlinuz' "$T/boot/grub/grub.cfg" "$T/boot/grub/loopback.cfg"
  [ "$status" -eq 0 ]
  while IFS= read -r linha; do
    depois="${linha#*---}"
    [[ "$depois" != *locale=* ]]
    [[ "$depois" != *layoutcode=* ]]
  done <<< "$output"
}

@test "T-IDIOMA-23: as entradas de graficos seguros e OEM sobem em pt-BR; so a primeira e duplicada" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  [ "$(grep -c 'locale=en_US.UTF-8' "$T/boot/grub/grub.cfg")" -eq 1 ]
  run grep -E 'nomodeset|oem-config' "$T/boot/grub/grub.cfg"
  [ "$(printf '%s\n' "$output" | grep -c 'locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br')" -eq 2 ]
}

@test "T-IDIOMA-24: o loopback.cfg recebe o mesmo, sem perder o iso-scan/filename" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  [ "$(grep -c 'iso-scan/filename=${iso_path}' "$T/boot/grub/loopback.cfg")" -eq 4 ]
  [ "$(grep -c 'locale=en_US.UTF-8' "$T/boot/grub/loopback.cfg")" -eq 1 ]
  [[ "$(grep -E '^[[:space:]]*menuentry ' "$T/boot/grub/loopback.cfg" | head -n 1)" == *"ABNT2"* ]]
}

@test "T-IDIOMA-25: aplicar duas vezes nao duplica nada" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  cp "$T/boot/grub/grub.cfg" "$BATS_TEST_TMPDIR/uma-vez.cfg"
  run "$LOCALE_TREE" apply "$T"
  [ "$status" -eq 0 ]
  cmp "$T/boot/grub/grub.cfg" "$BATS_TEST_TMPDIR/uma-vez.cfg"
}

@test "T-IDIOMA-26: o resto do menu (UEFI Firmware Settings, Boot from next volume) fica intacto" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  grep -q "menuentry 'Boot from next volume'" "$T/boot/grub/grub.cfg"
  grep -q "menuentry 'UEFI Firmware Settings'" "$T/boot/grub/grub.cfg"
  grep -q '^set timeout=30$' "$T/boot/grub/grub.cfg"
  [ "$(grep -c '^}$' "$T/boot/grub/grub.cfg")" -eq 6 ]
}

@test "T-IDIOMA-27: a conferencia reprova se a primeira entrada nao for pt-BR" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  sed -i '0,/locale=pt_BR.UTF-8 keyboard-configuration\/layoutcode=br/s//locale=en_US.UTF-8 keyboard-configuration\/layoutcode=us/' "$T/boot/grub/grub.cfg"
  run "$LOCALE_TREE" check "$T"
  [ "$status" -eq 1 ]
  [[ "$output" == *"primeira entrada"* ]]
}

@test "T-IDIOMA-28: a conferencia reprova se uma entrada do casper ficar sem idioma" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  sed -i '/nomodeset/s/ locale=pt_BR.UTF-8 keyboard-configuration\/layoutcode=br//' "$T/boot/grub/grub.cfg"
  run "$LOCALE_TREE" check "$T"
  [ "$status" -eq 1 ]
  [[ "$output" == *"sem locale="* ]]
}

@test "T-IDIOMA-29: arvore sem grub.cfg e modo invalido sao erro de uso" {
  mkdir -p "$BATS_TEST_TMPDIR/vazia"
  run "$LOCALE_TREE" apply "$BATS_TEST_TMPDIR/vazia"
  [ "$status" -eq 2 ]
  run "$LOCALE_TREE" nada "$BATS_TEST_TMPDIR/vazia"
  [ "$status" -ne 0 ]
}

# ---- Ligacoes no build, na sonda e no boot-test ------------------------------------------------------------------------------------

@test "T-IDIOMA-30: o build-iso aplica e confere o idioma do menu depois da marca" {
  run grep -n 'locale-tree.sh' "$RAIZ/scripts/build-iso.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"apply tree"* ]]
  [[ "$output" == *"check tree"* ]]
  marca="$(grep -n 'check-brand.sh" tree tree' "$RAIZ/scripts/build-iso.sh" | head -n 1 | cut -d: -f1)"
  idioma="$(grep -n 'locale-tree.sh" apply tree' "$RAIZ/scripts/build-iso.sh" | head -n 1 | cut -d: -f1)"
  [ "$marca" -lt "$idioma" ]
}

@test "T-IDIOMA-31: a sonda escreve DANOS-IDIOMA antes do DANOS-SESSION e o boot-test reprova idioma errado" {
  idioma="$(grep -n '^echo "DANOS-IDIOMA ' "$SONDA" | cut -d: -f1)"
  sessao="$(grep -n '^echo "DANOS-SESSION ' "$SONDA" | cut -d: -f1)"
  [ -n "$idioma" ] && [ "$idioma" -lt "$sessao" ]
  grep -q 'idioma-sem-sonda' "$RAIZ/scripts/boot-test.sh"
  grep -q 'idioma-errado' "$RAIZ/scripts/boot-test.sh"
  grep -q 'lang=pt_BR.UTF-8 ' "$RAIZ/scripts/boot-test.sh"
  # Xwayland da sessao (o que o Calamares le, D2): o boot-test exige xwayland=br.
  grep -q 'xwayland=br xwmodel=abnt2 layout=br' "$RAIZ/scripts/boot-test.sh"
  grep -q 'xwmodel=\$idxwm ' "$SONDA"
  grep -q 'xwayland=\$idxw ' "$SONDA"
}

@test "T-IDIOMA-32: o grub de teste continua achando o quiet splash da primeira entrada (pt-BR)" {
  arvore
  "$BRAND_TREE" "$T" 0.0.0 > /dev/null
  "$LOCALE_TREE" apply "$T" > /dev/null
  # Mesma substituicao de gerar_grub_teste (scripts/build-iso.sh): so a primeira ocorrencia vira o grub de teste.
  sed -e '0,/quiet splash/s//danos.boot-test console=tty0/' "$T/boot/grub/grub.cfg" > "$BATS_TEST_TMPDIR/teste.cfg"
  primeira="$(grep -E 'vmlinuz' "$BATS_TEST_TMPDIR/teste.cfg" | head -n 1)"
  [[ "$primeira" == *"locale=pt_BR.UTF-8"*"danos.boot-test"* ]]
}

# ---- Teclado da sessao Wayland ----------------------------------------------------------------------------------------------------

@test "T-IDIOMA-33: sem o env do Plasma que repassa o layout ao KWin, reprova" {
  rm "$RF/etc/xdg/plasma-workspace/env/51-danos-teclado.sh"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"51-danos-teclado.sh"* ]]
}

# Executa o env como o startplasma o faz (sh, lido com `.`) e mostra o que ficou no ambiente.
env_teclado() {
  printf '%s' "$1" > "$BATS_TEST_TMPDIR/keyboard"
  DANOS_KEYBOARD_FILE="$BATS_TEST_TMPDIR/keyboard" sh -c '. "$1"; echo "layout=${XKB_DEFAULT_LAYOUT:-} variante=${XKB_DEFAULT_VARIANT:-}"; type danos_xkb 2>&1 | head -n 1' _ "$ENVKBD"
}

@test "T-IDIOMA-34: o layout br do /etc/default/keyboard vira XKB_DEFAULT_LAYOUT" {
  run env_teclado $'XKBMODEL="pc105"\nXKBLAYOUT="br"\nXKBVARIANT=""\nXKBOPTIONS=""\nBACKSPACE="guess"\n'
  [ "$status" -eq 0 ]
  [[ "${lines[0]}" == "layout=br variante=" ]]
  [[ "${lines[1]}" == *"not found"* ]]
}

@test "T-IDIOMA-35: o layout us com a variante intl passa as duas" {
  run env_teclado $'XKBLAYOUT="us"\nXKBVARIANT="intl"\n'
  [[ "${lines[0]}" == "layout=us variante=intl" ]]
}

@test "T-IDIOMA-36: valor com comando ou lixo nao e executado nem exportado" {
  marca="$BATS_TEST_TMPDIR/executou"
  run env_teclado $'XKBLAYOUT="br$(touch '"$marca"')"\n'
  [[ "${lines[0]}" == "layout= variante=" ]]
  [ ! -e "$marca" ]
  run env_teclado $'XKBLAYOUT="br;touch '"$marca"'"\n'
  [[ "${lines[0]}" == "layout= variante=" ]]
  [ ! -e "$marca" ]
}

@test "T-IDIOMA-37: o XKB_DEFAULT_LAYOUT que ja existe no ambiente nao e trocado; arquivo ausente nao quebra" {
  printf 'XKBLAYOUT="br"\n' > "$BATS_TEST_TMPDIR/keyboard"
  run env DANOS_KEYBOARD_FILE="$BATS_TEST_TMPDIR/keyboard" XKB_DEFAULT_LAYOUT=de sh -c '. "$1"; echo "$XKB_DEFAULT_LAYOUT"' _ "$ENVKBD"
  [ "$output" = "de" ]
  run env DANOS_KEYBOARD_FILE="$BATS_TEST_TMPDIR/nao-existe" sh -c '. "$1"; echo "layout=${XKB_DEFAULT_LAYOUT:-}"' _ "$ENVKBD"
  [ "$status" -eq 0 ]
  [ "$output" = "layout=" ]
}

@test "T-IDIOMA-38: as sondas do boot-test rodam com LC_ALL=C (o live agora sobe em pt-BR e elas leem a saida de comandos em ingles)" {
  for u in containers-probe measure rede-audio-probe session-probe; do
    grep -Eq '^Environment=LC_ALL=C$' "$RAIZ/iso/config/includes.chroot/usr/lib/systemd/system/danos-boot-$u.service"
  done
}

# Modelo (R29-3): o env repassa o XKBMODEL do live ao KWin (XKB_DEFAULT_MODEL), nas mesmas condicoes do layout e so sem `Model=` no kxkbrc do usuario.
env_modelo() { # conteudo-do-keyboard [kxkbrc]
  printf '%s' "$1" > "$BATS_TEST_TMPDIR/keyboard"
  rc="$BATS_TEST_TMPDIR/kxkbrc-inexistente"
  if [ $# -gt 1 ]; then rc="$BATS_TEST_TMPDIR/kxkbrc"; printf '%s' "$2" > "$rc"; fi
  DANOS_KEYBOARD_FILE="$BATS_TEST_TMPDIR/keyboard" DANOS_KXKBRC="$rc" sh -c '. "$1"; echo "layout=${XKB_DEFAULT_LAYOUT:-} modelo=${XKB_DEFAULT_MODEL:-}"' _ "$ENVKBD"
}

@test "T-IDIOMA-39 (R29-3): o modelo abnt2 do live vira XKB_DEFAULT_MODEL; o kxkbrc com Model, o ambiente e valor estranho nao" {
  run env_modelo $'XKBMODEL="abnt2"\nXKBLAYOUT="br"\n'
  [ "$status" -eq 0 ]
  [ "$output" = "layout=br modelo=abnt2" ]
  # kxkbrc sem modelo (ou com Model vazio, que o KWin trata como ausente): o modelo passa.
  run env_modelo $'XKBMODEL="abnt2"\nXKBLAYOUT="br"\n' $'[Layout]\nLayoutList=br\nModel=\n'
  [ "$output" = "layout=br modelo=abnt2" ]
  # kxkbrc do usuario com modelo: vence.
  run env_modelo $'XKBMODEL="abnt2"\nXKBLAYOUT="br"\n' $'[Layout]\nLayoutList=br\nModel=pc104\n'
  [ "$output" = "layout=br modelo=" ]
  # XKB_DEFAULT_MODEL ja no ambiente: nao e trocado.
  printf 'XKBMODEL="abnt2"\nXKBLAYOUT="br"\n' > "$BATS_TEST_TMPDIR/keyboard"
  run env DANOS_KEYBOARD_FILE="$BATS_TEST_TMPDIR/keyboard" DANOS_KXKBRC="$BATS_TEST_TMPDIR/nao-existe" XKB_DEFAULT_MODEL=pc104 sh -c '. "$1"; echo "$XKB_DEFAULT_MODEL"' _ "$ENVKBD"
  [ "$output" = "pc104" ]
  # Sem layout, ou com lixo/comando no modelo: nada e exportado nem executado.
  marca="$BATS_TEST_TMPDIR/executou"
  run env_modelo $'XKBMODEL="abnt2"\n'
  [ "$output" = "layout= modelo=" ]
  run env_modelo "XKBMODEL=\"abnt2\$(touch $marca)\""$'\nXKBLAYOUT="br"\n'
  [ "$output" = "layout=br modelo=" ]
  run env_modelo "XKBMODEL=\"abnt2;touch $marca\""$'\nXKBLAYOUT="br"\n'
  [ "$output" = "layout=br modelo=" ]
  run env_modelo $'XKBMODEL="abnt2,pc105"\nXKBLAYOUT="br"\n'
  [ "$output" = "layout=br modelo=" ]
  [ ! -e "$marca" ]
}
