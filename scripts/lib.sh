#!/usr/bin/env bash
# lib.sh — funciones comunes (source ./lib.sh). Sin credenciales: se usa ~/.pgpass.
LAB_DIR="${LAB_DIR:-$HOME/lab22}"
export PGHOST="${PGHOST:-localhost}" PGUSER="${PGUSER:-curso_admin}"

# Bitácora: una línea por acción, con fecha, hora y zona horaria (formato de la guía)
bitacora() { printf '%s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')" "$*" >> "$LAB_DIR/bitacora.md"; }

# Registro de tiempos para la Tabla 3: actividad;inicio;fin;duración_s;epoch_inicio;epoch_fin
registrar_tiempo() { printf '%s;%s;%s;%s;%s;%s\n' "$@" >> "$LAB_DIR/tiempos.csv"; }

# medir <actividad> <comando...> — mide un comando y lo registra si termina con código 0
medir() {
  local act="$1"; shift
  local i0 f0 t0 t1 d rc
  i0=$(date '+%Y-%m-%d %H:%M:%S %Z'); t0=$(date +%s.%N)
  echo "Inicio ($act): $i0"
  "$@"; rc=$?
  t1=$(date +%s.%N); f0=$(date '+%Y-%m-%d %H:%M:%S %Z')
  d=$(awk "BEGIN {printf \"%.3f\", $t1 - $t0}")
  echo "Fin ($act): $f0 | Duración (s): $d | Código de salida: $rc"
  [ "$rc" -eq 0 ] && registrar_tiempo "$act" "$i0" "$f0" "$d" "$t0" "$t1"
  return "$rc"
}
