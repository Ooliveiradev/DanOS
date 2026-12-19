#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Compila e testa o app de Configuracoes (settings/, CF22, #149) dentro de um conteiner
# Ubuntu 26.04, a base do DanOS (ADR 0003). Requer Docker ou Podman. Os resultados saem em
# .build/settings/ (metricas, capturas de tela e log dos testes). Pensado para o CI; evite rodar
# na maquina de desenvolvimento.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman || true)"
if [ -z "$ENGINE" ]; then
  echo "build-settings.sh: instale Docker ou Podman." >&2
  exit 1
fi
# Mesma imagem do scripts/build-kcm.sh, fixada por digest (RNF05, docs/seguranca-ci.md).
BASE_IMAGE="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"

mkdir -p "$ROOT/.build/settings"

# As variaveis abaixo expandem dentro do conteiner, de proposito.
# shellcheck disable=SC2016
"$ENGINE" run --rm \
  -v "$ROOT/settings:/src:ro" -v "$ROOT/.build/settings:/out" \
  -v "$ROOT/scripts/check-settings-installed.sh:/check-installed.sh:ro" \
  "$BASE_IMAGE" bash -euxc '
    set -o pipefail
    export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
    # O conteiner roda como root: o upload-artifact do runner (outro usuario) precisa ler tudo.
    trap "chmod -R a+rX /out" EXIT
    apt-get update
    apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build extra-cmake-modules gettext dpkg-dev file dbus procps locales \
      desktop-file-utils qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools \
      libkf6coreaddons-dev libkf6dbusaddons-dev libkf6i18n-dev libkf6kcmutils-dev libkirigami-dev \
      qml6-module-org-kde-kirigami qml6-module-org-kde-kcmutils \
      qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
      qml6-module-qtquick-window qml6-module-qtquick-templates qml6-module-qtqml-workerscript
    # Estilo dos controles (opcional): sem ele o Kirigami cai no estilo basico do Qt.
    apt-get install -y --no-install-recommends qml6-module-org-kde-qqc2-desktop-style || true
    rm -rf /work && mkdir /work && cp -a /src/. /work/ && cd /work

    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
    cmake --build build

    # Ambiente de execucao: sem Plasma, sem tela.
    mkdir -p /tmp/xdg /tmp/home /out/capturas
    chmod 700 /tmp/xdg
    export HOME=/tmp/home XDG_RUNTIME_DIR=/tmp/xdg QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    export DANOS_SETTINGS_METRICS_FILE=/out/metricas.txt DANOS_SETTINGS_SHOT_DIR=/out/capturas
    : > /out/metricas.txt
    dbus-run-session -- ctest --test-dir build --output-on-failure -V 2>&1 | tee /out/ctest.log

    # Lint do QML e do lancador (o resultado do ctest acima ja cobre --page, a instancia unica
    # e o encerramento sem processo residente: testes launch, shell e instance).
    /usr/lib/qt6/bin/qmllint ui/*.qml
    desktop-file-validate build/danos-settings.desktop

    # Instalacao em area de teste: o app, o lancador e o catalogo pt-BR precisam existir.
    rm -rf /tmp/stage && DESTDIR=/tmp/stage cmake --install build
    test -x /tmp/stage/usr/bin/danos-settings
    test -f /tmp/stage/usr/share/applications/danos-settings.desktop
    test -f /tmp/stage/usr/share/locale/pt_BR/LC_MESSAGES/danos_settings.mo

    # O nome do app vem de um so lugar: trocar a constante muda janela, .desktop, cabecalho e
    # pacote (nome e resumo do .deb saem do mesmo CMakeLists.txt).
    cmake -S . -B build-nome -G Ninja -DDANOS_SETTINGS_BUILD_TESTS=OFF \
      -DDANOS_SETTINGS_APP_NAME="Nome de Teste XYZ" -DDANOS_SETTINGS_APP_ID=nome-de-teste
    grep -q "^Name=Nome de Teste XYZ$" build-nome/nome-de-teste.desktop
    grep -q "^Exec=nome-de-teste$" build-nome/nome-de-teste.desktop
    grep -q "DANOS_SETTINGS_APP_NAME \"Nome de Teste XYZ\"" build-nome/appinfo.h
    grep -q "CPACK_PACKAGE_NAME \"nome-de-teste\"" build-nome/CPackConfig.cmake
    grep -q "CPACK_PACKAGE_DESCRIPTION_SUMMARY \"Nome de Teste XYZ\"" build-nome/CPackConfig.cmake

    # Pacote .deb: sem os testes nem o KCM de teste.
    cmake -S . -B build-pkg -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON -DDANOS_SETTINGS_BUILD_TESTS=OFF
    cmake --build build-pkg
    (cd build-pkg && cpack -G DEB)
    deb=$(ls build-pkg/*.deb)
    dpkg-deb --info "$deb"
    listing=$(dpkg-deb --contents "$deb")
    echo "$listing"
    grep -q "usr/bin/danos-settings$" <<<"$listing"
    grep -q "usr/share/applications/danos-settings.desktop$" <<<"$listing"
    grep -q "pt_BR/LC_MESSAGES/danos_settings.mo$" <<<"$listing"
    if grep -q "spike_probe" <<<"$listing"; then
      echo "o KCM de teste entrou no pacote" >&2
      exit 1
    fi
    test "$(dpkg-deb -f "$deb" Package)" = danos-settings
    depends=$(dpkg-deb -f "$deb" Depends)
    echo "Depends: $depends"
    grep -q "libkf6kcmutilsquick6 (>= 6.0)" <<<"$depends"
    grep -q "qml6-module-org-kde-kirigami" <<<"$depends"
    # RNF02: nenhum pacote -dev entre as dependencias.
    if grep -Eq "(^|, )[^,]*-dev( |,|$)" <<<"$depends"; then
      echo "Depends com pacote -dev: $depends" >&2
      exit 1
    fi
    cp "$deb" /out/

    # Instala o .deb de verdade (as dependencias precisam existir) e confere o app instalado:
    # --version, --help e --page em pt-BR, instancia unica e fechamento sem processo residente.
    # A imagem do Ubuntu pode excluir arquivos de traducao (.mo) na instalacao: sem isso o .deb
    # chegaria sem o catalogo pt-BR e o --help sairia em ingles.
    grep -rh "path-" /etc/dpkg/dpkg.cfg.d/ || true
    sed -i "/path-exclude=.*locale/d" /etc/dpkg/dpkg.cfg.d/* 2>/dev/null || true
    apt-get install -y --no-install-recommends "/work/$deb"
    dpkg -s danos-settings | grep -q "^Status: install ok installed"
    test -f /usr/share/locale/pt_BR/LC_MESSAGES/danos_settings.mo
    locale-gen pt_BR.UTF-8
    dbus-run-session -- bash /check-installed.sh /usr/bin/danos-settings

    {
      echo "### Configuracoes do DanOS (CF22): medicoes do CI"
      echo
      echo "Metas provisorias: primeiro quadro em ate 1000 ms e RSS de ate 153600 KiB."
      echo
      echo "\`\`\`"
      cat /out/metricas.txt
      echo "\`\`\`"
    } > /out/resultados.md
  '
