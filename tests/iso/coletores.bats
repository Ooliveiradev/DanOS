#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0170-coletores-desligados (CF18, #142, RNF06): a ISO nasce com todos os coletores de dados desligados,
# e a build reprova se algum ficar ligado. Roda sobre um rootfs de mentira, sem root. O rootfs imita o padrao
# de fabrica da base (Kubuntu 26.04.1): apport, whoopsie, ubuntu-pro-client, update-notifier e o kcm_feedback
# instalados e ligados; popularity-contest, ubuntu-report e motd-news-config fora (nao estao na imagem).

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0170-coletores-desligados.hook.chroot"
COLETORES="$BATS_TEST_DIRNAME/../../settings/data/coletores.json"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/default"
  export DANOS_COLETORES_ROOT="$RF"
}

# --- fabricas de rootfs ---------------------------------------------------------------------------------------

# Padrao de fabrica da base: o que o Ubuntu entrega ligado.
base_de_fabrica() {
  mkdir -p "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings" \
    "$RF/etc/default" "$RF/usr/lib/systemd/system" "$RF/etc/systemd/system/multi-user.target.wants" \
    "$RF/usr/lib/ubuntu-advantage" "$RF/etc/ubuntu-advantage"
  : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings/kcm_feedback.so"
  printf '# set this to 0 to disable apport, or to 1 to enable it\nenabled=1\n' > "$RF/etc/default/apport"
  : > "$RF/usr/lib/systemd/system/whoopsie.path"
  : > "$RF/usr/lib/systemd/system/whoopsie.service"
  ln -s /usr/lib/systemd/system/whoopsie.path "$RF/etc/systemd/system/multi-user.target.wants/whoopsie.path"
  : > "$RF/usr/lib/systemd/system/update-notifier-motd.timer"
  : > "$RF/usr/lib/systemd/system/update-notifier-motd.service"
  : > "$RF/usr/lib/ubuntu-advantage/apt_news.py"
  printf 'contract_url: https://contracts.canonical.com\nlog_level: debug\n' > "$RF/etc/ubuntu-advantage/uaclient.conf"
}

# Um pacote por vez, para os testes olharem um coletor sem os outros ligados.
com_kcm_feedback() {
  mkdir -p "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings"
  : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings/kcm_feedback.so"
}
com_apt_news() {
  mkdir -p "$RF/usr/lib/ubuntu-advantage" "$RF/etc/ubuntu-advantage"
  : > "$RF/usr/lib/ubuntu-advantage/apt_news.py"
  printf 'contract_url: https://contracts.canonical.com\nlog_level: debug\n' > "$RF/etc/ubuntu-advantage/uaclient.conf"
}

# Pacotes que a base nao traz, mas que o hook precisa tratar se aparecerem.
com_popularity_contest() {
  mkdir -p "$RF/usr/sbin" "$RF/usr/share/popularity-contest"
  : > "$RF/usr/sbin/popularity-contest"
  printf '# padrao do pacote\nPARTICIPATE="no"\nENCRYPT="maybe"\n' > "$RF/usr/share/popularity-contest/default.conf"
}
com_ubuntu_report() {
  mkdir -p "$RF/usr/bin"
  : > "$RF/usr/bin/ubuntu-report"
}
com_motd_news() {
  printf '# Enable/disable the dynamic MOTD news service\nENABLED=1\nURLS="https://motd.ubuntu.com"\n' > "$RF/etc/default/motd-news"
}

aplicar() { sh "$HOOK"; }
verificar() { sh "$HOOK" verificar; }

# Estado de um coletor na saida do hook.
estado() { printf '%s\n' "$output" | sed -n "s/^coletor $1 *//p"; }

# --- testes ---------------------------------------------------------------------------------------------------

@test "T-COLET-01: o hook passa em sh -n" {
  run sh -n "$HOOK"
  [ "$status" -eq 0 ]
}

@test "T-COLET-02: imagem sem nenhum pacote de coleta: todos ausentes, passa" {
  run aplicar
  [ "$status" -eq 0 ]
  while IFS= read -r id; do
    [ "$(estado "$id")" = "ausente" ] || { echo "$id: $(estado "$id")"; return 1; }
  done < <(jq -r '.collectors[].id' "$COLETORES")
}

@test "T-COLET-03: padrao de fabrica da base: o hook desliga tudo e passa" {
  base_de_fabrica
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(estado user-feedback)" = "desligado" ]
  [ "$(estado apport)" = "desligado" ]
  [ "$(estado whoopsie)" = "desligado" ]
  [ "$(estado apt-news)" = "desligado" ]
  [ "$(estado release-check)" = "desligado" ]
  grep -qx 'enabled=0' "$RF/etc/default/apport"
  [ "$(readlink "$RF/etc/systemd/system/whoopsie.path")" = "/dev/null" ]
  [ "$(readlink "$RF/etc/systemd/system/whoopsie.service")" = "/dev/null" ]
  [ ! -e "$RF/etc/systemd/system/multi-user.target.wants/whoopsie.path" ]
  [ "$(readlink "$RF/etc/systemd/system/update-notifier-motd.timer")" = "/dev/null" ]
  grep -qx 'FeedbackLevel=0' "$RF/etc/xdg/PlasmaUserFeedback"
  grep -Eqx '  apt_news: false' "$RF/etc/ubuntu-advantage/uaclient.conf"
  grep -qx 'ua_config:' "$RF/etc/ubuntu-advantage/uaclient.conf"
  # O que ja estava no arquivo continua la.
  grep -qx 'contract_url: https://contracts.canonical.com' "$RF/etc/ubuntu-advantage/uaclient.conf"
}

@test "T-COLET-04: so conferir (verificar) reprova a base de fabrica e nao muda nada" {
  base_de_fabrica
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado apport)" = "ligado" ]
  [ "$(estado whoopsie)" = "ligado" ]
  [ "$(estado apt-news)" = "ligado" ]
  [ "$(estado release-check)" = "ligado" ]
  # O kcm_feedback desliga por padrao do codigo: sem arquivo, nao esta ligado.
  [ "$(estado user-feedback)" = "desligado" ]
  [[ "$output" == *"LIGADO"* ]]
  grep -qx 'enabled=1' "$RF/etc/default/apport"
  [ ! -e "$RF/etc/systemd/system/whoopsie.path" ]
  [ ! -e "$RF/etc/xdg/PlasmaUserFeedback" ]
}

@test "T-COLET-05: depois de aplicar, verificar passa; e aplicar de novo nao muda nada" {
  base_de_fabrica
  run aplicar
  [ "$status" -eq 0 ]
  run verificar
  [ "$status" -eq 0 ]
  cp -a "$RF" "$BATS_TEST_TMPDIR/antes"
  run aplicar
  [ "$status" -eq 0 ]
  diff -r "$BATS_TEST_TMPDIR/antes" "$RF"
}

@test "T-COLET-06: apport sem a linha enabled (o apport assume ligado) reprova e o hook corrige" {
  base_de_fabrica
  printf '# sem a linha\n' > "$RF/etc/default/apport"
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado apport)" = "ligado" ]
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'enabled=0' "$RF/etc/default/apport"
}

@test "T-COLET-07: KUserFeedback ligado no arquivo do sistema ou no skel reprova e o hook zera" {
  com_kcm_feedback
  mkdir -p "$RF/etc/xdg" "$RF/etc/skel/.config"
  printf '[Global]\nFeedbackLevel=2\n' > "$RF/etc/xdg/PlasmaUserFeedback"
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado user-feedback)" = "ligado" ]
  rm "$RF/etc/xdg/PlasmaUserFeedback"
  printf '[Global]\nFeedbackLevel=3\n' > "$RF/etc/skel/.config/PlasmaUserFeedback"
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado user-feedback)" = "ligado" ]
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'FeedbackLevel=0' "$RF/etc/skel/.config/PlasmaUserFeedback"
  grep -qx 'FeedbackLevel=0' "$RF/etc/xdg/PlasmaUserFeedback"
}

@test "T-COLET-08: popularity-contest com PARTICIPATE yes reprova e o hook volta para no" {
  com_popularity_contest
  run verificar
  [ "$status" -eq 0 ]
  [ "$(estado popularity-contest)" = "desligado" ]
  printf 'PARTICIPATE="yes"\n' > "$RF/etc/popularity-contest.conf"
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado popularity-contest)" = "ligado" ]
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'PARTICIPATE="no"' "$RF/etc/popularity-contest.conf"
}

@test "T-COLET-09: popularity-contest ligado so no padrao do pacote tambem reprova" {
  com_popularity_contest
  sed -i 's/^PARTICIPATE=.*/PARTICIPATE="yes"/' "$RF/usr/share/popularity-contest/default.conf"
  run verificar
  [ "$status" -eq 1 ]
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'PARTICIPATE="no"' "$RF/etc/popularity-contest.conf"
}

@test "T-COLET-10: motd-news com ENABLED=1 reprova e o hook desliga" {
  com_motd_news
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado motd-news)" = "ligado" ]
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(estado motd-news)" = "desligado" ]
  grep -qx 'ENABLED=0' "$RF/etc/default/motd-news"
  grep -qx 'URLS="https://motd.ubuntu.com"' "$RF/etc/default/motd-news"
}

@test "T-COLET-11: ubuntu-report instalado reprova; o hook mascara a unidade e esconde o autostart" {
  com_ubuntu_report
  run verificar
  [ "$status" -eq 1 ]
  [ "$(estado ubuntu-report)" = "ligado" ]
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(estado ubuntu-report)" = "desligado" ]
  [ "$(readlink "$RF/etc/systemd/user/ubuntu-report.path")" = "/dev/null" ]
  grep -qx 'Hidden=true' "$RF/etc/skel/.config/autostart/ubuntu-report-on-upgrade.desktop"
}

@test "T-COLET-12: uaclient.conf com bloco ua_config: a linha entra uma vez, dentro do bloco" {
  com_apt_news
  printf 'contract_url: https://contracts.canonical.com\nua_config:\n  http_proxy: null\n' > "$RF/etc/ubuntu-advantage/uaclient.conf"
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(grep -c 'apt_news' "$RF/etc/ubuntu-advantage/uaclient.conf")" -eq 1 ]
  grep -qx '  http_proxy: null' "$RF/etc/ubuntu-advantage/uaclient.conf"
  # apt_news: true vira false, sem duplicar.
  printf 'ua_config:\n  apt_news: true\n' > "$RF/etc/ubuntu-advantage/uaclient.conf"
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(grep -c 'apt_news' "$RF/etc/ubuntu-advantage/uaclient.conf")" -eq 1 ]
  grep -qx '  apt_news: false' "$RF/etc/ubuntu-advantage/uaclient.conf"
}

@test "T-COLET-13: uaclient.conf sem quebra de linha no fim nao junta as linhas" {
  com_apt_news
  printf 'contract_url: https://contracts.canonical.com' > "$RF/etc/ubuntu-advantage/uaclient.conf"
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'contract_url: https://contracts.canonical.com' "$RF/etc/ubuntu-advantage/uaclient.conf"
  grep -qx 'ua_config:' "$RF/etc/ubuntu-advantage/uaclient.conf"
}

@test "T-COLET-14: a saida lista, na ordem, todos os ids de coletores.json" {
  base_de_fabrica
  run aplicar
  [ "$status" -eq 0 ]
  esperados="$(jq -r '.collectors[].id' "$COLETORES")"
  obtidos="$(printf '%s\n' "$output" | sed -n 's/^coletor \([^ ]*\) .*/\1/p')"
  [ "$obtidos" = "$esperados" ]
}

@test "T-COLET-15: o estado final de cada coletor bate com isoDefault de coletores.json (so os do padrao de fabrica)" {
  base_de_fabrica
  run aplicar
  [ "$status" -eq 0 ]
  # Na base de fabrica acima estao instalados user-feedback, apport, whoopsie, apt-news e release-check: "off".
  for id in user-feedback apport whoopsie apt-news release-check; do
    [ "$(jq -r --arg id "$id" '.collectors[] | select(.id == $id) | .isoDefault' "$COLETORES")" = "off" ]
    [ "$(estado "$id")" = "desligado" ]
  done
  # E os que a base nao traz: "absent".
  for id in popularity-contest ubuntu-report motd-news; do
    [ "$(jq -r --arg id "$id" '.collectors[] | select(.id == $id) | .isoDefault' "$COLETORES")" = "absent" ]
    [ "$(estado "$id")" = "ausente" ]
  done
}

@test "T-COLET-16: argumento desconhecido e erro de uso (2), sem mexer em nada" {
  base_de_fabrica
  run sh "$HOOK" qualquer-coisa
  [ "$status" -eq 2 ]
  grep -qx 'enabled=1' "$RF/etc/default/apport"
}

@test "T-COLET-17: o hook roda depois dos de pacotes e configuracao (numero maior que o do painel)" {
  [ -f "$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0160-configuracoes-painel.hook.chroot" ]
  [ -f "$HOOK" ]
}
