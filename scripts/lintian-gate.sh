#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Roda o lintian em um .deb, guarda o relatorio e reprova o job se aparecer um dos tres avisos
# de documentacao: no-copyright-file, no-changelog e no-manual-page (R13-2). Os outros avisos
# continuam informativos: so aparecem no relatorio. Roda no conteiner do CI, onde o lintian
# ja esta instalado.
# Uso: scripts/lintian-gate.sh <pacote.deb> <relatorio.txt>
set -euo pipefail

DEB="${1:?uso: lintian-gate.sh <pacote.deb> <relatorio.txt>}"
REPORT="${2:?uso: lintian-gate.sh <pacote.deb> <relatorio.txt>}"
GATED='no-copyright-file|no-changelog|no-manual-page'

# O lintian sai com codigo diferente de 0 quando acha erros (E:), que aqui sao informativos.
# Se sair com erro sem imprimir nenhuma etiqueta, foi falha dele (pacote ilegivel, por exemplo).
status=0
lintian --tag-display-limit 0 "$DEB" >"$REPORT" 2>&1 || status=$?
cat "$REPORT"
if [ "$status" -ne 0 ] && ! grep -Eq "^[EWIPXOC]: " "$REPORT"; then
  echo "lintian-gate: o lintian falhou (codigo ${status}) sem relatorio de etiquetas" >&2
  exit 1
fi
# Formato das linhas do relatorio: "W: pacote: etiqueta [detalhe]".
if grep -Eq "^[EWIPXC]: [^ ]+: (${GATED})( |$)" "$REPORT"; then
  echo "lintian-gate: aviso de documentacao que reprova o job:" >&2
  grep -E "^[EWIPXC]: [^ ]+: (${GATED})( |$)" "$REPORT" >&2
  exit 1
fi
echo "lintian-gate: sem ${GATED//|/, } em ${DEB}"
