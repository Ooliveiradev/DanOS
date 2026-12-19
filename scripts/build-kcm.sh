#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Compila, testa e empacota o modulo de Aparencia (KCM, #37) dentro de um conteiner
# Ubuntu 26.04, a base do DanOS (ADR 0003). Requer Docker ou Podman. O .deb sai em
# .build/kcm/. Pensado para o CI; evite rodar na maquina de desenvolvimento.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman)"
# Fixada por digest (RNF05, docs/seguranca-ci.md).
BASE_IMAGE="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"

mkdir -p "$ROOT/.build/kcm"

# As variaveis abaixo expandem dentro do conteiner, de proposito.
# shellcheck disable=SC2016
"$ENGINE" run --rm \
  -v "$ROOT/kcm:/repo/kcm:ro" -v "$ROOT/design:/repo/design:ro" -v "$ROOT/.build/kcm:/out" \
  "$BASE_IMAGE" bash -euxc '
    export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
    apt-get update
    apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build extra-cmake-modules gettext dpkg-dev file \
      qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools \
      libkf6coreaddons-dev libkf6i18n-dev libkf6kcmutils-dev libkirigami-dev \
      qml6-module-org-kde-kirigami qml6-module-org-kde-kcmutils \
      qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
      qml6-module-qttest qml6-module-qtquick-window qml6-module-qtquick-templates
    rm -rf /work && mkdir /work && cp -a /repo/. /work/ && cd /work/kcm/appearance

    cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
    cmake --build build
    QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
    /usr/lib/qt6/bin/qmllint ui/*.qml

    (cd build && cpack -G DEB)
    deb=$(ls build/*.deb)
    dpkg-deb --info "$deb"
    listing=$(dpkg-deb --contents "$deb")
    echo "$listing"
    # O pacote precisa ter o plugin, o metadado de busca e o catalogo pt-BR.
    grep -q "plasma/kcms/systemsettings/kcm_danos_appearance.so" <<<"$listing"
    grep -q "kcm_danos_appearance.desktop" <<<"$listing"
    grep -q "pt_BR/LC_MESSAGES/kcm_danos_appearance.mo" <<<"$listing"
    cp "$deb" /out/
  '
