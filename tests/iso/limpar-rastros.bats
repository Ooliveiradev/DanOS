#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/limpar-rastros-build.sh (#20, RNF05, R30-1): ultimo passo da personalizacao. Esvazia os registros da build, apaga o
# aux-cache do ldconfig e o metadado do command-not-found e refaz o cache do fontconfig com datas fixas.
# Raiz de mentira em DANOS_LIMPEZA_ROOT e um fc-cache de mentira no PATH; a build de verdade roda so no CI.

LIMPAR="$BATS_TEST_DIRNAME/../../scripts/limpar-rastros-build.sh"
RAIZ="$BATS_TEST_DIRNAME/../.."

setup() {
  export TMPDIR="$BATS_TEST_TMPDIR"
  R="$BATS_TEST_TMPDIR/raiz"
  mkdir -p "$R/var/log/apt" "$R/var/cache/ldconfig" "$R/var/lib/command-not-found" "$R/var/cache/fontconfig" \
    "$R/usr/share/fonts/truetype/teste"
  for f in var/log/apt/history.log var/log/apt/term.log var/log/dpkg.log var/log/alternatives.log; do
    echo "Start-Date: 2026-12-22  10:00:00" > "$R/$f"
  done
  chmod 0640 "$R/var/log/apt/term.log"
  echo lixo > "$R/var/cache/ldconfig/aux-cache"
  echo '{"hora": 1}' > "$R/var/lib/command-not-found/commands.db.metadata"
  echo banco > "$R/var/lib/command-not-found/commands.db"
  export DANOS_LIMPEZA_ROOT="$R"
  export SOURCE_DATE_EPOCH=1700000000
  # fc-cache de mentira: -v lista os diretorios; -f grava um cache com a data do diretorio e guarda o SOURCE_DATE_EPOCH.
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN"
  cat > "$BIN/fc-cache" << 'EOF'
#!/bin/sh
raiz=""
forcar=0
verboso=0
while [ $# -gt 0 ]; do
  case "$1" in
    -y) raiz="$2"; shift ;;
    -f) forcar=1 ;;
    -v) verboso=1 ;;
  esac
  shift
done
if [ "$verboso" = 1 ] && [ "$forcar" = 0 ]; then
  echo "/usr/share/fonts: skipping, existing cache is valid: 0 fonts, 1 dirs"
  echo "/usr/share/fonts/truetype/teste: caching, 2 fonts, 0 dirs"
  exit 0
fi
[ "$forcar" = 1 ] || exit 0
stat -c %Y "$raiz/usr/share/fonts/truetype/teste" > "$raiz/var/cache/fontconfig/teste-le64.cache-9"
echo "SDE=${SOURCE_DATE_EPOCH:-}" >> "$raiz/var/cache/fontconfig/teste-le64.cache-9"
EOF
  chmod +x "$BIN/fc-cache"
  PATH="$BIN:$PATH"
}

@test "T-LIMPA-01: esvazia os quatro registros e mantem os arquivos e o modo" {
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  for f in var/log/apt/history.log var/log/apt/term.log var/log/dpkg.log var/log/alternatives.log; do
    [ -f "$R/$f" ]
    [ ! -s "$R/$f" ]
  done
  [ "$(stat -c %a "$R/var/log/apt/term.log")" = 640 ]
}

@test "T-LIMPA-02: registro que falta e criado vazio com o modo do pacote" {
  rm "$R/var/log/apt/history.log" "$R/var/log/apt/term.log"
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  [ -f "$R/var/log/apt/history.log" ] && [ ! -s "$R/var/log/apt/history.log" ]
  [ "$(stat -c %a "$R/var/log/apt/history.log")" = 644 ]
  [ "$(stat -c %a "$R/var/log/apt/term.log")" = 640 ]
}

@test "T-LIMPA-03: esvaziar no lugar preserva o inode (dono e modo)" {
  antes="$(stat -c %i "$R/var/log/dpkg.log")"
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  [ "$(stat -c %i "$R/var/log/dpkg.log")" = "$antes" ]
}

@test "T-LIMPA-04: apaga as copias rotacionadas dos registros" {
  echo velho > "$R/var/log/dpkg.log.1"
  echo velho > "$R/var/log/apt/history.log.1.gz"
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  [ ! -e "$R/var/log/dpkg.log.1" ]
  [ ! -e "$R/var/log/apt/history.log.1.gz" ]
}

@test "T-LIMPA-05: apaga o aux-cache do ldconfig e o metadado do command-not-found, mas nao o banco" {
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  [ ! -e "$R/var/cache/ldconfig/aux-cache" ]
  [ ! -e "$R/var/lib/command-not-found/commands.db.metadata" ]
  [ -f "$R/var/lib/command-not-found/commands.db" ]
}

@test "T-LIMPA-06: fontes recebem SOURCE_DATE_EPOCH e o cache e refeito com essa data" {
  touch -d '2026-01-01' "$R/usr/share/fonts/truetype/teste"
  run "$LIMPAR"
  [ "$status" -eq 0 ]
  [ "$(stat -c %Y "$R/usr/share/fonts/truetype/teste")" = 1700000000 ]
  [ "$(head -n 1 "$R/var/cache/fontconfig/teste-le64.cache-9")" = 1700000000 ]
  grep -q '^SDE=1700000000$' "$R/var/cache/fontconfig/teste-le64.cache-9"
}

@test "T-LIMPA-07: duas execucoes com datas diferentes dos diretorios geram o mesmo cache" {
  touch -d '2026-01-01' "$R/usr/share/fonts/truetype/teste"
  "$LIMPAR" > /dev/null
  cp "$R/var/cache/fontconfig/teste-le64.cache-9" "$BATS_TEST_TMPDIR/a"
  touch -d '2026-06-30 12:34:56' "$R/usr/share/fonts/truetype/teste"
  rm "$R/var/cache/fontconfig/teste-le64.cache-9"
  "$LIMPAR" > /dev/null
  cmp "$BATS_TEST_TMPDIR/a" "$R/var/cache/fontconfig/teste-le64.cache-9"
}

@test "T-LIMPA-08: sem SOURCE_DATE_EPOCH reprova" {
  unset SOURCE_DATE_EPOCH
  run "$LIMPAR"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SOURCE_DATE_EPOCH ausente ou invalido"* ]]
}

@test "T-LIMPA-09: reprova se o fc-cache nao gerar cache" {
  printf '#!/bin/sh\nexit 0\n' > "$BIN/fc-cache"
  rm -f "$R"/var/cache/fontconfig/*
  run "$LIMPAR"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao gerou nenhum cache"* ]]
}

@test "T-LIMPA-10: o build-iso roda o script como ultimo passo do chroot, depois do ultimo apt" {
  grep -q 'limpar-rastros-build.sh' "$RAIZ/scripts/build-iso.sh"
  # A chamada vem depois do manifesto e do apt-get clean (nada do apt/dpkg pode rodar depois dela).
  linha_limpar="$(grep -n 'bash /tmp/danos/limpar-rastros-build.sh' "$RAIZ/scripts/build-iso.sh" | head -n 1 | cut -d: -f1)"
  linha_manifest="$(grep -n 'LC_ALL=C sort > /tmp/manifest.txt' "$RAIZ/scripts/build-iso.sh" | head -n 1 | cut -d: -f1)"
  linha_versao="$(grep -n "apt-versao.txt$" "$RAIZ/scripts/build-iso.sh" | head -n 1 | cut -d: -f1)"
  [ -n "$linha_limpar" ] && [ "$linha_limpar" -gt "$linha_manifest" ] && [ "$linha_limpar" -gt "$linha_versao" ]
  # E e o ULTIMO comando da funcao chroot_customize: a proxima linha util e o "}" que a fecha.
  proxima="$(sed -n "$((linha_limpar + 1))p" "$RAIZ/scripts/build-iso.sh")"
  [ "$proxima" = "}" ]
}

@test "T-LIMPA-11: o script passa pelo shellcheck e e executavel" {
  [ -x "$LIMPAR" ]
  if command -v shellcheck > /dev/null; then shellcheck "$LIMPAR"; fi
}
