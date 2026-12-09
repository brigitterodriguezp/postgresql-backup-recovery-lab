# Informe – Laboratorio 2.2: Respaldo, restauración y verificación en PostgreSQL

> Generado automáticamente por `bootstrap.ps1` a partir de las evidencias de la ejecución (carpeta `evidence/`).
> Todos los valores son resultados reales de consultas ejecutadas; ninguno es copiado de la guía.

## Tabla 1. Datos del estudiante y del entorno

| Campo | Registro del estudiante |
|---|---|
| Estudiante (apellidos y nombres) | Rodríguez Brigitte |
| Fecha y hora de inicio (con zona horaria) | 2026-12-08 23:10:12 -05 (America/Guayaquil) |
| Servidor, host y puerto | Contenedor Docker `lab22-pg` (postgres:18), localhost:5432 dentro del contenedor; Windows 11 + Docker Desktop |
| Versión de PostgreSQL (SELECT version()) | PostgreSQL 18.7 (Debian 18.7-1.pgdg13+5) on x86_64-pc-linux-gnu, compiled by gcc (Debian 14.2.0-19) 14.2.0, 64-bit |
| Versión de pg_dump / pg_restore | psql (PostgreSQL) 18.7 (Debian 18.7-1.pgdg13+5) / pg_dump (PostgreSQL) 18.7 (Debian 18.7-1.pgdg13+5) / pg_restore (PostgreSQL) 18.7 (Debian 18.7-1.pgdg13+5) |
| RTO definido en el plan (Tarea 2.2) | 120 min (2 h) – Task_2_2_Rodriguez_Recovery_Plan |
| RPO definido en el plan (Tarea 2.2) | 5 min – Task_2_2_Rodriguez_Recovery_Plan |
| Carpeta de trabajo | `~/lab22` = `/lab22` en el contenedor (montada desde `work/`) |

## Fase 2. Carga de datos

Conteo final observado: 3 sucursales, 50 productos, 150 filas de inventario y 3000 ventas (`setseed(0.22)`).

## Tabla 2. Línea base antes del incidente

| Sucursal | Ventas (conteo) | Total vendido | Huella md5 (8 caracteres) |
|---|---|---|---|
| 1 – Sucursal Norte | 980 | 154541.38000000000465661287308 | `ca7cfc94` |
| 2 – Sucursal Centro | 1022 | 167151.70999999999185092747211 | `40d43cf7` |
| 3 – Sucursal Sur | 998 | 154697.08999999999650754034519 | `a51e2693` |
| **Total general** | **3000** | **476390.18** | No aplica |

**Datos de las filas seleccionadas:** filas seleccionadas para el incidente: **404** · primer venta_id: **1873** · último venta_id: **3000** · total de las ventas que se borrarán: **65310.73** · momento de la línea base: **2026-12-08 23:10:15.683736-05**.

Evidencia: `linea_base.txt`, `ids_afectados.csv` – Captura 1.

## Tabla 3. Registro de tiempos de respaldo y recuperación

| Actividad | Hora de inicio | Hora de fin | Duración (s) |
|---|---|---|---|
| Respaldo (pg_dump -Fc) | 2026-12-08 23:10:17 -05 | 2026-12-08 23:10:17 -05 | 0.576 |
| Verificación del catálogo (pg_restore --list) | 2026-12-08 23:10:17 -05 | 2026-12-08 23:10:17 -05 | 0.091 |
| Incidente: COMMIT del DELETE (hora de detección) | 2026-12-08 23:10:18.60286-05 | | No aplica |
| Creación de la base vacía (createdb) | 2026-12-08 23:10:20 -05 | 2026-12-08 23:10:20 -05 | 0.159 |
| Restauración (pg_restore --exit-on-error) | 2026-12-08 23:10:20 -05 | 2026-12-08 23:10:21 -05 | 0.351 |
| Validación de la copia (04_validacion.sql) | 2026-12-08 23:10:21 -05 | 2026-12-08 23:10:21 -05 | 0.147 |
| Exportación desde la copia (ventas_restauradas.csv) | 2026-12-08 23:10:25 -05 | 2026-12-08 23:10:25 -05 | 0.157 |
| Recuperación selectiva (05_recuperacion.sql) | 2026-12-08 23:10:25 -05 | 2026-12-08 23:10:26 -05 | 0.206 |
| Verificación final (06_verificacion_final.sql) | 2026-12-08 23:10:26 -05 | 2026-12-08 23:10:26 -05 | 0.161 |
| **Tiempo total de recuperación (detección → verificación final)** | 2026-12-08 23:10:18.60286-05 | 2026-12-08 23:10:26 -05 | **8,295** |

Del tiempo total, 1,181 s corresponden a la ejecución de comandos; el resto es el tiempo de diagnóstico, registro en bitácora, validaciones automáticas y, si las hubo, pausas en los puntos de control de captura.

## Bitácora B1 – Registro del respaldo

| Campo | Registro |
|---|---|
| Responsable y fecha | Rodríguez Brigitte – 2026-12-08 |
| Hora de inicio / fin del respaldo | 2026-12-08 23:10:17 -05 / 2026-12-08 23:10:17 -05 (0.576 s) |
| Comando ejecutado | `pg_dump -h localhost -U curso_admin -d lab_respaldo -Fc -v -f lab_respaldo.dump 2> pg_dump.log` |
| Archivo generado y tamaño | `lab_respaldo.dump` – 52087 bytes (51K) |
| sha256 (primeros 12 caracteres) | `ac30f54d458a` |
| Código de salida de pg_dump / advertencias en pg_dump.log | 0 / 0 advertencias o errores |
| Catálogo verificado con pg_restore --list | Sí: 4 entradas TABLE DATA (4 tablas), 10 entradas CONSTRAINT/FK CONSTRAINT, secuencia `ventas_venta_id_seq` (0.091 s) |
| Ubicación del respaldo (en producción: copia fuera del servidor) | `/lab22/lab_respaldo.dump` (`work/`, excluido del repositorio). En producción se copiaría a almacenamiento externo/otro sitio. |
| Observaciones | `pg_restore --list` demuestra que el archivo es legible; la restaurabilidad se demostró en la Fase 6. |

Evidencia: `pg_dump.log`, `catalogo.txt`, `lab_respaldo.dump.sha256` – Captura 2.

## Bitácora B2 – Reporte del incidente

| Campo | Registro |
|---|---|
| Fecha y hora de detección (COMMIT del DELETE) | 2026-12-08 23:10:18.60286-05 |
| Detectado por / reportado a | Rodríguez Brigitte (DBA de guardia), mediante la consulta crítica / reportado al docente (jefe de área) |
| Descripción breve | Se borraron por error, y se confirmaron, las ventas de la Sucursal Centro desde el 20 de noviembre de 2026; las otras sucursales siguieron vendiendo. |
| Sentencia ejecutada | `DELETE FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20'; COMMIT;` |
| Alcance: sucursal, período y filas eliminadas | Sucursal 2 – Centro, 2026-11-20 a 2026-11-30, **404 filas** (ids 1873–3000), total 65310.73 |
| Impacto en el negocio | Ventas de la Sucursal Centro: 1022 → 618; total vendido 167151.70999999999185092747211 → 101840.97999999999592546373606. Reportes de ventas e inventario de la sucursal incorrectos. |
| Operaciones que continuaron | Venta válida en Sucursal Norte, **venta_id = 3001** (posterior al respaldo) |
| Decisión de recuperación y motivo | Restaurar el respaldo en la base aislada `lab_respaldo_restaurada` y reincorporar solo las filas borradas: restaurar sobre `lab_respaldo` eliminaría la venta 3001 y cualquier operación posterior al respaldo. |
| Riesgos de la decisión | Duplicados o diferencias si se reinsertan filas sin cotejar (mitigado con anti-join, cotejo con `ids_afectados.csv` y transacción con ROLLBACK); mayor tiempo que una restauración completa. |

Evidencia: `despues_incidente.txt` – Captura 3.

## Bitácora B3 – Registro de la restauración y validación

| Campo | Registro |
|---|---|
| Verificación sha256 del archivo | OK (`sha256sum -c lab_respaldo.dump.sha256`) |
| Base destino y forma de creación | `lab_respaldo_restaurada`, vacía y separada, `createdb -T template0` |
| Comando de restauración | `pg_restore -h localhost -U curso_admin -d lab_respaldo_restaurada --exit-on-error --no-owner -v lab_respaldo.dump 2> pg_restore.log` |
| Hora de inicio / fin y duración | 2026-12-08 23:10:20 -05 / 2026-12-08 23:10:21 -05 – 0.351 s (con createdb: 0.510 s) |
| Código de salida de pg_restore | 0 |
| Errores o advertencias en pg_restore.log | 0 |
| Huellas de la consulta crítica frente a la línea base | Idénticas en las 3 sucursales (`ca7cfc94`, `40d43cf7`, `a51e2693`) |
| Restricciones en lab_respaldo / en la copia (PK/FK/UNIQUE/CHECK) | PK 4, FK 4, UNIQUE 2, CHECK 4 / PK 4, FK 4, UNIQUE 2, CHECK 4 – todas validadas |
| Ventas huérfanas | 0 |
| Venta posterior en la copia (se espera 0) | 0 |
| Veredicto | **Sí, la copia es utilizable**: conteos 3/50/150/3000, huellas idénticas, restricciones iguales, 404 filas recuperables. |

Evidencia: `pg_restore.log`, `validacion.txt` – Captura 4.

## Bitácora B4 – Registro de la recuperación

| Campo | Registro |
|---|---|
| Ventas faltantes identificadas | 404 |
| Diferencias con la línea base | 0 |
| Duplicados encontrados y tratamiento | 0 – no hubo que excluir filas (el INSERT filtra con NOT EXISTS) |
| Filas insertadas (INSERT 0 n) | INSERT 0 404 |
| Decisión final: COMMIT o ROLLBACK y motivo | **COMMIT**: faltantes = ids de la línea base = filas insertadas = ventas S2 recuperadas, 0 diferencias, 0 duplicados, venta posterior presente y huella S2 = línea base (validado por el script antes de confirmar; si algo no coincide ejecuta ROLLBACK) |
| Venta posterior presente después de la recuperación | Sí (1) |
| Hora de cierre de la recuperación | 2026-12-08 23:10:26 -05 |
| Revisado por | Autorrevisión (Rodríguez Brigitte) + validaciones automáticas PASS de `bootstrap.ps1` |

Evidencia: `recuperacion.txt` – Captura 5.

## Tabla 4. Comparación antes/después

| Métrica | Línea base | Tras el incidente | Copia restaurada | Tras la recuperación |
|---|---|---|---|---|
| Ventas sucursal 1 – Norte | 980 | 981 | 980 | 981 |
| Ventas sucursal 2 – Centro | 1022 | 618 | 1022 | 1022 |
| Ventas sucursal 3 – Sur | 998 | 998 | 998 | 998 |
| Total vendido sucursal 2 | 167151.70999999999185092747211 | 101840.97999999999592546373606 | 167151.70999999999185092747211 | 167151.70999999999185092747211 |
| Huella md5 sucursal 1 (8 caracteres) | `ca7cfc94` | `887aecfc` | `ca7cfc94` | `887aecfc` |
| Huella md5 sucursal 2 (8 caracteres) | `40d43cf7` | `b81f1db9` | `40d43cf7` | `40d43cf7` |
| Venta posterior presente (sí / no) | No aplica (aún no existe) | Sí | No | Sí |
| Faltantes / duplicados | 0 / 0 | 404 / 0 | 0 / 0 | 0 / 0 |
| Restricciones (PK / FK / UNIQUE / CHECK) | PK 4, FK 4, UNIQUE 2, CHECK 4 | PK 4, FK 4, UNIQUE 2, CHECK 4 | PK 4, FK 4, UNIQUE 2, CHECK 4 | PK 4, FK 4, UNIQUE 2, CHECK 4 |
| Ventas huérfanas | 0 | 0 | 0 | 0 |

En `diff linea_base.txt despues_recuperacion.txt` solo difieren el encabezado/hora y la fila de la sucursal 1 (venta posterior); las filas de las sucursales 2 y 3 no aparecen en el diff. Evidencia: `despues_recuperacion.txt` – Captura 6.

## Tabla 5. Evaluación del RTO y el RPO

| Indicador | Objetivo del plan (Tarea 2.2) | Valor medido en la prueba | ¿Cumple? / Observación |
|---|---|---|---|
| RTO: tiempo total de recuperación | 120 min | 8,295 s (0,14 min) | Sí. Ejecución automatizada; incluye validaciones y registro. |
| RPO: punto de recuperación del respaldo (inicio de pg_dump) | 5 min | 2026-12-08 23:10:17 -05; el incidente ocurrió 1,6 s después | Sí en esta prueba, pero solo porque el respaldo se tomó justo antes. Con un respaldo lógico diario el RPO real sería de hasta 24 h: **no cumple** el RPO de 5 min sin archivado de WAL/PITR (previsto en el plan). |
| Operaciones que se perderían si se perdiera la base completa | 0 operaciones más antiguas que el RPO | 1 venta (venta_id 3001) confirmada después del inicio de pg_dump | Se perdería; está fuera del respaldo. |
| Integridad de la copia (huellas, conteos y restricciones) | Copia idéntica a la línea base | 3/3 huellas iguales, conteos 3/50/150/3000, restricciones iguales, 0 huérfanas | Sí |
| Ventas recuperadas sin duplicados y venta posterior conservada | 404 filas, 0 duplicados | INSERT 0 404, 0 duplicados, venta 3001 presente | Sí |

**Conclusión RTO/RPO.** La recuperación selectiva completa tardó 0,14 min frente a un RTO de 120 min, por lo que el RTO se cumple con amplio margen. El respaldo recupera los datos hasta el instante en que pg_dump tomó su instantánea (2026-12-08 23:10:17 -05); la venta 3001, registrada después, no está en la copia y se conservó solo porque la base afectada seguía disponible y únicamente se reincorporaron las filas borradas. Límites de la prueba: el volumen es pequeño (3000 ventas, pg_dump en 0.576 s y pg_restore en 0.351 s) y la ejecución fue automatizada, así que los tiempos no representan una base de producción de varios gigabytes, donde pg_dump/pg_restore tardarían minutos u horas (proporcional al volumen, índices y E/S), y el diagnóstico humano ocuparía la mayor parte del tiempo. El RPO de 5 min del plan solo es alcanzable con archivado continuo de WAL (`archive_timeout` de 5 min) y PITR, no con respaldos lógicos periódicos.

## Fase 10. Análisis de la recuperación

1. **¿Por qué no se restauró el respaldo directamente sobre lab_respaldo?** Porque el respaldo solo contiene lo confirmado hasta el inicio de pg_dump (2026-12-08 23:10:17 -05). Restaurarlo encima habría devuelto las 404 ventas borradas, pero habría eliminado la venta 3001 de la Sucursal Norte y cualquier otra operación registrada después del respaldo (en esta prueba, 1 venta). Además, habría exigido detener la base afectada.
2. **¿Qué demuestra pg_restore --list y qué no?** Demuestra que el archivo es legible y que su catálogo contiene los objetos esperados (4 TABLE DATA, restricciones y la secuencia). No demuestra que los datos se puedan cargar sin errores, que las restricciones se validen ni que el contenido coincida con la línea base. Por eso se exige una restauración real en un entorno limpio (template0, base vacía) y su comparación con la línea base: solo así se prueba que el respaldo es **restaurable** y utilizable.
3. **Ventaja de --exit-on-error.** Detiene la restauración en el primer error y devuelve un código distinto de cero; sin él, pg_restore continúa y puede dejar una copia incompleta (por ejemplo, sin una tabla o sin una FK) que aparenta estar bien. Aquí el código fue 0, lo que confirma que no hubo ningún error.
4. **¿Por qué la huella de la sucursal 2 coincide y la de la 1 no?** La huella md5 se calcula sobre venta_id, total y fecha de todas las ventas de la sucursal. En la sucursal 2 se reincorporaron exactamente las mismas filas con su venta_id original, así que la huella volvió a `40d43cf7` (= línea base). La sucursal 1 tiene una venta más (la venta posterior 3001), por eso su huella cambió (`ca7cfc94` → `887aecfc`). No es un error: es la prueba de que la venta posterior se conservó.
5. **OVERRIDING SYSTEM VALUE y columna total.** venta_id es `GENERATED ALWAYS AS IDENTITY`: PostgreSQL rechaza valores explícitos salvo con OVERRIDING SYSTEM VALUE, que fue necesario para conservar el identificador original. total es una columna generada (STORED): no admite valores insertados y PostgreSQL la recalcula a partir de cantidad × precio_unitario. Con un venta_id nuevo, las filas no coincidirían con `ids_afectados.csv` ni con la línea base (la huella cambiaría), se romperían referencias externas (facturas, auditoría) y se perdería la idempotencia: una segunda ejecución insertaría duplicados lógicos imposibles de detectar por clave primaria.
6. **¿Se cumple el RTO?** Sí: 0,14 min frente a 120 min. La actividad técnica más larga fue la restauración (pg_restore) (0.351 s). Los comandos sumaron 1,181 s; el resto del tiempo medido corresponde a validaciones automáticas, registro en la bitácora y, si las hubo, pausas en los puntos de control. En un incidente real dominarían la detección, el diagnóstico y la decisión humana, y con una base de varios GB, pg_restore. Se reduce con un runbook automatizado y probado (como `bootstrap.ps1`), restauración paralela con `pg_restore -j`, restauración selectiva de la tabla afectada (`pg_restore -t ventas`) y pruebas de restauración periódicas.
7. **RPO de un respaldo lógico diario y mejora.** Un respaldo lógico diario ofrece un RPO de hasta 24 horas: todo lo confirmado después de la última instantánea de pg_dump se pierde si se pierde la base completa. Para alcanzar el RPO de 5 min del plan se debe complementar con un respaldo base físico (pg_basebackup) más archivado continuo de WAL (`archive_mode=on`, `archive_timeout=5min`) y recuperación a un punto en el tiempo (PITR) hasta justo antes del DELETE, con monitoreo del archivado (alerta a los 10 min) y, si se requiere, una réplica en espera.

## Fase 11. Bitácora e informe post-incidente

Bitácora completa: `evidence/bitacora.md`. Cronología del incidente (extracto de la bitácora):

- 2026-12-08 23:10:19 -05 | F5 | \conninfo = lab_respaldo; DELETE ventas sucursal 2 desde 2026-11-20 + COMMIT (hora 2026-12-08 23:10:18.60286-05) | 404 filas eliminadas | despues_incidente.txt, Captura 3
- 2026-12-08 23:10:19 -05 | F5 | Operación continúa: INSERT venta Sucursal Norte | venta_id = 3001 | despues_incidente.txt
- 2026-12-08 23:10:19 -05 | F5 | Detección: consulta crítica muestra S2 con 618 ventas (línea base 1022) y huella distinta | despues_incidente.txt, B2
- 2026-12-08 23:10:20 -05 | F5 | Decisión: restaurar en base aislada lab_respaldo_restaurada y reincorporar solo las filas borradas; NO restaurar sobre lab_respaldo | se perdería la venta posterior registrada tras el respaldo | B2
- 2026-12-08 23:10:20 -05 | F6 | sha256sum -c lab_respaldo.dump.sha256 | OK | Captura 4
- 2026-12-08 23:10:20 -05 | F6 | createdb -T template0 lab_respaldo_restaurada | código 0, 0.159 s | Tabla 3
- 2026-12-08 23:10:21 -05 | F6 | pg_restore --exit-on-error --no-owner -d lab_respaldo_restaurada | código 0, 0.351 s, advertencias/errores en log: 0 | pg_restore.log
- 2026-12-08 23:10:21 -05 | F6 | psql -f 04_validacion.sql en lab_respaldo_restaurada | código 0, 0.147 s | validacion.txt, Captura 4
- 2026-12-08 23:10:24 -05 | F6 | Comparación con línea base y restricciones de lab_respaldo | huellas idénticas, restricciones iguales, 0 huérfanas, venta posterior en copia = 0 | validacion.txt, B3
- 2026-12-08 23:10:24 -05 | F6 | Veredicto: la copia es utilizable para la recuperación selectiva | evidencia medible en validacion.txt | B3
- 2026-12-08 23:10:25 -05 | F7 | Exportación desde lab_respaldo_restaurada a ventas_restauradas.csv | 404 filas (= ids_afectados.csv) | ventas_restauradas.csv
- 2026-12-08 23:10:26 -05 | F7 | 05_recuperacion.sql: faltantes=404, diferencias=0, duplicados=0, INSERT 0 404, venta posterior presente=1 | COMMIT | recuperacion.txt, B4, Captura 5
- 2026-12-08 23:10:29 -05 | F8 | Verificación final | huellas S2 y S3 = línea base, S1 +1 venta, venta posterior presente, 0 huérfanas | despues_recuperacion.txt, Captura 6
- 2026-12-08 23:10:29 -05 | F9 | Evaluación | tiempo total = 0,14 min frente a un RTO de 120 min; punto de recuperación = inicio pg_dump 2026-12-08 23:10:17 -05 (1,6 s antes del incidente) frente a RPO 5 min | Tabla 5

### Informe post-incidente (sin culpables)

| Apartado | Contenido |
|---|---|
| Resumen ejecutivo | El 2026-12-08 se eliminaron por error 404 ventas de la Sucursal Centro (20–30 nov 2026). Se restauró el respaldo en una base aislada y se reincorporaron solo esas ventas en 0,14 min, sin duplicados y sin perder la venta registrada después. Los datos coinciden con la línea base. |
| Cronología | Línea base 2026-12-08 23:10:15.683736-05 → respaldo 2026-12-08 23:10:17 -05 → DELETE+COMMIT 2026-12-08 23:10:18.60286-05 → restauración 2026-12-08 23:10:20 -05 → validación 2026-12-08 23:10:21 -05 → reincorporación 2026-12-08 23:10:26 -05 → verificación final 2026-12-08 23:10:26 -05. |
| Impacto | 404 ventas (total 65310.73) de la Sucursal 2 ausentes durante 0,14 min; las sucursales 1 y 3 no se vieron afectadas y siguieron operando. |
| Causa raíz | Un DELETE masivo pudo ejecutarse y confirmarse en producción sin verificación previa del alcance (sin SELECT con el mismo WHERE, sin revisión por pares y con permisos de DELETE amplios para el rol operativo). |
| Cómo se resolvió | Verificación sha256, restauración con `--exit-on-error` en `lab_respaldo_restaurada` (template0), validación contra la línea base, exportación CSV, anti-join + cotejo con ids, INSERT con OVERRIDING SYSTEM VALUE dentro de una transacción validada y COMMIT. |
| Qué funcionó bien | Línea base previa (huellas e ids), respaldo verificado con sha256 y catálogo, restauración aislada, validaciones automáticas antes del COMMIT y bitácora en tiempo real. |
| Qué se puede mejorar | El RPO real depende de la frecuencia del respaldo lógico; no existe archivado de WAL; la detección dependió de una consulta manual. |
| Acciones preventivas | 1) Restringir DELETE en `ventas` a un rol de mantenimiento y exigir SELECT previo + transacción explícita – Responsable: DBA – Plazo: 1 semana. 2) Activar archivado continuo de WAL (`archive_timeout=5min`) y PITR con pg_basebackup semanal – Responsable: DBA/Infraestructura – Plazo: 2 semanas. 3) Prueba mensual de restauración automatizada con medición de RTO – Responsable: DBA – Plazo: 1 mes. 4) Alerta por caída anómala de ventas por sucursal – Responsable: Equipo de monitoreo – Plazo: 1 mes. |
| Cumplimiento del RTO y el RPO | RTO: 0,14 min ≤ 120 min (cumple). RPO: punto de recuperación = inicio de pg_dump; cumple en la prueba, pero con respaldos lógicos periódicos no garantiza 5 min sin WAL/PITR. |

## Fase 12. Entregables

- Scripts: `scripts/00_preparacion.sql`, `01_consulta_critica.sql`, `02_linea_base.sql`, `respaldo.sh`, `03_incidente.sql`, `restauracion.sh`, `04_validacion.sql`, `05_recuperacion.sql`, `06_verificacion_final.sql`.
- Evidencias: `evidence/` (linea_base.txt, ids_afectados.csv, catalogo.txt, pg_dump.log, pg_restore.log, despues_incidente.txt, validacion.txt, despues_recuperacion.txt, lab_respaldo.dump.sha256, bitacora.md). El archivo `lab_respaldo.dump` no se publica; basta su suma sha256 (`ac30f54d458ab495cb2374a2b0fb56078397164ccdd76930cb572d740b3e7c9c`).
- Capturas 1 a 6: puntos de control de `bootstrap.ps1` (ver `docs/capturas.md`).
- Cierre: `DROP DATABASE lab_respaldo_restaurada` ejecutado desde `postgres` con 0 conexiones abiertas; sin credenciales en la carpeta de trabajo (`~/.pgpass` solo dentro del contenedor).

## Tabla 6. Registro del uso de inteligencia artificial

| Herramienta | Para qué se utilizó (consulta resumida) | Cómo se verificó (ejecución o documentación) |
|---|---|---|
| Claude Code (Anthropic, modelo Claude Opus 5.5) | Automatizar la práctica con Docker Compose y `bootstrap.ps1` (validaciones PASS/FAIL, bitácora, puntos de control) a partir de los scripts de la guía, y redactar el borrador de las tablas y respuestas a partir de las evidencias. | Ejecución real completa en PostgreSQL 18: cada resultado se valida con consultas (conteos, huellas md5, restricciones, huérfanas, duplicados) y códigos de salida; los valores del informe se extraen de los archivos de `evidence/`. |
| Claude Code (Anthropic, modelo Claude Opus 5.5) | Validación previa al COMMIT con variables de psql (`\gset`, `\if`) para decidir COMMIT/ROLLBACK. | Documentación oficial de psql (meta-comandos `\gset`, `\if`, `:ROW_COUNT`) y ejecución: el script mostró `DECISIÓN: COMMIT` con todos los contadores coincidentes. |
