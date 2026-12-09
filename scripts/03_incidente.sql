-- 03_incidente.sql — Fase 5 (psql -d lab_respaldo desde ~/lab22)
\conninfo
\timing on
BEGIN;
DELETE FROM ventas                             -- el operador confirma por error
 WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20';
COMMIT;
SELECT clock_timestamp() AS hora_incidente,
       extract(epoch FROM clock_timestamp()) AS epoch_incidente \gset
\echo 'Hora del COMMIT del DELETE (detección):' :hora_incidente
-- La operación continúa en otra sucursal
INSERT INTO ventas (sucursal_id, producto_id, cantidad, precio_unitario, vendido_en)
SELECT 1, producto_id, 2, precio, clock_timestamp()
FROM productos WHERE producto_id = 7
RETURNING venta_id AS venta_posterior \gset
\echo 'Venta válida posterior registrada con venta_id =' :venta_posterior
-- Metadatos para los scripts siguientes (automatización)
\o incidente.meta
\qecho 'venta_posterior=' :venta_posterior
\qecho 'hora_incidente=' :hora_incidente
\qecho 'epoch_incidente=' :epoch_incidente
\o despues_incidente.txt
\i 01_consulta_critica.sql
\o
\! cat despues_incidente.txt
