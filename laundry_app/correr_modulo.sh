#!/usr/bin/env bash
# Corre UN módulo de la app en Chrome. Uso: ./correr_modulo.sh finanzas
# Sin nombre: la app completa.
cd "$(dirname "$0")"
if [ -z "$1" ]; then exec flutter run -d chrome -t lib/main.dart; fi
[ -f "lib/main_$1.dart" ] || { echo "No existe lib/main_$1.dart"; ls lib/main_*.dart; exit 1; }
exec flutter run -d chrome -t "lib/main_$1.dart"
