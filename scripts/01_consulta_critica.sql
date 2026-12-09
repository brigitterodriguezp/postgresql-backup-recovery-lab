SELECT s.sucursal_id,
       s.nombre,
       count(v.venta_id)         AS ventas,
       coalesce(sum(v.total), 0) AS total_vendido,
       md5(coalesce(string_agg(v.venta_id || ':' || v.total || ':'
                               || extract(epoch FROM v.vendido_en),
                               ',' ORDER BY v.venta_id), '')) AS huella
FROM sucursales AS s
LEFT JOIN ventas AS v ON v.sucursal_id = s.sucursal_id
GROUP BY s.sucursal_id, s.nombre
ORDER BY s.sucursal_id;
