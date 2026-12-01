#!/usr/bin/env bash
# Corre TODAS las pruebas automáticas de la app, sin abrir ninguna ventana.
#
#   ./correr_pruebas.sh            → todo (unitarias + widgets + E2E + arquitectura)
#   ./correr_pruebas.sh unitarias  → solo test/unitarias
#   ./correr_pruebas.sh e2e        → solo test/e2e (login + crear pedido)
#
# Deja el detalle en build/reporte_pruebas.txt (para adjuntar al informe).
set -uo pipefail
cd "$(dirname "$0")"

objetivo="test"
[ $# -gt 0 ] && objetivo="test/$1"
[ -e "$objetivo" ] || { echo "No existe $objetivo"; exit 1; }

mkdir -p build
reporte=build/reporte_pruebas.txt

echo "== Análisis estático (flutter analyze) =="
flutter analyze --no-fatal-infos --no-fatal-warnings lib test || exit 1

echo "== Pruebas: $objetivo =="
# Las líneas "ClientException ... tile.openstreetmap.org" son el mapa intentando
# bajar imágenes sin internet dentro de la prueba: no son fallas.
flutter test "$objetivo" --reporter expanded 2>&1 \
  | grep -v '^ClientException: Request to https://tile.openstreetmap.org' \
  | tee "$reporte"
estado=${PIPESTATUS[0]}

echo
echo "Reporte guardado en $reporte"
grep -E 'Skip: BUG' "$reporte" | sed 's/^ */Pendiente → /' || true
exit "$estado"
