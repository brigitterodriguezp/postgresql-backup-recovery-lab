-- 00_preparacion.sql — Fase 2: base de inventario y ventas con datos sintéticos
-- Ejecutar desde ~/lab22: psql -h localhost -U curso_admin -d postgres -f 00_preparacion.sql
CREATE DATABASE lab_respaldo;
\c lab_respaldo
CREATE TABLE sucursales (
    sucursal_id integer PRIMARY KEY,
    nombre      text NOT NULL UNIQUE
);
CREATE TABLE productos (
    producto_id integer PRIMARY KEY,
    sku         text NOT NULL UNIQUE,
    descripcion text NOT NULL,
    precio      numeric(10,2) NOT NULL CHECK (precio > 0)
);
CREATE TABLE inventario (
    sucursal_id integer NOT NULL REFERENCES sucursales,
    producto_id integer NOT NULL REFERENCES productos,
    stock       integer NOT NULL CHECK (stock >= 0),
    PRIMARY KEY (sucursal_id, producto_id)
);
CREATE TABLE ventas (
    venta_id        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sucursal_id     integer NOT NULL REFERENCES sucursales,
    producto_id     integer NOT NULL REFERENCES productos,
    cantidad        integer NOT NULL CHECK (cantidad > 0),
    precio_unitario numeric(10,2) NOT NULL CHECK (precio_unitario > 0),
    total           numeric(12,2) GENERATED ALWAYS AS (cantidad * precio_unitario) STORED,
    vendido_en      timestamptz NOT NULL
);
CREATE INDEX ON ventas (sucursal_id, vendido_en);
INSERT INTO sucursales VALUES
    (1, 'Sucursal Norte'), (2, 'Sucursal Centro'), (3, 'Sucursal Sur');
SELECT setseed(0.22);                          -- datos reproducibles
INSERT INTO productos
SELECT g, 'SKU-' || lpad(g::text, 4, '0'), 'Producto sintético ' || g,
       round((5 + random() * 95)::numeric, 2)
FROM generate_series(1, 50) AS g;
INSERT INTO inventario
SELECT s.sucursal_id, p.producto_id, 50 + (random() * 150)::int
FROM sucursales AS s CROSS JOIN productos AS p;
INSERT INTO ventas (sucursal_id, producto_id, cantidad, precio_unitario, vendido_en)
SELECT v.sucursal_id, v.producto_id, v.cantidad, p.precio, v.vendido_en
FROM (SELECT 1 + floor(random() * 3)::int  AS sucursal_id,
             1 + floor(random() * 50)::int AS producto_id,
             1 + floor(random() * 5)::int  AS cantidad,
             timestamptz '2026-11-01 08:00'
               + random() * interval '29 days 12 hours' AS vendido_en
      FROM generate_series(1, 3000)) AS v
JOIN productos AS p USING (producto_id)
ORDER BY v.vendido_en;                        -- venta_id en orden cronológico
ANALYZE;
SELECT (SELECT count(*) FROM sucursales) AS sucursales,
       (SELECT count(*) FROM productos)  AS productos,
       (SELECT count(*) FROM inventario) AS inventario,
       (SELECT count(*) FROM ventas)     AS ventas;
