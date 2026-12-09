# Bitácora de operaciones – Laboratorio 2.2
Responsable: Rodríguez Brigitte | Entorno: lab22-pg (Docker) localhost:5432 | PostgreSQL 18.7 (Debian 18.7-1.pgdg13+5)

2026-12-08 23:10:13 -05 | F1 | Inicio de la práctica, carpeta de trabajo ~/lab22 (/lab22 en el contenedor) | zona horaria America/Guayaquil | Tabla 1
2026-12-08 23:10:13 -05 | F1 | Verificación de versiones (psql, pg_dump, pg_restore) | misma versión mayor 18 en los tres y en el servidor | Tabla 1
2026-12-08 23:10:13 -05 | F1 | RTO y RPO del plan anotados | RTO = 120 min, RPO = 5 min (Task_2_2 Recovery Plan) | Tabla 1
2026-12-08 23:10:15 -05 | F2 | psql -f 00_preparacion.sql (setseed 0.22) | 3 sucursales, 50 productos, 150 inventario, 3000 ventas | conteo final
2026-12-08 23:10:16 -05 | F3 | psql -f 02_linea_base.sql | 404 filas seleccionadas (ids 1873-3000, total 65310.73) | linea_base.txt, ids_afectados.csv, Captura 1
2026-12-08 23:10:17 -05 | F4 | pg_dump -Fc -v lab_respaldo -> lab_respaldo.dump | código 0, 52087 bytes, 0.576 s, advertencias/errores en log: 0 | pg_dump.log
2026-12-08 23:10:17 -05 | F4 | sha256sum lab_respaldo.dump | ac30f54d458a… | lab_respaldo.dump.sha256
2026-12-08 23:10:17 -05 | F4 | pg_restore --list lab_respaldo.dump | código 0, 0.091 s, 4 TABLE DATA, 10 CONSTRAINT/FK | catalogo.txt, Captura 2
2026-12-08 23:10:19 -05 | F5 | \conninfo = lab_respaldo; DELETE ventas sucursal 2 desde 2026-11-20 + COMMIT (hora 2026-12-08 23:10:18.60286-05) | 404 filas eliminadas | despues_incidente.txt, Captura 3
2026-12-08 23:10:19 -05 | F5 | Operación continúa: INSERT venta Sucursal Norte | venta_id = 3001 | despues_incidente.txt
2026-12-08 23:10:19 -05 | F5 | Detección: consulta crítica muestra S2 con 618 ventas (línea base 1022) y huella distinta | despues_incidente.txt, B2
2026-12-08 23:10:20 -05 | F5 | Decisión: restaurar en base aislada lab_respaldo_restaurada y reincorporar solo las filas borradas; NO restaurar sobre lab_respaldo | se perdería la venta posterior registrada tras el respaldo | B2
2026-12-08 23:10:20 -05 | F6 | sha256sum -c lab_respaldo.dump.sha256 | OK | Captura 4
2026-12-08 23:10:20 -05 | F6 | createdb -T template0 lab_respaldo_restaurada | código 0, 0.159 s | Tabla 3
2026-12-08 23:10:21 -05 | F6 | pg_restore --exit-on-error --no-owner -d lab_respaldo_restaurada | código 0, 0.351 s, advertencias/errores en log: 0 | pg_restore.log
2026-12-08 23:10:21 -05 | F6 | psql -f 04_validacion.sql en lab_respaldo_restaurada | código 0, 0.147 s | validacion.txt, Captura 4
2026-12-08 23:10:24 -05 | F6 | Comparación con línea base y restricciones de lab_respaldo | huellas idénticas, restricciones iguales, 0 huérfanas, venta posterior en copia = 0 | validacion.txt, B3
2026-12-08 23:10:24 -05 | F6 | Veredicto: la copia es utilizable para la recuperación selectiva | evidencia medible en validacion.txt | B3
2026-12-08 23:10:25 -05 | F7 | Exportación desde lab_respaldo_restaurada a ventas_restauradas.csv | 404 filas (= ids_afectados.csv) | ventas_restauradas.csv
2026-12-08 23:10:26 -05 | F7 | 05_recuperacion.sql: faltantes=404, diferencias=0, duplicados=0, INSERT 0 404, venta posterior presente=1 | COMMIT | recuperacion.txt, B4, Captura 5
2026-12-08 23:10:29 -05 | F8 | Verificación final | huellas S2 y S3 = línea base, S1 +1 venta, venta posterior presente, 0 huérfanas | despues_recuperacion.txt, Captura 6
2026-12-08 23:10:29 -05 | F9 | Evaluación | tiempo total = 0,14 min frente a un RTO de 120 min; punto de recuperación = inicio pg_dump 2026-12-08 23:10:17 -05 (1,6 s antes del incidente) frente a RPO 5 min | Tabla 5
2026-12-08 23:10:29 -05 | F10 | Respuestas de análisis (7 preguntas) redactadas con la evidencia | docs/informe.md
2026-12-08 23:10:29 -05 | F11 | Cierre del incidente | tiempo total = 0,14 min frente a un RTO de 120 min | Tabla 5
2026-12-08 23:10:31 -05 | F12 | DROP DATABASE lab_respaldo_restaurada desde postgres (0 conexiones abiertas); sin credenciales en la carpeta de trabajo | evidencia entregada
2026-12-08 23:10:33 -05 | Prueba adicional | reejecución de 05_recuperacion.sql sobre la base ya recuperada | faltantes=0 ≠ 404 esperadas -> ROLLBACK, ventas sin cambios (3001) | evidence/prueba_rollback.txt
