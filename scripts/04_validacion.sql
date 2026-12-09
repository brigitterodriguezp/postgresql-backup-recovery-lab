-- 04_validacion.sql — Fase 6 (psql -d lab_respaldo_restaurada -v venta_posterior=<ID>)
\echo '--- Conteos por tabla ---'
SELECT 'sucursales' AS tabla, count(*) AS filas FROM sucursales
UNION ALL SELECT 'productos',  count(*) FROM productos
UNION ALL SELECT 'inventario', count(*) FROM inventario
UNION ALL SELECT 'ventas',     count(*) FROM ventas;
\echo '--- Consulta crítica (comparar con la línea base) ---'
\i 01_consulta_critica.sql
\echo '--- Claves y restricciones (p = PK, f = FK, u = UNIQUE, c = CHECK) ---'
SELECT conrelid::regclass AS tabla, contype, count(*) AS cantidad,
       bool_and(convalidated) AS validadas
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace
GROUP BY 1, 2 ORDER BY 1, 2;
\echo '--- Ventas huérfanas (debe ser 0) ---'
SELECT count(*) AS ventas_huerfanas
FROM ventas AS v
WHERE NOT EXISTS (SELECT 1 FROM sucursales AS s WHERE s.sucursal_id = v.sucursal_id)
   OR NOT EXISTS (SELECT 1 FROM productos  AS p WHERE p.producto_id = v.producto_id);
\echo '--- Ventas del incidente presentes en la copia ---'
SELECT count(*) AS filas_recuperables
FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20';
\echo '--- Venta posterior (debe ser 0: no está en el respaldo) ---'
SELECT count(*) AS venta_posterior_en_copia FROM ventas WHERE venta_id = :venta_posterior;
\echo '--- Secuencia de identidad ---'
SELECT pg_get_serial_sequence('ventas', 'venta_id') AS secuencia,
       max(venta_id) AS max_venta_id FROM ventas;
