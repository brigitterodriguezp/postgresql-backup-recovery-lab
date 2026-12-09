-- exportar_copia.sql — Fase 7, paso previo (psql conectado a lab_respaldo_restaurada, desde ~/lab22)
CREATE TEMP TABLE exportar AS
SELECT venta_id, sucursal_id, producto_id, cantidad, precio_unitario, vendido_en
FROM ventas
WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20'
ORDER BY venta_id;
\copy exportar TO 'ventas_restauradas.csv' CSV HEADER
\! wc -l ventas_restauradas.csv ids_afectados.csv
