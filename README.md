# PostgreSQL Backup & Recovery Lab — Laboratorio 2.2 (ESPE, Gestión de Base de Datos)

Respaldo lógico con `pg_dump -Fc`, restauración aislada con `pg_restore --exit-on-error` y **recuperación
selectiva** de ventas borradas por error, sin perder las operaciones posteriores al respaldo.
Todo se ejecuta con un único punto de entrada reproducible y validado.

## Requisitos
Windows 11 + PowerShell 7, Docker Desktop, Git. (Linux/macOS con `pwsh` también funciona.)

## Uso
```powershell
.\bootstrap.ps1            # ejecución completa con 6 puntos de control para capturas (Enter para avanzar)
.\bootstrap.ps1 -NoPause   # ejecución desatendida
.\bootstrap.ps1 -Reset     # repetir: elimina SOLO lab_respaldo / lab_respaldo_restaurada del contenedor lab22-pg y work/
```
En la primera ejecución se crea `.env` desde `.env.example` con una contraseña aleatoria local. Si faltan
`RTO_MIN` / `RPO_MIN` (Recovery Plan, Tarea 2.2) o el nombre del estudiante, el script los solicita.

## Arquitectura
| Componente | Descripción |
|---|---|
| `docker-compose.yml` | Contenedor propio `lab22-pg` (postgres:18, zona America/Guayaquil), **sin puertos publicados** para no interferir con otros PostgreSQL; `./work` montado en `/lab22` (equivale a `~/lab22`). |
| `bootstrap.ps1` | Orquestador de las 12 fases: etapas con colores, tiempos, PASS/FAIL, detención ante errores críticos, bitácora en tiempo real y protección contra reejecuciones destructivas. |
| `scripts/` | Scripts de la guía con sus nombres exactos (`00_preparacion.sql` … `06_verificacion_final.sql`, `respaldo.sh`, `restauracion.sh`) + `lib.sh` (bitácora y medición) y `exportar_copia.sql`. |
| `scripts/ps/` | Módulo de consola/validación (`Lab22.psm1`) y generador del informe (`Informe.ps1`). |
| `evidence/` | Evidencias reales de la última ejecución (sin el `.dump`; solo su sha256). |
| `docs/` | `informe.md` (Tablas 1–6, B1–B4, análisis, informe post-incidente) y `capturas.md`. |

## Fases
F1 entorno y versiones · F2 datos sintéticos (`setseed(0.22)`: 3 sucursales, 50 productos, 150 inventario, 3000 ventas) ·
F3 línea base (huellas md5, ids afectados) · F4 `pg_dump -Fc` + sha256 + `pg_restore --list` · F5 DELETE confirmado +
venta posterior · F6 restauración en `lab_respaldo_restaurada` (template0, `--exit-on-error --no-owner`) y validación ·
F7 recuperación selectiva (CSV, tabla de paso, anti-join, `OVERRIDING SYSTEM VALUE`, COMMIT solo si todo coincide, si no ROLLBACK) ·
F8 verificación final · F9 RTO/RPO · F10 análisis · F11 bitácora e informe post-incidente · F12 entregables y cierre.

## Seguridad
Sin credenciales en el repositorio (`.env` ignorado; `~/.pgpass` solo dentro del contenedor). Sin respaldos binarios
publicados. Datos 100 % sintéticos.
