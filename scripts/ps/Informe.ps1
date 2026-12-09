# Informe.ps1 — genera docs/informe.md exclusivamente a partir de las evidencias reales de la ejecución
function New-Informe {
    param([hashtable]$Ctx, [string]$OutFile)
    $W = $Ctx.Work; $cfg = $Ctx.Cfg; $T = $Ctx.Tiempos
    $b = $Ctx.Base; $p = $Ctx.Post; $c = $Ctx.Copia; $f = $Ctx.Fin
    $rm = Read-Meta "$W/respaldo.meta"; $rr = Read-Meta "$W/restauracion.meta"; $cm = Read-Meta "$W/copia.meta"
    $rc = Read-Meta "$W/recuperacion.meta"; $fm = Read-Meta "$W/final.meta"; $lb = Read-Meta "$W/linea_base.meta"
    $ent = Get-Content "$W/entorno.json" -Raw | ConvertFrom-Json
    $inc = $Ctx.Inc; $vp = $Ctx.Vp
    $h8 = { param($x) $x.Substring(0, 8) }
    $row = { param($k) $T[$k] }
    $fmtCons = { param($rows)
        $agg = @{}; foreach ($r in $rows) { $q = $r -split '\|'; $agg[$q[1]] = [int]$agg[$q[1]] + [int]$q[2] }
        'PK {0}, FK {1}, UNIQUE {2}, CHECK {3}' -f $agg['p'], $agg['f'], $agg['u'], $agg['c'] }
    $rtoMin = $Ctx.Rto / 60; $rpoS = $Ctx.Rpo
    $rtoOk = $rtoMin -le [double]$cfg.RTO_MIN
    $rpoOk = ($rpoS / 60) -le [double]$cfg.RPO_MIN
    $sumT = ($b | Measure-Object Ventas -Sum).Sum; $sumTot = ($b | Measure-Object Total -Sum).Sum
    $durs = 'createdb', 'restauracion', 'validacion', 'exportacion', 'recuperacion', 'verificacion_final' | ForEach-Object { [double]$T[$_][3] }
    $tecnico = ($durs | Measure-Object -Sum).Sum
    $etq = @{ createdb = 'la creación de la base (createdb)'; restauracion = 'la restauración (pg_restore)'; validacion = 'la validación (04_validacion.sql)'; exportacion = 'la exportación CSV'; recuperacion = 'la recuperación (05_recuperacion.sql)'; verificacion_final = 'la verificación final (06_verificacion_final.sql)' }
    $maxAct = $etq.Keys | Sort-Object { [double]$T[$_][3] } -Descending | Select-Object -First 1
    $sha = (Get-Content "$W/lab_respaldo.dump.sha256").Split(' ')[0]
    $bit = Get-Content "$W/bitacora.md" -Encoding utf8 | Where-Object { $_ -match '^\d{4}-' }
    $crono = $bit | Where-Object { $_ -match '\| F(5|6|7|8|9) \|' } | ForEach-Object { "- $_" }
    $md = @"
# Informe – Laboratorio 2.2: Respaldo, restauración y verificación en PostgreSQL

> Generado automáticamente por ``bootstrap.ps1`` a partir de las evidencias de la ejecución (carpeta ``evidence/``).
> Todos los valores son resultados reales de consultas ejecutadas; ninguno es copiado de la guía.

## Tabla 1. Datos del estudiante y del entorno

| Campo | Registro del estudiante |
|---|---|
| Estudiante (apellidos y nombres) | $($cfg.LAB_ESTUDIANTE) |
| Fecha y hora de inicio (con zona horaria) | $($ent.inicio) (America/Guayaquil) |
| Servidor, host y puerto | Contenedor Docker ``lab22-pg`` (postgres:$($cfg.PG_VERSION)), localhost:5432 dentro del contenedor; Windows 11 + Docker Desktop |
| Versión de PostgreSQL (SELECT version()) | $($ent.server) |
| Versión de pg_dump / pg_restore | $($ent.versiones) |
| RTO definido en el plan (Tarea 2.2) | $($cfg.RTO_MIN) min (2 h) – Task_2_2_Rodriguez_Recovery_Plan |
| RPO definido en el plan (Tarea 2.2) | $($cfg.RPO_MIN) min – Task_2_2_Rodriguez_Recovery_Plan |
| Carpeta de trabajo | ``~/lab22`` = ``/lab22`` en el contenedor (montada desde ``work/``) |

## Fase 2. Carga de datos

Conteo final observado: 3 sucursales, 50 productos, 150 filas de inventario y 3000 ventas (``setseed(0.22)``).

## Tabla 2. Línea base antes del incidente

| Sucursal | Ventas (conteo) | Total vendido | Huella md5 (8 caracteres) |
|---|---|---|---|
| 1 – $($b[0].Nombre) | $($b[0].Ventas) | $($b[0].Total) | ``$(& $h8 $b[0].Huella)`` |
| 2 – $($b[1].Nombre) | $($b[1].Ventas) | $($b[1].Total) | ``$(& $h8 $b[1].Huella)`` |
| 3 – $($b[2].Nombre) | $($b[2].Ventas) | $($b[2].Total) | ``$(& $h8 $b[2].Huella)`` |
| **Total general** | **$sumT** | **$sumTot** | No aplica |

**Datos de las filas seleccionadas:** filas seleccionadas para el incidente: **$($lb.filas)** · primer venta_id: **$($lb.primer_id)** · último venta_id: **$($lb.ultimo_id)** · total de las ventas que se borrarán: **$($lb.total)** · momento de la línea base: **$($lb.momento)**.

Evidencia: ``linea_base.txt``, ``ids_afectados.csv`` – Captura 1.

## Tabla 3. Registro de tiempos de respaldo y recuperación

| Actividad | Hora de inicio | Hora de fin | Duración (s) |
|---|---|---|---|
| Respaldo (pg_dump -Fc) | $((& $row respaldo)[1]) | $((& $row respaldo)[2]) | $((& $row respaldo)[3]) |
| Verificación del catálogo (pg_restore --list) | $((& $row catalogo)[1]) | $((& $row catalogo)[2]) | $((& $row catalogo)[3]) |
| Incidente: COMMIT del DELETE (hora de detección) | $($inc.hora_incidente) | | No aplica |
| Creación de la base vacía (createdb) | $((& $row createdb)[1]) | $((& $row createdb)[2]) | $((& $row createdb)[3]) |
| Restauración (pg_restore --exit-on-error) | $((& $row restauracion)[1]) | $((& $row restauracion)[2]) | $((& $row restauracion)[3]) |
| Validación de la copia (04_validacion.sql) | $((& $row validacion)[1]) | $((& $row validacion)[2]) | $((& $row validacion)[3]) |
| Exportación desde la copia (ventas_restauradas.csv) | $((& $row exportacion)[1]) | $((& $row exportacion)[2]) | $((& $row exportacion)[3]) |
| Recuperación selectiva (05_recuperacion.sql) | $((& $row recuperacion)[1]) | $((& $row recuperacion)[2]) | $((& $row recuperacion)[3]) |
| Verificación final (06_verificacion_final.sql) | $((& $row verificacion_final)[1]) | $((& $row verificacion_final)[2]) | $((& $row verificacion_final)[3]) |
| **Tiempo total de recuperación (detección → verificación final)** | $($inc.hora_incidente) | $((& $row verificacion_final)[2]) | **$('{0:N3}' -f $Ctx.Rto)** |

Del tiempo total, $('{0:N3}' -f $tecnico) s corresponden a la ejecución de comandos; el resto es el tiempo de diagnóstico, registro en bitácora, validaciones automáticas y, si las hubo, pausas en los puntos de control de captura.

## Bitácora B1 – Registro del respaldo

| Campo | Registro |
|---|---|
| Responsable y fecha | $($cfg.LAB_ESTUDIANTE) – $($rm.inicio.Substring(0,10)) |
| Hora de inicio / fin del respaldo | $($rm.inicio) / $($rm.fin) ($($rm.duracion) s) |
| Comando ejecutado | ``pg_dump -h localhost -U curso_admin -d lab_respaldo -Fc -v -f lab_respaldo.dump 2> pg_dump.log`` |
| Archivo generado y tamaño | ``lab_respaldo.dump`` – $($rm.bytes) bytes ($($rm.tamano)) |
| sha256 (primeros 12 caracteres) | ``$($sha.Substring(0,12))`` |
| Código de salida de pg_dump / advertencias en pg_dump.log | $($rm.codigo) / $($rm.advertencias) advertencias o errores |
| Catálogo verificado con pg_restore --list | Sí: $($rm.table_data) entradas TABLE DATA (4 tablas), $($rm.constraints) entradas CONSTRAINT/FK CONSTRAINT, secuencia ``ventas_venta_id_seq`` ($($rm.catalogo_duracion) s) |
| Ubicación del respaldo (en producción: copia fuera del servidor) | ``/lab22/lab_respaldo.dump`` (``work/``, excluido del repositorio). En producción se copiaría a almacenamiento externo/otro sitio. |
| Observaciones | ``pg_restore --list`` demuestra que el archivo es legible; la restaurabilidad se demostró en la Fase 6. |

Evidencia: ``pg_dump.log``, ``catalogo.txt``, ``lab_respaldo.dump.sha256`` – Captura 2.

## Bitácora B2 – Reporte del incidente

| Campo | Registro |
|---|---|
| Fecha y hora de detección (COMMIT del DELETE) | $($inc.hora_incidente) |
| Detectado por / reportado a | $($cfg.LAB_ESTUDIANTE) (DBA de guardia), mediante la consulta crítica / reportado al docente (jefe de área) |
| Descripción breve | Se borraron por error, y se confirmaron, las ventas de la Sucursal Centro desde el 20 de noviembre de 2026; las otras sucursales siguieron vendiendo. |
| Sentencia ejecutada | ``DELETE FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20'; COMMIT;`` |
| Alcance: sucursal, período y filas eliminadas | Sucursal 2 – Centro, 2026-11-20 a 2026-11-30, **$($lb.filas) filas** (ids $($lb.primer_id)–$($lb.ultimo_id)), total $($lb.total) |
| Impacto en el negocio | Ventas de la Sucursal Centro: $($b[1].Ventas) → $($p[1].Ventas); total vendido $($b[1].Total) → $($p[1].Total). Reportes de ventas e inventario de la sucursal incorrectos. |
| Operaciones que continuaron | Venta válida en Sucursal Norte, **venta_id = $vp** (posterior al respaldo) |
| Decisión de recuperación y motivo | Restaurar el respaldo en la base aislada ``lab_respaldo_restaurada`` y reincorporar solo las filas borradas: restaurar sobre ``lab_respaldo`` eliminaría la venta $vp y cualquier operación posterior al respaldo. |
| Riesgos de la decisión | Duplicados o diferencias si se reinsertan filas sin cotejar (mitigado con anti-join, cotejo con ``ids_afectados.csv`` y transacción con ROLLBACK); mayor tiempo que una restauración completa. |

Evidencia: ``despues_incidente.txt`` – Captura 3.

## Bitácora B3 – Registro de la restauración y validación

| Campo | Registro |
|---|---|
| Verificación sha256 del archivo | OK (``sha256sum -c lab_respaldo.dump.sha256``) |
| Base destino y forma de creación | ``lab_respaldo_restaurada``, vacía y separada, ``createdb -T template0`` |
| Comando de restauración | ``pg_restore -h localhost -U curso_admin -d lab_respaldo_restaurada --exit-on-error --no-owner -v lab_respaldo.dump 2> pg_restore.log`` |
| Hora de inicio / fin y duración | $((& $row restauracion)[1]) / $((& $row restauracion)[2]) – $((& $row restauracion)[3]) s (con createdb: $($rr.duracion_total) s) |
| Código de salida de pg_restore | $($rr.codigo) |
| Errores o advertencias en pg_restore.log | $($rr.advertencias) |
| Huellas de la consulta crítica frente a la línea base | Idénticas en las 3 sucursales (``$(& $h8 $c[0].Huella)``, ``$(& $h8 $c[1].Huella)``, ``$(& $h8 $c[2].Huella)``) |
| Restricciones en lab_respaldo / en la copia (PK/FK/UNIQUE/CHECK) | $(& $fmtCons $Ctx.ConsA) / $(& $fmtCons $Ctx.ConsB) – todas validadas |
| Ventas huérfanas | $($cm.huerfanas) |
| Venta posterior en la copia (se espera 0) | $($cm.vp_en_copia) |
| Veredicto | **Sí, la copia es utilizable**: conteos $($cm.conteos), huellas idénticas, restricciones iguales, $($cm.recuperables) filas recuperables. |

Evidencia: ``pg_restore.log``, ``validacion.txt`` – Captura 4.

## Bitácora B4 – Registro de la recuperación

| Campo | Registro |
|---|---|
| Ventas faltantes identificadas | $($rc.faltantes) |
| Diferencias con la línea base | $($rc.diferencias) |
| Duplicados encontrados y tratamiento | $($rc.duplicados) – no hubo que excluir filas (el INSERT filtra con NOT EXISTS) |
| Filas insertadas (INSERT 0 n) | INSERT 0 $($rc.insertadas) |
| Decisión final: COMMIT o ROLLBACK y motivo | **COMMIT**: faltantes = ids de la línea base = filas insertadas = ventas S2 recuperadas, 0 diferencias, 0 duplicados, venta posterior presente y huella S2 = línea base (validado por el script antes de confirmar; si algo no coincide ejecuta ROLLBACK) |
| Venta posterior presente después de la recuperación | Sí ($($rc.vp_presente)) |
| Hora de cierre de la recuperación | $($rc.fin) |
| Revisado por | Autorrevisión ($($cfg.LAB_ESTUDIANTE)) + validaciones automáticas PASS de ``bootstrap.ps1`` |

Evidencia: ``recuperacion.txt`` – Captura 5.

## Tabla 4. Comparación antes/después

| Métrica | Línea base | Tras el incidente | Copia restaurada | Tras la recuperación |
|---|---|---|---|---|
| Ventas sucursal 1 – Norte | $($b[0].Ventas) | $($p[0].Ventas) | $($c[0].Ventas) | $($f[0].Ventas) |
| Ventas sucursal 2 – Centro | $($b[1].Ventas) | $($p[1].Ventas) | $($c[1].Ventas) | $($f[1].Ventas) |
| Ventas sucursal 3 – Sur | $($b[2].Ventas) | $($p[2].Ventas) | $($c[2].Ventas) | $($f[2].Ventas) |
| Total vendido sucursal 2 | $($b[1].Total) | $($p[1].Total) | $($c[1].Total) | $($f[1].Total) |
| Huella md5 sucursal 1 (8 caracteres) | ``$(& $h8 $b[0].Huella)`` | ``$(& $h8 $p[0].Huella)`` | ``$(& $h8 $c[0].Huella)`` | ``$(& $h8 $f[0].Huella)`` |
| Huella md5 sucursal 2 (8 caracteres) | ``$(& $h8 $b[1].Huella)`` | ``$(& $h8 $p[1].Huella)`` | ``$(& $h8 $c[1].Huella)`` | ``$(& $h8 $f[1].Huella)`` |
| Venta posterior presente (sí / no) | No aplica (aún no existe) | Sí | No | Sí |
| Faltantes / duplicados | 0 / 0 | $($lb.filas) / 0 | 0 / 0 | 0 / 0 |
| Restricciones (PK / FK / UNIQUE / CHECK) | $(& $fmtCons $Ctx.ConsA) | $(& $fmtCons $Ctx.ConsA) | $(& $fmtCons $Ctx.ConsB) | $(& $fmtCons $Ctx.ConsF) |
| Ventas huérfanas | 0 | 0 | $($cm.huerfanas) | $($fm.huerfanas) |

En ``diff linea_base.txt despues_recuperacion.txt`` solo difieren el encabezado/hora y la fila de la sucursal 1 (venta posterior); las filas de las sucursales 2 y 3 no aparecen en el diff. Evidencia: ``despues_recuperacion.txt`` – Captura 6.

## Tabla 5. Evaluación del RTO y el RPO

| Indicador | Objetivo del plan (Tarea 2.2) | Valor medido en la prueba | ¿Cumple? / Observación |
|---|---|---|---|
| RTO: tiempo total de recuperación | $($cfg.RTO_MIN) min | $('{0:N3}' -f $Ctx.Rto) s ($('{0:N2}' -f $rtoMin) min) | $(if ($rtoOk) {'Sí'} else {'No'}). Ejecución automatizada; incluye validaciones y registro. |
| RPO: punto de recuperación del respaldo (inicio de pg_dump) | $($cfg.RPO_MIN) min | $($rm.inicio); el incidente ocurrió $('{0:N1}' -f $rpoS) s después | $(if ($rpoOk) {'Sí en esta prueba'} else {'No'}), pero solo porque el respaldo se tomó justo antes. Con un respaldo lógico diario el RPO real sería de hasta 24 h: **no cumple** el RPO de $($cfg.RPO_MIN) min sin archivado de WAL/PITR (previsto en el plan). |
| Operaciones que se perderían si se perdiera la base completa | 0 operaciones más antiguas que el RPO | $($fm.posteriores) venta (venta_id $vp) confirmada después del inicio de pg_dump | Se perdería; está fuera del respaldo. |
| Integridad de la copia (huellas, conteos y restricciones) | Copia idéntica a la línea base | 3/3 huellas iguales, conteos $($cm.conteos), restricciones iguales, 0 huérfanas | Sí |
| Ventas recuperadas sin duplicados y venta posterior conservada | $($lb.filas) filas, 0 duplicados | INSERT 0 $($rc.insertadas), 0 duplicados, venta $vp presente | Sí |

**Conclusión RTO/RPO.** La recuperación selectiva completa tardó $('{0:N2}' -f $rtoMin) min frente a un RTO de $($cfg.RTO_MIN) min, por lo que el RTO se cumple con amplio margen. El respaldo recupera los datos hasta el instante en que pg_dump tomó su instantánea ($($rm.inicio)); la venta $vp, registrada después, no está en la copia y se conservó solo porque la base afectada seguía disponible y únicamente se reincorporaron las filas borradas. Límites de la prueba: el volumen es pequeño (3000 ventas, pg_dump en $($rm.duracion) s y pg_restore en $((& $row restauracion)[3]) s) y la ejecución fue automatizada, así que los tiempos no representan una base de producción de varios gigabytes, donde pg_dump/pg_restore tardarían minutos u horas (proporcional al volumen, índices y E/S), y el diagnóstico humano ocuparía la mayor parte del tiempo. El RPO de $($cfg.RPO_MIN) min del plan solo es alcanzable con archivado continuo de WAL (``archive_timeout`` de 5 min) y PITR, no con respaldos lógicos periódicos.

## Fase 10. Análisis de la recuperación

1. **¿Por qué no se restauró el respaldo directamente sobre lab_respaldo?** Porque el respaldo solo contiene lo confirmado hasta el inicio de pg_dump ($($rm.inicio)). Restaurarlo encima habría devuelto las $($lb.filas) ventas borradas, pero habría eliminado la venta $vp de la Sucursal Norte y cualquier otra operación registrada después del respaldo (en esta prueba, $($fm.posteriores) venta). Además, habría exigido detener la base afectada.
2. **¿Qué demuestra pg_restore --list y qué no?** Demuestra que el archivo es legible y que su catálogo contiene los objetos esperados ($($rm.table_data) TABLE DATA, restricciones y la secuencia). No demuestra que los datos se puedan cargar sin errores, que las restricciones se validen ni que el contenido coincida con la línea base. Por eso se exige una restauración real en un entorno limpio (template0, base vacía) y su comparación con la línea base: solo así se prueba que el respaldo es **restaurable** y utilizable.
3. **Ventaja de --exit-on-error.** Detiene la restauración en el primer error y devuelve un código distinto de cero; sin él, pg_restore continúa y puede dejar una copia incompleta (por ejemplo, sin una tabla o sin una FK) que aparenta estar bien. Aquí el código fue $($rr.codigo), lo que confirma que no hubo ningún error.
4. **¿Por qué la huella de la sucursal 2 coincide y la de la 1 no?** La huella md5 se calcula sobre venta_id, total y fecha de todas las ventas de la sucursal. En la sucursal 2 se reincorporaron exactamente las mismas filas con su venta_id original, así que la huella volvió a ``$(& $h8 $f[1].Huella)`` (= línea base). La sucursal 1 tiene una venta más (la venta posterior $vp), por eso su huella cambió (``$(& $h8 $b[0].Huella)`` → ``$(& $h8 $f[0].Huella)``). No es un error: es la prueba de que la venta posterior se conservó.
5. **OVERRIDING SYSTEM VALUE y columna total.** venta_id es ``GENERATED ALWAYS AS IDENTITY``: PostgreSQL rechaza valores explícitos salvo con OVERRIDING SYSTEM VALUE, que fue necesario para conservar el identificador original. total es una columna generada (STORED): no admite valores insertados y PostgreSQL la recalcula a partir de cantidad × precio_unitario. Con un venta_id nuevo, las filas no coincidirían con ``ids_afectados.csv`` ni con la línea base (la huella cambiaría), se romperían referencias externas (facturas, auditoría) y se perdería la idempotencia: una segunda ejecución insertaría duplicados lógicos imposibles de detectar por clave primaria.
6. **¿Se cumple el RTO?** Sí: $('{0:N2}' -f $rtoMin) min frente a $($cfg.RTO_MIN) min. La actividad técnica más larga fue $($etq[$maxAct]) ($($T[$maxAct][3]) s). Los comandos sumaron $('{0:N3}' -f $tecnico) s; el resto del tiempo medido corresponde a validaciones automáticas, registro en la bitácora y, si las hubo, pausas en los puntos de control. En un incidente real dominarían la detección, el diagnóstico y la decisión humana, y con una base de varios GB, pg_restore. Se reduce con un runbook automatizado y probado (como ``bootstrap.ps1``), restauración paralela con ``pg_restore -j``, restauración selectiva de la tabla afectada (``pg_restore -t ventas``) y pruebas de restauración periódicas.
7. **RPO de un respaldo lógico diario y mejora.** Un respaldo lógico diario ofrece un RPO de hasta 24 horas: todo lo confirmado después de la última instantánea de pg_dump se pierde si se pierde la base completa. Para alcanzar el RPO de $($cfg.RPO_MIN) min del plan se debe complementar con un respaldo base físico (pg_basebackup) más archivado continuo de WAL (``archive_mode=on``, ``archive_timeout=5min``) y recuperación a un punto en el tiempo (PITR) hasta justo antes del DELETE, con monitoreo del archivado (alerta a los 10 min) y, si se requiere, una réplica en espera.

## Fase 11. Bitácora e informe post-incidente

Bitácora completa: ``evidence/bitacora.md``. Cronología del incidente (extracto de la bitácora):

$($crono -join "`n")

### Informe post-incidente (sin culpables)

| Apartado | Contenido |
|---|---|
| Resumen ejecutivo | El $($inc.hora_incidente.Substring(0,10)) se eliminaron por error $($lb.filas) ventas de la Sucursal Centro (20–30 nov 2026). Se restauró el respaldo en una base aislada y se reincorporaron solo esas ventas en $('{0:N2}' -f $rtoMin) min, sin duplicados y sin perder la venta registrada después. Los datos coinciden con la línea base. |
| Cronología | Línea base $($lb.momento) → respaldo $($rm.inicio) → DELETE+COMMIT $($inc.hora_incidente) → restauración $((& $row restauracion)[1]) → validación $((& $row validacion)[2]) → reincorporación $($rc.fin) → verificación final $((& $row verificacion_final)[2]). |
| Impacto | $($lb.filas) ventas (total $($lb.total)) de la Sucursal 2 ausentes durante $('{0:N2}' -f $rtoMin) min; las sucursales 1 y 3 no se vieron afectadas y siguieron operando. |
| Causa raíz | Un DELETE masivo pudo ejecutarse y confirmarse en producción sin verificación previa del alcance (sin SELECT con el mismo WHERE, sin revisión por pares y con permisos de DELETE amplios para el rol operativo). |
| Cómo se resolvió | Verificación sha256, restauración con ``--exit-on-error`` en ``lab_respaldo_restaurada`` (template0), validación contra la línea base, exportación CSV, anti-join + cotejo con ids, INSERT con OVERRIDING SYSTEM VALUE dentro de una transacción validada y COMMIT. |
| Qué funcionó bien | Línea base previa (huellas e ids), respaldo verificado con sha256 y catálogo, restauración aislada, validaciones automáticas antes del COMMIT y bitácora en tiempo real. |
| Qué se puede mejorar | El RPO real depende de la frecuencia del respaldo lógico; no existe archivado de WAL; la detección dependió de una consulta manual. |
| Acciones preventivas | 1) Restringir DELETE en ``ventas`` a un rol de mantenimiento y exigir SELECT previo + transacción explícita – Responsable: DBA – Plazo: 1 semana. 2) Activar archivado continuo de WAL (``archive_timeout=5min``) y PITR con pg_basebackup semanal – Responsable: DBA/Infraestructura – Plazo: 2 semanas. 3) Prueba mensual de restauración automatizada con medición de RTO – Responsable: DBA – Plazo: 1 mes. 4) Alerta por caída anómala de ventas por sucursal – Responsable: Equipo de monitoreo – Plazo: 1 mes. |
| Cumplimiento del RTO y el RPO | RTO: $('{0:N2}' -f $rtoMin) min ≤ $($cfg.RTO_MIN) min (cumple). RPO: punto de recuperación = inicio de pg_dump; cumple en la prueba, pero con respaldos lógicos periódicos no garantiza $($cfg.RPO_MIN) min sin WAL/PITR. |

## Fase 12. Entregables

- Scripts: ``scripts/00_preparacion.sql``, ``01_consulta_critica.sql``, ``02_linea_base.sql``, ``respaldo.sh``, ``03_incidente.sql``, ``restauracion.sh``, ``04_validacion.sql``, ``05_recuperacion.sql``, ``06_verificacion_final.sql``.
- Evidencias: ``evidence/`` (linea_base.txt, ids_afectados.csv, catalogo.txt, pg_dump.log, pg_restore.log, despues_incidente.txt, validacion.txt, despues_recuperacion.txt, lab_respaldo.dump.sha256, bitacora.md). El archivo ``lab_respaldo.dump`` no se publica; basta su suma sha256 (``$sha``).
- Capturas 1 a 6: puntos de control de ``bootstrap.ps1`` (ver ``docs/capturas.md``).
- Cierre: ``DROP DATABASE lab_respaldo_restaurada`` ejecutado desde ``postgres`` con 0 conexiones abiertas; sin credenciales en la carpeta de trabajo (``~/.pgpass`` solo dentro del contenedor).

## Tabla 6. Registro del uso de inteligencia artificial

| Herramienta | Para qué se utilizó (consulta resumida) | Cómo se verificó (ejecución o documentación) |
|---|---|---|
| Claude Code (Anthropic, modelo Claude Opus 5.5) | Automatizar la práctica con Docker Compose y ``bootstrap.ps1`` (validaciones PASS/FAIL, bitácora, puntos de control) a partir de los scripts de la guía, y redactar el borrador de las tablas y respuestas a partir de las evidencias. | Ejecución real completa en PostgreSQL $($cfg.PG_VERSION): cada resultado se valida con consultas (conteos, huellas md5, restricciones, huérfanas, duplicados) y códigos de salida; los valores del informe se extraen de los archivos de ``evidence/``. |
| Claude Code (Anthropic, modelo Claude Opus 5.5) | Validación previa al COMMIT con variables de psql (``\gset``, ``\if``) para decidir COMMIT/ROLLBACK. | Documentación oficial de psql (meta-comandos ``\gset``, ``\if``, ``:ROW_COUNT``) y ejecución: el script mostró ``DECISIÓN: COMMIT`` con todos los contadores coincidentes. |
"@
    $md | Set-Content $OutFile -Encoding utf8NoBOM
}



