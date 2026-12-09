#!/usr/bin/env bash
# restauracion.sh — Fase 6: restauración aislada y validación de la copia
# Uso: bash restauracion.sh <venta_id de la venta posterior>
set -uo pipefail
cd "${LAB_DIR:-$HOME/lab22}" || exit 1
source ./lib.sh
ID="${1:?Indique el venta_id de la venta posterior}"
DB=lab_respaldo_restaurada

sha256sum -c lab_respaldo.dump.sha256 || { bitacora "F6 | sha256sum -c | FALLA: el archivo cambió | lab_respaldo.dump.sha256"; exit 3; }
bitacora "F6 | sha256sum -c lab_respaldo.dump.sha256 | OK | Captura 4"

if psql -XAt -d postgres -c "SELECT 1 FROM pg_database WHERE datname = '$DB'" | grep -q 1; then
  echo "ERROR: $DB ya existe; no se restaura encima."; exit 4
fi

I0=$(date '+%Y-%m-%d %H:%M:%S %Z'); echo "Inicio de la restauración: $I0"; T0=$(date +%s.%N)
createdb -h "$PGHOST" -U "$PGUSER" -T template0 "$DB" || exit 5
TC=$(date +%s.%N); FC=$(date '+%Y-%m-%d %H:%M:%S %Z')
DC=$(awk "BEGIN {printf \"%.3f\", $TC - $T0}")
registrar_tiempo "createdb" "$I0" "$FC" "$DC" "$T0" "$TC"
echo "Duración de createdb (s): $DC"
bitacora "F6 | createdb -T template0 $DB | código 0, ${DC} s | Tabla 3"

pg_restore -h "$PGHOST" -U "$PGUSER" -d "$DB" \
           --exit-on-error --no-owner -v lab_respaldo.dump 2> pg_restore.log
RC=$?
echo "Código de salida de pg_restore: $RC"
T1=$(date +%s.%N); F0=$(date '+%Y-%m-%d %H:%M:%S %Z'); echo "Fin de la restauración: $F0"
D=$(awk "BEGIN {printf \"%.3f\", $T1 - $TC}"); DT=$(awk "BEGIN {printf \"%.3f\", $T1 - $T0}")
echo "Duración de la restauración (s): $D (incluyendo createdb: $DT)"
if [ "$RC" -ne 0 ]; then
  bitacora "F6 | pg_restore --exit-on-error --no-owner | FALLO código $RC | pg_restore.log"; exit "$RC"
fi
registrar_tiempo "restauracion" "$FC" "$F0" "$D" "$TC" "$T1"
ADV=$(grep -ciE 'warning|advertencia|error' pg_restore.log || true)
bitacora "F6 | pg_restore --exit-on-error --no-owner -d $DB | código $RC, ${D} s, advertencias/errores en log: $ADV | pg_restore.log"

# Validación de la copia restaurada
I2=$(date '+%Y-%m-%d %H:%M:%S %Z'); T2=$(date +%s.%N)
psql -X -h "$PGHOST" -U "$PGUSER" -d "$DB" -v ON_ERROR_STOP=1 \
     -v venta_posterior="$ID" -f 04_validacion.sql > validacion.txt
RV=$?
T3=$(date +%s.%N); F2=$(date '+%Y-%m-%d %H:%M:%S %Z')
DV=$(awk "BEGIN {printf \"%.3f\", $T3 - $T2}")
echo "Duración de la validación (s): $DV"
cat validacion.txt
[ "$RV" -eq 0 ] || { bitacora "F6 | 04_validacion.sql | FALLO código $RV | validacion.txt"; exit "$RV"; }
registrar_tiempo "validacion" "$I2" "$F2" "$DV" "$T2" "$T3"
bitacora "F6 | psql -f 04_validacion.sql en $DB | código 0, ${DV} s | validacion.txt, Captura 4"

cat > restauracion.meta <<EOF
codigo=$RC
advertencias=$ADV
duracion_total=$DT
EOF
