-- 02_linea_base.sql — Fase 3 (psql -h localhost -U curso_admin -d lab_respaldo -f 02_linea_base.sql)
\o linea_base.txt
SELECT now() AS momento_linea_base, current_setting('TimeZone') AS zona;
\i 01_consulta_critica.sql
SELECT count(*)      AS filas_a_borrar,
       min(venta_id) AS primer_id,
       max(venta_id) AS ultimo_id,
       sum(total)    AS total_a_borrar
FROM ventas
WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20';
\o
CREATE TEMP TABLE afectados AS
SELECT venta_id FROM ventas
WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20' ORDER BY venta_id;
\copy afectados TO 'ids_afectados.csv' CSV HEADER
\! cat linea_base.txt
