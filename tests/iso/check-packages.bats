#!/usr/bin/env bats
# Testes do scripts/check-packages.sh (listas de pacotes da ISO contra o indice da base, #11).
# Usam um indice local (DANOS_INDEX_DIR), sem rede.

SCRIPT="$BATS_TEST_DIRNAME/../../scripts/check-packages.sh"

setup() {
  IDX="$BATS_TEST_TMPDIR/indice"
  LISTS="$BATS_TEST_TMPDIR/listas"
  mkdir -p "$IDX" "$LISTS"
  {
    for p in kde-plasma-desktop plasma-discover kde-spectacle firefox discover jq; do
      printf 'Package: %s\nVersion: 1\nArchitecture: amd64\n\n' "$p"
    done
  } > "$IDX/Packages"
  export DANOS_INDEX_DIR="$IDX" DANOS_LISTS_DIR="$LISTS"
}

@test "T-ISO-01: todos os pacotes existem no indice, codigo 0" {
  printf '# comentario\nkde-plasma-desktop\n\nplasma-discover  # Discover do KDE\n' > "$LISTS/a.list.chroot"
  printf 'jq\n' > "$LISTS/b.list.chroot"
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"OK: 3 pacote(s)"* ]]
}

@test "T-ISO-02: pacote ausente do indice reprova e nomeia o pacote e a lista" {
  printf 'kde-plasma-desktop\nspectacle\n' > "$LISTS/a.list.chroot"
  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"AUSENTE: spectacle em a.list.chroot"* ]]
}

@test "T-ISO-03: pacote proibido reprova mesmo existindo no indice (firefox, discover)" {
  printf 'firefox\ndiscover\n' > "$LISTS/a.list.chroot"
  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PROIBIDO: firefox"* ]]
  [[ "$output" == *"PROIBIDO: discover"* ]]
}

@test "T-ISO-04: nome so casa inteiro (kde nao casa com kde-spectacle)" {
  printf 'kde\n' > "$LISTS/a.list.chroot"
  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"AUSENTE: kde em"* ]]
}

@test "T-ISO-05: sem nenhuma lista, falha com codigo 2" {
  run bash "$SCRIPT"
  [ "$status" -eq 2 ]
}

@test "T-ISO-06: indice vazio falha com codigo 2" {
  : > "$IDX/Packages"
  printf 'jq\n' > "$LISTS/a.list.chroot"
  run bash "$SCRIPT"
  [ "$status" -eq 2 ]
}

@test "listas reais nao pedem firefox nem o pacote discover" {
  ! grep -rxE 'firefox|discover|calamares-settings-ubuntu|spectacle' "$BATS_TEST_DIRNAME/../../iso/config/package-lists"
}
