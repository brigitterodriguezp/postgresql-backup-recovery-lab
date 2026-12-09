#!/usr/bin/env bash
# respaldo.sh — Fase 4: respaldo lógico con pg_dump -Fc, medición, sha256 y pg_restore --list
set -uo pipefail
cd "${LAB_DIR:-$HOME/lab22}" || exit 1
source ./lib.sh

[ -e lab_respaldo.dump ] && { echo "ERROR: lab_respaldo.dump ya existe; no se sobrescribe."; exit 2; }

I0=$(date '+%Y-%m-%d %H:%M:%S %Z'); echo "Inicio del respaldo: $I0"; T0=$(date +%s.%N)
pg_dump -h "$PGHOST" -U "$PGUSER" -d lab_respaldo \
        -Fc -v -f lab_respaldo.dump 2> pg_dump.log
RC=$?
echo "Código de salida de pg_dump: $RC"
T1=$(date +%s.%N); F0=$(date '+%Y-%m-%d %H:%M:%S %Z'); echo "Fin del respaldo: $F0"
D=$(awk "BEGIN {printf \"%.3f\", $T1 - $T0}"); echo "Duración del respaldo (s): $D"
if [ "$RC" -ne 0 ]; then
  bitacora "F4 | pg_dump -Fc lab_respaldo | FALLO código $RC | pg_dump.log"; exit "$RC"
fi
registrar_tiempo "respaldo" "$I0" "$F0" "$D" "$T0" "$T1"
ls -lh lab_respaldo.dump
TAM=$(stat -c %s lab_respaldo.dump)
sha256sum lab_respaldo.dump | tee lab_respaldo.dump.sha256
SHA=$(cut -d' ' -f1 lab_respaldo.dump.sha256)
ADV=$(grep -ciE 'warning|advertencia|error' pg_dump.log || true)
bitacora "F4 | pg_dump -Fc -v lab_respaldo -> lab_respaldo.dump | código $RC, $TAM bytes, ${D} s, advertencias/errores en log: $ADV | pg_dump.log"
bitacora "F4 | sha256sum lab_respaldo.dump | ${SHA:0:12}… | lab_respaldo.dump.sha256"

# Verificación del catálogo del archivo
I1=$(date '+%Y-%m-%d %H:%M:%S %Z'); T0=$(date +%s.%N)
pg_restore --list lab_respaldo.dump > catalogo.txt
RC2=$?
T1=$(date +%s.%N); F1=$(date '+%Y-%m-%d %H:%M:%S %Z')
D2=$(awk "BEGIN {printf \"%.3f\", $T1 - $T0}")
echo "Código de salida de pg_restore --list: $RC2"
echo "Duración de pg_restore --list (s): $D2"
[ "$RC2" -eq 0 ] || { bitacora "F4 | pg_restore --list | FALLO código $RC2 | catalogo.txt"; exit "$RC2"; }
registrar_tiempo "catalogo" "$I1" "$F1" "$D2" "$T0" "$T1"
grep -E 'TABLE DATA|CONSTRAINT|SEQUENCE' catalogo.txt
NTD=$(grep -c 'TABLE DATA' catalogo.txt); NCO=$(grep -c 'CONSTRAINT' catalogo.txt)
bitacora "F4 | pg_restore --list lab_respaldo.dump | código 0, ${D2} s, $NTD TABLE DATA, $NCO CONSTRAINT/FK | catalogo.txt, Captura 2"

cat > respaldo.meta <<EOF
inicio=$I0
fin=$F0
duracion=$D
codigo=$RC
bytes=$TAM
tamano=$(ls -lh lab_respaldo.dump | awk '{print $5}')
sha256=$SHA
advertencias=$ADV
catalogo_inicio=$I1
catalogo_fin=$F1
catalogo_duracion=$D2
table_data=$NTD
constraints=$NCO
EOF
