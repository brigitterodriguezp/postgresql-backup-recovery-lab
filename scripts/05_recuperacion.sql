-- 05_recuperacion.sql — Fase 7 (en lab_respaldo; antes: \set venta_posterior <ID>)
-- Opcional: -v huella_s2_base=<md5 línea base S2> agrega una verificación de huella antes del COMMIT.
-- Ejecutar con ON_ERROR_STOP=1: ante cualquier error psql termina y la transacción se revierte.
\timing on
SELECT clock_timestamp() AS inicio_recuperacion;
BEGIN;
CREATE TEMP TABLE ventas_paso (
    venta_id        bigint PRIMARY KEY,
    sucursal_id     integer,
    producto_id     integer,
    cantidad        integer,
    precio_unitario numeric(10,2),
    vendido_en      timestamptz
) ON COMMIT DROP;
CREATE TEMP TABLE ids_afectados (venta_id bigint PRIMARY KEY) ON COMMIT DROP;
\copy ventas_paso FROM 'ventas_restauradas.csv' CSV HEADER
\copy ids_afectados FROM 'ids_afectados.csv' CSV HEADER
-- 1) Ventas faltantes: están en la copia, pero no en la base afectada
SELECT count(*) AS faltantes
FROM ventas_paso AS p
WHERE NOT EXISTS (SELECT 1 FROM ventas AS v WHERE v.venta_id = p.venta_id) \gset
\echo '1) faltantes =' :faltantes
-- 2) Cotejo con la línea base (debe ser 0)
SELECT count(*) AS diferencias_con_linea_base
FROM ids_afectados AS a FULL JOIN ventas_paso AS p USING (venta_id)
WHERE a.venta_id IS NULL OR p.venta_id IS NULL \gset
\echo '2) diferencias_con_linea_base =' :diferencias_con_linea_base
-- 3) Duplicados: filas de la copia que ya existen en ventas (debe ser 0)
SELECT count(*) AS duplicados
FROM ventas_paso AS p JOIN ventas AS v USING (venta_id) \gset
\echo '3) duplicados =' :duplicados
SELECT count(*) AS esperadas FROM ids_afectados \gset
\echo '   ids en la línea base (esperadas) =' :esperadas
-- 4) Reincorporar solo las faltantes, conservando su venta_id original
INSERT INTO ventas (venta_id, sucursal_id, producto_id, cantidad, precio_unitario, vendido_en)
OVERRIDING SYSTEM VALUE
SELECT p.venta_id, p.sucursal_id, p.producto_id, p.cantidad, p.precio_unitario, p.vendido_en
FROM ventas_paso AS p
WHERE NOT EXISTS (SELECT 1 FROM ventas AS v WHERE v.venta_id = p.venta_id)
ORDER BY p.venta_id;
\set filas_insertadas :ROW_COUNT
\echo '4) filas insertadas (INSERT 0 n) =' :filas_insertadas
-- 5) Comprobaciones antes de confirmar
SELECT count(*) AS ventas_sucursal_2_recuperadas
FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20' \gset
\echo '5) ventas_sucursal_2_recuperadas =' :ventas_sucursal_2_recuperadas
SELECT count(*) AS venta_posterior_presente FROM ventas WHERE venta_id = :venta_posterior \gset
\echo '5) venta_posterior_presente =' :venta_posterior_presente
\if :{?huella_s2_base}
SELECT md5(coalesce(string_agg(v.venta_id || ':' || v.total || ':'
                               || extract(epoch FROM v.vendido_en),
                               ',' ORDER BY v.venta_id), '')) = :'huella_s2_base' AS huella_ok
FROM ventas AS v WHERE v.sucursal_id = 2 \gset
\echo '5) huella sucursal 2 = línea base:' :huella_ok
\else
\set huella_ok true
\endif
SELECT (:faltantes = :esperadas
        AND :diferencias_con_linea_base = 0
        AND :duplicados = 0
        AND :filas_insertadas = :esperadas
        AND :ventas_sucursal_2_recuperadas = :esperadas
        AND :venta_posterior_presente = 1
        AND :'huella_ok'::boolean) AS validacion_ok \gset
\if :validacion_ok
\echo 'DECISIÓN: COMMIT (todas las comprobaciones coinciden)'
COMMIT;
\else
\echo 'DECISIÓN: ROLLBACK (al menos una comprobación no coincide)'
ROLLBACK;
\endif
SELECT clock_timestamp() AS fin_recuperacion;
