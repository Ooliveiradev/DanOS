#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Build reproduzivel (#20, RNF05): scripts/repro.sh (lockfile, comparacao, Firefox novo) e as entradas fixas em
# iso/base.conf e scripts/build-iso.sh. A build de verdade e a comparacao de duas ISOs rodam so no CI.

REPRO="$BATS_TEST_DIRNAME/../../scripts/repro.sh"
RAIZ="$BATS_TEST_DIRNAME/../.."

setup() {
  export TMPDIR="$BATS_TEST_TMPDIR"
  printf 'bash 5.2-1\napt 3.0.0\nzlib1g 1:1.3-1\n' > "$BATS_TEST_TMPDIR/manifesto.txt"
}

@test "T-REPRO-01: sem argumentos mostra o uso e sai com 2" {
  run "$REPRO"
  [ "$status" -eq 2 ]
  [[ "$output" == *"repro.sh conferir"* ]]
}

@test "T-REPRO-02: atualizar grava o lockfile ordenado e conferir aceita o mesmo manifesto" {
  run "$REPRO" atualizar "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 0 ]
  grep -q '^# ' "$BATS_TEST_TMPDIR/lock"
  [ "$(grep -v '^#' "$BATS_TEST_TMPDIR/lock" | head -n 1)" = "apt 3.0.0" ]
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 0 ]
  [[ "$output" == *"OK: o manifesto da build (3 pacotes)"* ]]
}

@test "T-REPRO-03: conferir ignora a ordem das linhas do manifesto" {
  "$REPRO" atualizar "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/lock"
  printf 'zlib1g 1:1.3-1\napt 3.0.0\nbash 5.2-1\n' > "$BATS_TEST_TMPDIR/outra-ordem.txt"
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/outra-ordem.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 0 ]
}

@test "T-REPRO-04: versao diferente reprova e mostra a diferenca" {
  "$REPRO" atualizar "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/lock"
  printf 'bash 5.2-2\napt 3.0.0\nzlib1g 1:1.3-1\n' > "$BATS_TEST_TMPDIR/novo.txt"
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/novo.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 1 ]
  [[ "$output" == *"o conjunto de pacotes da ISO mudou"* ]]
  [[ "$output" == *"< bash 5.2-1"* ]]
  [[ "$output" == *"> bash 5.2-2"* ]]
  [[ "$output" == *"scripts/repro.sh atualizar"* ]]
}

@test "T-REPRO-05: pacote a mais ou a menos reprova" {
  "$REPRO" atualizar "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/lock"
  printf 'apt 3.0.0\nbash 5.2-1\n' > "$BATS_TEST_TMPDIR/menos.txt"
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/menos.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 1 ]
  [[ "$output" == *"< zlib1g 1:1.3-1"* ]]
}

@test "T-REPRO-06: lockfile ausente ou manifesto vazio reprova com mensagem" {
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/manifesto.txt" "$BATS_TEST_TMPDIR/nao-existe"
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta o lockfile"* ]]
  : > "$BATS_TEST_TMPDIR/vazio.txt"
  run "$REPRO" conferir "$BATS_TEST_TMPDIR/vazio.txt" "$BATS_TEST_TMPDIR/lock"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao encontrado ou vazio"* ]]
}

@test "T-REPRO-07: ISOs identicas: relatorio diz bit a bit, sem precisar do diffoscope" {
  echo conteudo > "$BATS_TEST_TMPDIR/a.iso"
  cp "$BATS_TEST_TMPDIR/a.iso" "$BATS_TEST_TMPDIR/b.iso"
  run "$REPRO" comparar "$BATS_TEST_TMPDIR/a.iso" "$BATS_TEST_TMPDIR/b.iso" "$BATS_TEST_TMPDIR/saida/relatorio.md"
  [ "$status" -eq 0 ]
  [[ "$output" == *"identicas bit a bit"* ]]
  grep -q 'identicas bit a bit' "$BATS_TEST_TMPDIR/saida/relatorio.md"
}

@test "T-REPRO-08: ISOs diferentes: grava as diferencas do diffoscope no relatorio" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  # diffoscope de mentira: escreve o --text e sai com 1, como o de verdade quando ha diferenca.
  cat > "$BATS_TEST_TMPDIR/bin/diffoscope" << 'EOF'
#!/bin/sh
[ "$1" = "--text" ] || exit 9
printf 'diferenca: carimbo de data\n' > "$2"
exit 1
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/diffoscope"
  echo um > "$BATS_TEST_TMPDIR/a.iso"
  echo dois > "$BATS_TEST_TMPDIR/b.iso"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPRO" comparar "$BATS_TEST_TMPDIR/a.iso" "$BATS_TEST_TMPDIR/b.iso" "$BATS_TEST_TMPDIR/saida/relatorio.md"
  [ "$status" -eq 0 ]
  [[ "$output" == *"as ISOs diferem"* ]]
  [[ "$output" == *"diferenca: carimbo de data"* ]]
  [ -s "$BATS_TEST_TMPDIR/saida/diffoscope.txt" ]
}

@test "T-REPRO-09: firefox-novo avisa quando ha versao mais nova e nunca reprova" {
  cat > "$BATS_TEST_TMPDIR/Packages" << 'EOF'
Package: firefox
Version: 162.0.2~build1

Package: firefox-l10n-pt-br
Version: 999.0~build1

Package: firefox
Version: 163.0~build1
EOF
  DANOS_MOZILLA_PACKAGES="$BATS_TEST_TMPDIR/Packages" run "$REPRO" firefox-novo "162.0.2~build1"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Ha Firefox mais novo que o fixado"* ]]
  [[ "$output" == *"163.0~build1"* ]]
  DANOS_MOZILLA_PACKAGES="$BATS_TEST_TMPDIR/Packages" run "$REPRO" firefox-novo "163.0~build1"
  [ "$status" -eq 0 ]
  [[ "$output" == *"e o mais novo"* ]]
}

@test "T-REPRO-10: iso/base.conf traz SNAPSHOT_ID no formato do servico e a versao do Firefox" {
  run bash -c ". '$RAIZ/iso/base.conf' && printf '%s|%s' \"\$SNAPSHOT_ID\" \"\$MOZILLA_FIREFOX_VERSION\""
  [ "$status" -eq 0 ]
  [[ "${output%%|*}" =~ ^[0-9]{8}T[0-9]{6}Z$ ]]
  [[ "${output#*|}" =~ ^[0-9]+\.[0-9.]+~build[0-9]+$ ]]
}

@test "T-REPRO-11: iso/packages.lock esta ordenado, sem duplicatas e traz o firefox fixado" {
  lock="$RAIZ/iso/packages.lock"
  [ -s "$lock" ]
  grep -v '^#' "$lock" > "$BATS_TEST_TMPDIR/lock.txt"
  LC_ALL=C sort -c -u "$BATS_TEST_TMPDIR/lock.txt"
  versao="$(. "$RAIZ/iso/base.conf" && printf '%s' "$MOZILLA_FIREFOX_VERSION")"
  grep -qx "firefox $versao" "$lock"
  grep -qx "firefox-l10n-pt-br $versao" "$lock"
}

# Guarda estatica: confere que o fonte do script mantem as medidas. O comportamento real e provado pela build do CI
# (job build: instantaneo lido de snapshot.ubuntu.com) e pelo job reprodutibilidade.
@test "T-REPRO-12: build-iso.sh usa o instantaneo, tempos fixos no squashfs e ordem estavel" {
  script="$RAIZ/scripts/build-iso.sh"
  grep -q 'APT::Snapshot' "$script"
  grep -q -- '-mkfs-time "\$SOURCE_DATE_EPOCH" -all-time "\$SOURCE_DATE_EPOCH" -reproducible' "$script"
  grep -q 'LC_ALL=C sort > /tmp/manifest.txt' "$script"
  grep -q 'touch -h -d "@\$SOURCE_DATE_EPOCH"' "$script"
  # O instantaneo vale so na build: a ISO final nao leva o arquivo de configuracao do apt.
  grep -q 'rm -f /etc/apt/apt.conf.d/50danos-snapshot' "$script"
  [ -d "$RAIZ/iso/config/includes.chroot/etc/apt" ]
  run grep -rq 'APT::Snapshot' "$RAIZ/iso/config/includes.chroot"
  [ "$status" -eq 1 ]
  # O pin do Firefox nao pode ir para o sistema instalado (travaria as atualizacoes de seguranca).
  [ -d "$RAIZ/iso/config/includes.chroot/etc/apt/preferences.d" ]
  run grep -rqE 'Pin: version' "$RAIZ/iso/config/includes.chroot/etc/apt/preferences.d"
  [ "$status" -eq 1 ]
}

@test "T-REPRO-13: build-iso.sh recusa SOURCE_DATE_EPOCH invalido" {
  run env CI=true SOURCE_DATE_EPOCH=ontem DANOS_DEBS_DIR=/nada "$RAIZ/scripts/build-iso.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SOURCE_DATE_EPOCH ausente ou invalido"* ]]
}

@test "T-REPRO-14: ISOs diferentes sem diffoscope instalado: falha com a instrucao e sem relatorio" {
  echo um > "$BATS_TEST_TMPDIR/a.iso"
  echo dois > "$BATS_TEST_TMPDIR/b.iso"
  # PATH so com o que o script usa, sem diffoscope.
  mkdir -p "$BATS_TEST_TMPDIR/sem-diffoscope"
  for cmd in sha256sum cut dirname mkdir stat cat mktemp rm; do ln -s "$(command -v "$cmd")" "$BATS_TEST_TMPDIR/sem-diffoscope/$cmd"; done
  bash_bin="$(command -v bash)"
  PATH="$BATS_TEST_TMPDIR/sem-diffoscope" run "$bash_bin" "$REPRO" comparar "$BATS_TEST_TMPDIR/a.iso" "$BATS_TEST_TMPDIR/b.iso" "$BATS_TEST_TMPDIR/saida/relatorio.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta o diffoscope"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/saida/relatorio.md" ]
}