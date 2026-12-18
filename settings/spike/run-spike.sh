#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Roda DENTRO do conteiner ubuntu:26.04 (veja scripts/build-settings-spike.sh). Compila o KCM
# de Aparencia e o prototipo, instala os KCMs do KDE a testar e mede (spike CF21, #148).
# Entrada: /src (repositorio, somente leitura). Saida: /out (resultados.md e brutos).
set -euo pipefail
# Os programas do jq usam $ entre aspas simples, de proposito.
# shellcheck disable=SC2016

export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
OUT=/out
mkdir -p "$OUT"
# O conteiner roda como root e o mktemp cria arquivos 0600: o upload-artifact do runner
# (outro usuario) precisa ler tudo, mesmo se o script falhar no meio.
trap 'chmod -R a+rX "$OUT"' EXIT
RUNS=${RUNS:-5}

# Modulos da lista da issue #148 (ids dos plugins em plasma/kcms/systemsettings[_qwidgets]).
MODULES=(kcm_danos_appearance kcm_pulseaudio kcm_bluetooth kcm_kscreen kcm_users kcm_access
  kcm_powerdevilprofilesconfig kcm_notifications kcm_networkmanagement kcm_clock)

echo "::group::apt: ferramentas de build"
apt-get update
apt-get install -y --no-install-recommends \
  build-essential cmake ninja-build extra-cmake-modules gettext file jq apt-file dbus procps locales \
  qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools \
  libkf6coreaddons-dev libkf6i18n-dev libkf6kcmutils-dev libkirigami-dev \
  qml6-module-org-kde-kirigami qml6-module-org-kde-kcmutils \
  qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
  qml6-module-qtquick-window qml6-module-qtquick-templates qml6-module-qtqml-workerscript
# Estilo dos controles (opcional): sem ele o Kirigami cai no estilo basico do Qt.
apt-get install -y --no-install-recommends qml6-module-org-kde-qqc2-desktop-style || true
echo "::endgroup::"

echo "::group::compilar e instalar o KCM de Aparencia e o prototipo"
rm -rf /work && mkdir /work && cp -a /src/kcm /src/settings /work/ && cd /work
cmake -S kcm/appearance -B build/kcm -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build build/kcm
QT_QPA_PLATFORM=offscreen ctest --test-dir build/kcm --output-on-failure
cmake --install build/kcm
cmake -S settings -B build/settings -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build build/settings
cmake --install build/settings
echo "::endgroup::"

echo "::group::apt: pacotes dos KCMs do KDE"
apt-file update
: > "$OUT/pacotes.tsv"
for m in "${MODULES[@]}"; do
  case "$m" in kcm_danos_*) continue ;; esac
  pkgs=$(apt-file search --regexp "/plasma/kcms/systemsettings(_qwidgets)?/${m}\.so\$" | cut -d: -f1 | sort -u || true)
  if [ -z "$pkgs" ]; then
    printf '%s\t-\tnao achado no Contents\n' "$m" >> "$OUT/pacotes.tsv"
    continue
  fi
  for p in $pkgs; do
    if apt-get install -y --no-install-recommends "$p" >"$OUT/apt-$p.log" 2>&1; then
      v=$(dpkg-query -W -f='${Version}' "$p")
      pockets=$(apt-cache madison "$p" | awk -F'|' '{gsub(/ /,"",$2); gsub(/^ +| +$/,"",$3); print $2"@"$3}' | tr '\n' ' ')
      printf '%s\t%s\t%s\t%s\n' "$m" "$p" "$v" "$pockets" >> "$OUT/pacotes.tsv"
    else
      printf '%s\t%s\tinstalacao falhou\n' "$m" "$p" >> "$OUT/pacotes.tsv"
    fi
  done
done
echo "::endgroup::"

# pt-BR de verdade para o teste de traducao (com LC_ALL=C o gettext ignora LANGUAGE).
locale-gen pt_BR.UTF-8

# Ambiente de execucao: sem Plasma, sem tela.
mkdir -p /tmp/xdg /tmp/fakebin
chmod 700 /tmp/xdg
cp /src/kcm/appearance/tests/fake-danos-appearance /tmp/fakebin/danos-appearance
chmod +x /tmp/fakebin/danos-appearance
export XDG_RUNTIME_DIR=/tmp/xdg QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export PATH=/tmp/fakebin:$PATH

# Um processo por modulo (um defeito nao derruba os outros). Uma linha SPIKE_RESULT por execucao.
# PROBE_LOCALE=pt_BR.UTF-8 roda a sonda nesse idioma (padrao: o C.UTF-8 do conteiner).
probe() { # probe <modulo> [args extra...]; imprime o JSON ou um JSON de falha
  local m=$1 home log rc=0 loc=${PROBE_LOCALE:-C.UTF-8}
  shift
  home=$(mktemp -d /tmp/home.XXXXXX)
  log=$(mktemp /tmp/probe.XXXXXX)
  HOME=$home FAKE_DIR=$home XDG_CONFIG_HOME=$home/.config LC_ALL=$loc LANG=$loc LANGUAGE=${loc%%.*} \
    timeout 90 dbus-run-session -- danos-settings-spike --probe "$m" "$@" >"$log" 2>&1 || rc=$?
  if grep -q '^SPIKE_RESULT ' "$log"; then
    grep '^SPIKE_RESULT ' "$log" | tail -1 | cut -d' ' -f2- | jq -c --argjson rc "$rc" '. + {exit: $rc}'
  else
    jq -cn --arg m "$m" --argjson rc "$rc" --arg tail "$(tail -c 400 "$log" | tr '\n' ' ')" \
      '{module: $m, loaded: false, error: "processo sem resultado", exit: $rc, messages: [$tail]}'
  fi
  cp "$log" "$OUT/log-$(basename "$home")-$m.txt"
}

echo "::group::tabela de modulos"
: > "$OUT/modulos.jsonl"
for m in "${MODULES[@]}"; do
  probe "$m" | tee -a "$OUT/modulos.jsonl"
done
echo "::endgroup::"

echo "::group::medicoes da Aparencia ($RUNS execucoes)"
probe kcm_danos_appearance >/dev/null # aquece o cache de disco
: > "$OUT/medicoes.jsonl"
for _ in $(seq "$RUNS"); do probe kcm_danos_appearance | tee -a "$OUT/medicoes.jsonl"; done
echo "::endgroup::"

echo "::group::botoes e Desfazer"
probe kcm_danos_spike_probe --exercise | tee "$OUT/botoes.json"
probe kcm_danos_appearance --exercise | tee "$OUT/aparencia-exercicio.json"
echo "::endgroup::"

echo "::group::traducao pt-BR"
PROBE_LOCALE=pt_BR.UTF-8 probe kcm_danos_appearance --exercise | tee "$OUT/traducao.json"
echo "::endgroup::"

echo "::group::resumo"
{
  echo "## Versoes"
  echo
  echo '```'
  dpkg-query -W libkf6kcmutils6 libkf6kcmutilsquick6 qml6-module-org-kde-kcmutils libkirigami-dev qt6-declarative-dev systemsettings 2>/dev/null || true
  echo '```'
  echo
  echo "## Pacotes dos KCMs (modulo, pacote, versao, origens)"
  echo
  echo '```'
  cat "$OUT/pacotes.tsv"
  echo '```'
  echo
  echo "## Modulos"
  echo
  echo '| modulo | carregou | botoes | erros QML | abrir ate a imagem (ms) | RSS (MiB) | erro |'
  echo '|---|---|---|---|---|---|---|'
  jq -r '"| \(.module) | \(.loaded) | \(.buttons // "-") | \(.qml_errors // "-") | \(.open_to_frame_ms // "-") | \(if .rss_kib then (.rss_kib/1024|floor) else "-" end) | \((.error // "")[0:120]) |"' "$OUT/modulos.jsonl"
  echo
  echo "## Medicoes da Aparencia"
  echo
  jq -s -r 'map(select(.loaded and .time_first_frame_ms >= 0)) | if length == 0 then "nenhuma execucao abriu a pagina" else "execucoes: \(length); primeira imagem estimada sem a espera da sonda (ms): min \(map(.estimated_first_frame_ms)|min), mediana \(map(.estimated_first_frame_ms)|sort|.[(length/2|floor)]), max \(map(.estimated_first_frame_ms)|max); janela vazia pronta (ms): mediana \(map(.time_window_ms)|sort|.[(length/2|floor)]); RSS (MiB): antes da pagina \(map(.rss_before_page_kib)|max/1024|floor), com a pagina max \(map(.rss_kib)|max/1024|floor), pico \(map(.rss_peak_kib)|max/1024|floor); abrir o modulo ate a primeira imagem (ms): mediana \(map(.open_to_frame_ms)|sort|.[(length/2|floor)])" end' "$OUT/medicoes.jsonl"
  echo
  echo "## Botoes (KCM de teste)"
  echo
  echo '```json'
  jq '.exercise' "$OUT/botoes.json"
  echo '```'
  echo
  echo "## Aparencia: efeito no danos-appearance e Desfazer"
  echo
  echo '```json'
  jq '{exercise, inherited}' "$OUT/aparencia-exercicio.json"
  echo '```'
  echo
  echo "## Traducao (LC_ALL=pt_BR.UTF-8)"
  echo
  echo '```json'
  jq '{translated: .inherited.translated_light, qml_errors}' "$OUT/traducao.json"
  echo '```'
} | tee "$OUT/resultados.md"