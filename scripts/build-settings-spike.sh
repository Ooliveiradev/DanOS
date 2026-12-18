#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Spike CF21 (#148): compila o prototipo das Configuracoes e mede a hospedagem de KCMs em um
# conteiner Ubuntu 26.04 (QT_QPA_PLATFORM=offscreen, sem Plasma). Requer Docker ou Podman.
# Os resultados saem em .build/settings-spike/. Pensado para o CI; evite rodar na maquina
# de desenvolvimento (instala dezenas de pacotes do KDE no conteiner).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman)"
# Mesma imagem do scripts/build-kcm.sh, fixada por digest (RNF05, docs/seguranca-ci.md).
BASE_IMAGE="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"

mkdir -p "$ROOT/.build/settings-spike"

"$ENGINE" run --rm \
  -v "$ROOT:/src:ro" -v "$ROOT/.build/settings-spike:/out" \
  "$BASE_IMAGE" bash /src/settings/spike/run-spike.sh