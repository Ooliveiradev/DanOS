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
  -v "$ROOT/kcm:/repo/kcm:ro" -v "$ROOT/design:/repo/design:ro" -v "$ROOT/cmake:/repo/cmake:ro" -v "$ROOT/.build/kcm:/out" \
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
    grep -q "usr/share/doc/danos-appearance-kcm/copyright$" <<<"$listing"
    grep -q "usr/share/doc/danos-appearance-kcm/changelog.Debian.gz$" <<<"$listing"
    cp "$deb" /out/
  '

# Conteiner novo, so com o lintian: confere a documentacao do pacote extraido (instalar o .deb
# puxaria o systemsettings inteiro) e reprova o job por no-copyright-file, no-changelog e
# no-manual-page (os outros avisos do lintian ficam em lintian.txt, informativos). O modulo nao
# tem executavel, entao nao leva pagina de manual.
DEB_FILE="$(find "$ROOT/.build/kcm" -maxdepth 1 -name "*.deb" -printf "%f\n" | head -n 1)"
test -n "$DEB_FILE"
# shellcheck disable=SC2016
"$ENGINE" run --rm -e "DEB_FILE=$DEB_FILE" -v "$ROOT/.build/kcm:/out" \
  -v "$ROOT/scripts/check-package-docs.sh:/check-package-docs.sh:ro" \
  -v "$ROOT/scripts/lintian-gate.sh:/lintian-gate.sh:ro" \
  "$BASE_IMAGE" bash -euxc '
    export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
    trap "chmod -R a+rX /out" EXIT
    apt-get update
    apt-get install -y --no-install-recommends dpkg lintian
    rm -rf /tmp/pkg && mkdir /tmp/pkg
    dpkg-deb -x "/out/${DEB_FILE}" /tmp/pkg
    bash /check-package-docs.sh /tmp/pkg danos-appearance-kcm
    bash /lintian-gate.sh "/out/${DEB_FILE}" /out/lintian.txt
  '
