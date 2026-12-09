-- 06_verificacion_final.sql — Fase 8 (en lab_respaldo; antes: \set venta_posterior <ID>)
\o despues_recuperacion.txt
SELECT clock_timestamp() AS inicio_verificacion;
\i 01_consulta_critica.sql
SELECT count(*) AS venta_posterior_presente FROM ventas WHERE venta_id = :venta_posterior;
SELECT count(*) AS ventas_huerfanas
FROM ventas AS v
WHERE NOT EXISTS (SELECT 1 FROM sucursales AS s WHERE s.sucursal_id = v.sucursal_id)
   OR NOT EXISTS (SELECT 1 FROM productos  AS p WHERE p.producto_id = v.producto_id);
SELECT clock_timestamp() AS fin_verificacion;
\o
\! diff linea_base.txt despues_recuperacion.txt
