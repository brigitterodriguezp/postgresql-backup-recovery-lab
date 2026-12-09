# Capturas obligatorias (puntos de control)

`bootstrap.ps1` (sin `-NoPause`) se detiene en seis puntos de control con un aviso amarillo
`>>> PUNTO DE CONTROL - CAPTURA n`. Tome la captura de la consola y presione **Enter** para continuar.

| Captura | Fase | Qué debe verse en consola |
|---|---|---|
| 1 | F3 | Salida de `02_linea_base.sql`: momento y zona, consulta crítica con huellas md5, filas a borrar e ids |
| 2 | F4 | `respaldo.sh`: inicio/fin, código de salida 0, duración, tamaño, sha256 y `pg_restore --list` filtrado con grep |
| 3 | F5 | `03_incidente.sql`: `\conninfo`, `DELETE n` + `COMMIT`, hora del incidente, venta posterior y consulta crítica después del incidente |
| 4 | F6 | `restauracion.sh`: `sha256sum -c` OK, código de pg_restore 0, duraciones y salida completa de `04_validacion.sql` + validaciones PASS |
| 5 | F7 | `05_recuperacion.sql`: faltantes, diferencias, duplicados, `INSERT 0 n`, comprobaciones y `DECISIÓN: COMMIT` |
| 6 | F8 | `06_verificacion_final.sql`: `diff` (solo encabezado y sucursal 1 difieren) + validaciones PASS |

Sugerencia: maximice la ventana de PowerShell y use `Win + Shift + S`.
