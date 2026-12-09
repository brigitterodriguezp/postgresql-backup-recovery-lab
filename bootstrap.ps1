#Requires -Version 7
<#
.SYNOPSIS
  Laboratorio 2.2 (ESPE) - Respaldo, restauración y recuperación selectiva en PostgreSQL.
  Punto de entrada único: levanta el contenedor propio, ejecuta las 12 fases, valida y genera evidencias.
.PARAMETER NoPause  No se detiene en los 6 puntos de control de captura.
.PARAMETER Reset    Elimina SOLO las bases lab_respaldo y lab_respaldo_restaurada del contenedor lab22-pg
                    y la carpeta work/ para repetir la práctica. Sin -Reset nunca se destruye nada.
#>
[CmdletBinding()]
param([switch]$NoPause, [switch]$Reset)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8
Set-Location $PSScriptRoot
Import-Module "$PSScriptRoot/scripts/ps/Lab22.psm1" -Force
. "$PSScriptRoot/scripts/ps/Informe.ps1"

$Root = $PSScriptRoot
$Work = Join-Path $Root 'work'
$Evid = Join-Path $Root 'evidence'
$Docs = Join-Path $Root 'docs'
$Total = [Diagnostics.Stopwatch]::StartNew()
$Container = 'lab22-pg'
$Psql = 'psql -X -v ON_ERROR_STOP=1'

try {
    # ------------------------------------------------------------------ F0
    Write-Stage 'F0' 'Prerrequisitos, configuración y contenedor'
    foreach ($t in 'docker', 'git') { Assert-Lab ([bool](Get-Command $t -ErrorAction SilentlyContinue)) "$t disponible" }
    docker info --format '{{.ServerVersion}}' *> $null
    Assert-Lab ($LASTEXITCODE -eq 0) 'Docker Engine en ejecución'

    if (-not (Test-Path "$Root/.env")) {
        $pw = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 24 | ForEach-Object { [char]$_ })
        (Get-Content "$Root/.env.example") -replace '^POSTGRES_PASSWORD=.*', "POSTGRES_PASSWORD=$pw" |
            Set-Content "$Root/.env" -Encoding utf8NoBOM
        Write-Host '  .env creado desde .env.example (contraseña aleatoria local, no versionada)'
    }
    $cfg = Read-Meta "$Root/.env"
    foreach ($k in 'RTO_MIN', 'RPO_MIN') {
        if (-not $cfg[$k]) {
            $v = Read-Host "  Ingrese $k definido en su Recovery Plan (Tarea 2.2), en minutos"
            Assert-Lab ($v -match '^\d+(\.\d+)?$') "$k numérico"
            (Get-Content "$Root/.env") -replace "^$k=.*", "$k=$v" | Set-Content "$Root/.env" -Encoding utf8NoBOM
            $cfg[$k] = $v
        }
    }
    if (-not $cfg['LAB_ESTUDIANTE'] -or $cfg['LAB_ESTUDIANTE'] -eq 'Apellidos Nombres') {
        $cfg['LAB_ESTUDIANTE'] = Read-Host '  Apellidos y nombres del estudiante (Tabla 1)'
        (Get-Content "$Root/.env") -replace '^LAB_ESTUDIANTE=.*', "LAB_ESTUDIANTE=$($cfg['LAB_ESTUDIANTE'])" | Set-Content "$Root/.env" -Encoding utf8NoBOM
    }
    Assert-Lab $true ("RTO del plan = {0} min, RPO del plan = {1} min" -f $cfg.RTO_MIN, $cfg.RPO_MIN)

    # Contenedor: solo el propio (etiqueta del proyecto compose)
    $owner = docker inspect $Container --format '{{ index .Config.Labels "com.docker.compose.project" }}' 2>$null
    if ($LASTEXITCODE -eq 0) { Assert-Lab ($owner -eq 'lab22-backup-recovery') "El contenedor $Container pertenece a este proyecto" }
    New-Item -ItemType Directory -Force $Work, $Evid, $Docs | Out-Null
    Write-Cmd 'docker compose up -d --wait'
    docker compose up -d --wait 2>&1 | Out-Host
    Assert-Lab ($LASTEXITCODE -eq 0) 'Contenedor lab22-pg saludable (pg_isready)'

    # ~/.pgpass dentro del contenedor (la contraseña nunca va en los scripts)
    docker exec $Container bash -c 'printf "localhost:5432:*:%s:%s\n" "$POSTGRES_USER" "$POSTGRES_PASSWORD" > ~/.pgpass && chmod 600 ~/.pgpass'
    Assert-Lab ($LASTEXITCODE -eq 0) '~/.pgpass configurado (permisos 600)'

    $exists = Get-LabValue "SELECT count(*) FROM pg_database WHERE datname IN ('lab_respaldo','lab_respaldo_restaurada')" 'postgres'
    if ([int]$exists -gt 0 -or (Test-Path "$Work/bitacora.md")) {
        if (-not $Reset) {
            throw 'Ya existe una ejecución previa (bases lab_* o work/bitacora.md). No se destruye nada sin -Reset: .\bootstrap.ps1 -Reset'
        }
        Write-Host '  -Reset: se eliminan solo lab_respaldo, lab_respaldo_restaurada (en lab22-pg) y work/' -ForegroundColor Yellow
        foreach ($db in 'lab_respaldo_restaurada', 'lab_respaldo') {
            docker exec $Container psql -X -q -d postgres -c "DROP DATABASE IF EXISTS $db WITH (FORCE);" | Out-Host
        }
        Get-ChildItem $Work -Force | Remove-Item -Recurse -Force
    }
    Copy-Item "$Root/scripts/*.sql", "$Root/scripts/*.sh" $Work -Force
    Assert-Lab $true 'Scripts copiados a la carpeta de trabajo /lab22 (equivale a ~/lab22)'

    # ------------------------------------------------------------------ F1
    Write-Stage 'F1' 'Registro del estudiante y verificación del entorno'
    Write-Cmd 'psql --version; pg_dump --version; pg_restore --version'
    $vers = Get-LabOutput 'psql --version; pg_dump --version; pg_restore --version'
    $vers | Out-Host
    $server = Get-LabValue 'SELECT version();' 'postgres'
    $serverNum = Get-LabValue "SELECT current_setting('server_version_num')::int / 10000" 'postgres'
    Write-Host "  Servidor: $server"
    $majors = $vers | ForEach-Object { if ($_ -match '\) (\d+)\.') { $Matches[1] } }
    Assert-Lab (($majors | Select-Object -Unique).Count -eq 1 -and $majors[0] -eq $serverNum) "psql, pg_dump, pg_restore y servidor con la misma versión mayor ($serverNum)"
    $inicio = Get-LabValue "SELECT now() AS inicio, current_setting('TimeZone') AS zona_horaria;" 'postgres'
    $fechaInicio = Get-LabOutput "date '+%Y-%m-%d %H:%M:%S %Z'"
    Write-Host "  Inicio: $inicio | date: $fechaInicio"
    Invoke-Lab @"
printf '# Bitácora de operaciones – Laboratorio 2.2\n' > bitacora.md
printf 'Responsable: %s | Entorno: lab22-pg (Docker) localhost:5432 | PostgreSQL %s\n\n' "`$EST" "`$(psql -XAt -d postgres -c 'SHOW server_version')" >> bitacora.md
"@ -Env @{ EST = $cfg.LAB_ESTUDIANTE }
    Add-Bitacora 'F1 | Inicio de la práctica, carpeta de trabajo ~/lab22 (/lab22 en el contenedor) | zona horaria America/Guayaquil | Tabla 1'
    Add-Bitacora "F1 | Verificación de versiones (psql, pg_dump, pg_restore) | misma versión mayor $serverNum en los tres y en el servidor | Tabla 1"
    Add-Bitacora ("F1 | RTO y RPO del plan anotados | RTO = {0} min, RPO = {1} min (Task_2_2 Recovery Plan) | Tabla 1" -f $cfg.RTO_MIN, $cfg.RPO_MIN)
    @{ inicio = $fechaInicio; server = $server; versiones = ($vers -join ' / ') } | ConvertTo-Json | Set-Content "$Work/entorno.json" -Encoding utf8NoBOM

    # ------------------------------------------------------------------ F2
    Write-Stage 'F2' 'Preparación de lab_respaldo con datos sintéticos (setseed 0.22)'
    Write-Cmd "psql -d postgres -f 00_preparacion.sql"
    Invoke-Lab "$Psql -d postgres -f 00_preparacion.sql" | Out-Null
    $c = (Get-LabValue 'SELECT (SELECT count(*) FROM sucursales),(SELECT count(*) FROM productos),(SELECT count(*) FROM inventario),(SELECT count(*) FROM ventas)') -split '\|'
    Assert-Lab ($c[0] -eq '3' -and $c[1] -eq '50' -and $c[2] -eq '150' -and $c[3] -eq '3000') "Conteos 3/50/150/3000 (observado: $($c -join '/'))"
    $gen = Get-LabValue "SELECT attidentity::text || '/' || (SELECT attgenerated::text FROM pg_attribute WHERE attrelid='ventas'::regclass AND attname='total') FROM pg_attribute WHERE attrelid='ventas'::regclass AND attname='venta_id'"
    Assert-Lab ($gen -eq 'a/s') 'venta_id GENERATED ALWAYS AS IDENTITY y total columna generada STORED'
    Add-Bitacora "F2 | psql -f 00_preparacion.sql (setseed 0.22) | 3 sucursales, 50 productos, 150 inventario, 3000 ventas | conteo final"

    # ------------------------------------------------------------------ F3
    Write-Stage 'F3' 'Línea base (consulta crítica, huellas md5 e ids afectados)'
    Write-Cmd 'psql -d lab_respaldo -f 02_linea_base.sql'
    Invoke-Lab "$Psql -d lab_respaldo -f 02_linea_base.sql" | Out-Null
    Invoke-Lab "$Psql -At -F '|' -d lab_respaldo -f 01_consulta_critica.sql > estado_linea_base.psv" | Out-Null
    $afect = (Get-LabValue "SELECT count(*)||'|'||min(venta_id)||'|'||max(venta_id)||'|'||sum(total)||'|'||now() FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20'") -split '\|'
    $csvRows = (Get-Content "$Work/ids_afectados.csv").Count - 1
    Assert-Lab ($csvRows -eq [int]$afect[0] -and $csvRows -gt 0) "ids_afectados.csv con $csvRows ids = filas a borrar ($($afect[0]))"
    "filas=$($afect[0])`nprimer_id=$($afect[1])`nultimo_id=$($afect[2])`ntotal=$($afect[3])`nmomento=$((Get-Content "$Work/linea_base.txt" | Select-String '^\s*\d{4}-\d\d-\d\d' | Select-Object -First 1).Line.Split('|')[0].Trim())" |
        Set-Content "$Work/linea_base.meta" -Encoding utf8NoBOM
    Add-Bitacora "F3 | psql -f 02_linea_base.sql | $($afect[0]) filas seleccionadas (ids $($afect[1])-$($afect[2]), total $($afect[3])) | linea_base.txt, ids_afectados.csv, Captura 1"
    Wait-Captura 1 'salida de 02_linea_base.sql' -NoPause:$NoPause

    # ------------------------------------------------------------------ F4
    Write-Stage 'F4' 'Respaldo lógico pg_dump -Fc + sha256 + pg_restore --list'
    Write-Cmd 'bash respaldo.sh'
    Invoke-Lab 'bash respaldo.sh' | Out-Null
    $rm = Read-Meta "$Work/respaldo.meta"
    Assert-Lab ($rm.codigo -eq '0') 'pg_dump terminó con código 0'
    $cat = Get-Content "$Work/catalogo.txt"
    $td = $cat | Where-Object { $_ -match 'TABLE DATA public (sucursales|productos|inventario|ventas) ' }
    Assert-Lab ($td.Count -eq 4) 'catalogo.txt: TABLE DATA de las 4 tablas'
    Assert-Lab ((@($cat | Where-Object { $_ -match 'FK CONSTRAINT' })).Count -eq 4) 'catalogo.txt: 4 FK CONSTRAINT (inventario x2, ventas x2)'
    Assert-Lab ([bool]($cat | Where-Object { $_ -match 'SEQUENCE public ventas_venta_id_seq' })) 'catalogo.txt: secuencia ventas_venta_id_seq'
    Assert-Lab ((Get-Content "$Work/lab_respaldo.dump.sha256") -match '^[0-9a-f]{64}  lab_respaldo.dump$') 'Suma SHA-256 generada'
    Wait-Captura 2 'duración del respaldo y pg_restore --list filtrado con grep' -NoPause:$NoPause

    # ------------------------------------------------------------------ F5
    Write-Stage 'F5' 'Simulación del incidente (DELETE + COMMIT) y venta posterior'
    $conn = Get-LabValue 'SELECT current_database()'
    Assert-Lab ($conn -eq 'lab_respaldo') "Conectado a lab_respaldo antes del DELETE (\conninfo)"
    Write-Cmd 'psql -d lab_respaldo -f 03_incidente.sql'
    Invoke-Lab "$Psql -d lab_respaldo -f 03_incidente.sql" | Out-Null
    $inc = Read-Meta "$Work/incidente.meta"
    $vp = [long]$inc.venta_posterior
    Invoke-Lab "$Psql -At -F '|' -d lab_respaldo -f 01_consulta_critica.sql > estado_incidente.psv" | Out-Null
    $base = Read-Estado "$Work/estado_linea_base.psv"; $post = Read-Estado "$Work/estado_incidente.psv"
    Assert-Lab ($post[1].Ventas -eq $base[1].Ventas - [int]$afect[0]) "Sucursal 2: $($base[1].Ventas) -> $($post[1].Ventas) ventas (-$($afect[0]))"
    Assert-Lab ($post[0].Ventas -eq $base[0].Ventas + 1 -and $post[0].Huella -ne $base[0].Huella) "Sucursal 1 con una venta más (venta posterior $vp)"
    Assert-Lab ($post[2].Huella -eq $base[2].Huella) 'Sucursal 3 sin cambios'
    Add-Bitacora "F5 | \conninfo = lab_respaldo; DELETE ventas sucursal 2 desde 2026-11-20 + COMMIT (hora $($inc.hora_incidente)) | $($afect[0]) filas eliminadas | despues_incidente.txt, Captura 3"
    Add-Bitacora "F5 | Operación continúa: INSERT venta Sucursal Norte | venta_id = $vp | despues_incidente.txt"
    Add-Bitacora "F5 | Detección: consulta crítica muestra S2 con $($post[1].Ventas) ventas (línea base $($base[1].Ventas)) y huella distinta | despues_incidente.txt, B2"
    Add-Bitacora 'F5 | Decisión: restaurar en base aislada lab_respaldo_restaurada y reincorporar solo las filas borradas; NO restaurar sobre lab_respaldo | se perdería la venta posterior registrada tras el respaldo | B2'
    Wait-Captura 3 'DELETE confirmado, venta posterior y consulta crítica después del incidente' -NoPause:$NoPause

    # ------------------------------------------------------------------ F6
    Write-Stage 'F6' 'Restauración aislada (template0, --exit-on-error, --no-owner) y validación'
    Write-Cmd "bash restauracion.sh $vp"
    Invoke-Lab "bash restauracion.sh $vp" | Out-Null
    $rr = Read-Meta "$Work/restauracion.meta"
    Assert-Lab ($rr.codigo -eq '0') 'pg_restore --exit-on-error terminó con código 0'
    $tpl = Get-LabValue "SELECT datname FROM pg_database WHERE datname='lab_respaldo_restaurada'" 'postgres'
    Assert-Lab ($tpl -eq 'lab_respaldo_restaurada') 'Base aislada lab_respaldo_restaurada creada (createdb -T template0)'
    Invoke-Lab "$Psql -At -F '|' -d lab_respaldo_restaurada -f 01_consulta_critica.sql > estado_copia.psv" | Out-Null
    $copia = Read-Estado "$Work/estado_copia.psv"
    $okHuellas = $true; for ($i = 0; $i -lt 3; $i++) { if ($copia[$i].Huella -ne $base[$i].Huella -or $copia[$i].Ventas -ne $base[$i].Ventas -or $copia[$i].Total -ne $base[$i].Total) { $okHuellas = $false } }
    Assert-Lab $okHuellas 'Copia: conteos, totales y las 3 huellas idénticos a la línea base'
    $cc = (Get-LabValue 'SELECT (SELECT count(*) FROM sucursales),(SELECT count(*) FROM productos),(SELECT count(*) FROM inventario),(SELECT count(*) FROM ventas)' 'lab_respaldo_restaurada') -split '\|'
    Assert-Lab (($cc -join '/') -eq '3/50/150/3000') "Copia: conteos por tabla 3/50/150/3000"
    $qCons = "SELECT conrelid::regclass, contype, count(*), bool_and(convalidated) FROM pg_constraint WHERE connamespace = 'public'::regnamespace GROUP BY 1, 2 ORDER BY 1, 2"
    $consA = Get-LabValue $qCons 'lab_respaldo' | Sort-Object; $consB = Get-LabValue $qCons 'lab_respaldo_restaurada' | Sort-Object
    $consA | Set-Content "$Work/restricciones_lab_respaldo.psv" -Encoding utf8NoBOM
    $consB | Set-Content "$Work/restricciones_copia.psv" -Encoding utf8NoBOM
    Assert-Lab ((($consA -join ';') -eq ($consB -join ';')) -and -not ($consB -match '\|f$')) "Restricciones por tabla y tipo iguales en ambas bases y validadas ($($consB.Count) grupos)"
    $huer = Get-LabValue 'SELECT count(*) FROM ventas v WHERE NOT EXISTS (SELECT 1 FROM sucursales s WHERE s.sucursal_id=v.sucursal_id) OR NOT EXISTS (SELECT 1 FROM productos p WHERE p.producto_id=v.producto_id)' 'lab_respaldo_restaurada'
    Assert-Lab ($huer -eq '0') 'Copia: 0 ventas huérfanas'
    $recup = Get-LabValue "SELECT count(*) FROM ventas WHERE sucursal_id = 2 AND vendido_en >= '2026-11-20'" 'lab_respaldo_restaurada'
    Assert-Lab ($recup -eq $afect[0]) "Copia: filas_recuperables = $recup = filas eliminadas"
    $vpc = Get-LabValue "SELECT count(*) FROM ventas WHERE venta_id = $vp" 'lab_respaldo_restaurada'
    Assert-Lab ($vpc -eq '0') 'Copia: venta posterior ausente (evidencia del RPO)'
    $seq = Get-LabValue "SELECT pg_get_serial_sequence('ventas','venta_id') || '|' || max(venta_id) FROM ventas" 'lab_respaldo_restaurada'
    Assert-Lab ($seq -like 'public.ventas_venta_id_seq|*') "Copia: secuencia de identidad presente ($seq)"
    $maxCopia = [long]($seq -split '\|')[1]
    "huerfanas=$huer`nrecuperables=$recup`nvp_en_copia=$vpc`nmax_venta_id=$maxCopia`nconteos=$($cc -join '/')" | Set-Content "$Work/copia.meta" -Encoding utf8NoBOM
    Add-Bitacora "F6 | Comparación con línea base y restricciones de lab_respaldo | huellas idénticas, restricciones iguales, 0 huérfanas, venta posterior en copia = 0 | validacion.txt, B3"
    Add-Bitacora 'F6 | Veredicto: la copia es utilizable para la recuperación selectiva | evidencia medible en validacion.txt | B3'
    Wait-Captura 4 'restauración (código de salida y duración) y salida de 04_validacion.sql' -NoPause:$NoPause

    # ------------------------------------------------------------------ F7
    Write-Stage 'F7' 'Recuperación selectiva (CSV, tabla de paso, anti-join, OVERRIDING SYSTEM VALUE)'
    Write-Cmd 'psql -d lab_respaldo_restaurada -f exportar_copia.sql'
    Invoke-Lab "source ./lib.sh; medir exportacion $Psql -d lab_respaldo_restaurada -f exportar_copia.sql" | Out-Null
    $expRows = (Get-Content "$Work/ventas_restauradas.csv").Count - 1
    Assert-Lab ($expRows -eq [int]$afect[0]) "ventas_restauradas.csv exportado desde la copia: $expRows filas"
    Add-Bitacora "F7 | Exportación desde lab_respaldo_restaurada a ventas_restauradas.csv | $expRows filas (= ids_afectados.csv) | ventas_restauradas.csv"
    Write-Cmd "psql -d lab_respaldo -v venta_posterior=$vp -v huella_s2_base=<md5 S2> -f 05_recuperacion.sql"
    Invoke-Lab "source ./lib.sh; set -o pipefail; medir recuperacion $Psql -d lab_respaldo -v venta_posterior=$vp -v huella_s2_base=$($base[1].Huella) -f 05_recuperacion.sql 2>&1 | tee recuperacion.txt" | Out-Null
    $rec = Get-Content "$Work/recuperacion.txt" -Encoding utf8
    $ins = ($rec | Select-String 'filas insertadas \(INSERT 0 n\) = (\d+)').Matches[0].Groups[1].Value
    Assert-Lab (($rec -match 'DECISIÓN: COMMIT').Count -eq 1) 'Validaciones previas OK -> COMMIT (ante inconsistencia el script ejecuta ROLLBACK)'
    Assert-Lab ($ins -eq $afect[0]) "Filas reincorporadas: INSERT 0 $ins"
    $g = { param($k) ($rec | Select-String "$k = (\d+)").Matches[0].Groups[1].Value }
    "faltantes=$(& $g 'faltantes')`ndiferencias=$(& $g 'diferencias_con_linea_base')`nduplicados=$(& $g 'duplicados')`ninsertadas=$ins`nrecuperadas=$(& $g 'ventas_sucursal_2_recuperadas')`nvp_presente=$(& $g 'venta_posterior_presente')`nfin=$((Get-Content "$Work/tiempos.csv" | Select-String '^recuperacion;').Line.Split(';')[2])" |
        Set-Content "$Work/recuperacion.meta" -Encoding utf8NoBOM
    $rcm = Read-Meta "$Work/recuperacion.meta"
    Add-Bitacora "F7 | 05_recuperacion.sql: faltantes=$($rcm.faltantes), diferencias=$($rcm.diferencias), duplicados=$($rcm.duplicados), INSERT 0 $ins, venta posterior presente=$($rcm.vp_presente) | COMMIT | recuperacion.txt, B4, Captura 5"
    Wait-Captura 5 'salida de 05_recuperacion.sql hasta el COMMIT' -NoPause:$NoPause

    # ------------------------------------------------------------------ F8
    Write-Stage 'F8' 'Verificación final y comparación antes/después'
    Write-Cmd "psql -d lab_respaldo -v venta_posterior=$vp -f 06_verificacion_final.sql"
    Invoke-Lab "source ./lib.sh; medir verificacion_final $Psql -d lab_respaldo -v venta_posterior=$vp -f 06_verificacion_final.sql" | Out-Null
    Invoke-Lab "$Psql -At -F '|' -d lab_respaldo -f 01_consulta_critica.sql > estado_final.psv" | Out-Null
    $fin = Read-Estado "$Work/estado_final.psv"
    Assert-Lab ($fin[1].Huella -eq $base[1].Huella -and $fin[1].Ventas -eq $base[1].Ventas) 'Sucursal 2: huella y conteo = línea base'
    Assert-Lab ($fin[2].Huella -eq $base[2].Huella) 'Sucursal 3: huella = línea base'
    Assert-Lab ($fin[0].Ventas -eq $base[0].Ventas + 1 -and $fin[0].Huella -ne $base[0].Huella) 'Sucursal 1: una venta más (venta posterior conservada)'
    $vpf = Get-LabValue "SELECT count(*) FROM ventas WHERE venta_id = $vp"
    Assert-Lab ($vpf -eq '1') "Venta posterior $vp presente"
    $huerF = Get-LabValue 'SELECT count(*) FROM ventas v WHERE NOT EXISTS (SELECT 1 FROM sucursales s WHERE s.sucursal_id=v.sucursal_id) OR NOT EXISTS (SELECT 1 FROM productos p WHERE p.producto_id=v.producto_id)'
    Assert-Lab ($huerF -eq '0') '0 ventas huérfanas'
    $dup = Get-LabValue 'SELECT count(*) - count(DISTINCT venta_id) FROM ventas'
    Assert-Lab ($dup -eq '0') 'Sin venta_id duplicados'
    $consF = Get-LabValue $qCons 'lab_respaldo' | Sort-Object
    Assert-Lab ((($consF -join ';') -eq ($consA -join ';'))) 'Restricciones intactas tras la recuperación'
    $vf = Get-LabValue "SELECT count(*) FROM ventas WHERE venta_id > $maxCopia"
    Assert-Lab ($vf -eq '1') "Ventas confirmadas después del respaldo (no incluidas en la copia): $vf"
    "huerfanas=$huerF`nvp_presente=$vpf`nposteriores=$vf" | Set-Content "$Work/final.meta" -Encoding utf8NoBOM
    Add-Bitacora "F8 | Verificación final | huellas S2 y S3 = línea base, S1 +1 venta, venta posterior presente, 0 huérfanas | despues_recuperacion.txt, Captura 6"
    Wait-Captura 6 'salida de 06_verificacion_final.sql' -NoPause:$NoPause

    # ------------------------------------------------------------------ F9
    Write-Stage 'F9' 'Evaluación del RTO y el RPO'
    $tiempos = @{}; foreach ($l in Get-Content "$Work/tiempos.csv") { $p = $l -split ';'; $tiempos[$p[0]] = $p }
    $rtoS = [double]$tiempos['verificacion_final'][5] - [double]$inc.epoch_incidente
    $rpoS = [double]$inc.epoch_incidente - [double]$tiempos['respaldo'][4]
    $rtoOk = ($rtoS / 60) -le [double]$cfg.RTO_MIN
    Write-Host ("  Tiempo total de recuperación medido: {0:N1} s ({1:N2} min) frente a RTO {2} min" -f $rtoS, ($rtoS / 60), $cfg.RTO_MIN)
    Write-Host ("  Intervalo respaldo -> incidente: {0:N1} s; punto de recuperación = inicio de pg_dump {1}" -f $rpoS, $tiempos['respaldo'][1])
    Assert-Lab $rtoOk 'RTO medido dentro del objetivo del plan'
    "rto_s=$rtoS`nrpo_s=$rpoS" | Set-Content "$Work/evaluacion.meta" -Encoding utf8NoBOM
    Add-Bitacora ("F9 | Evaluación | tiempo total = {0:N2} min frente a un RTO de {1} min; punto de recuperación = inicio pg_dump {2} ({3:N1} s antes del incidente) frente a RPO {4} min | Tabla 5" -f ($rtoS / 60), $cfg.RTO_MIN, $tiempos['respaldo'][1], $rpoS, $cfg.RPO_MIN)

    # ------------------------------------------------------------------ F10-F11
    Write-Stage 'F10-11' 'Análisis, cierre de bitácora e informe post-incidente'
    Add-Bitacora 'F10 | Respuestas de análisis (7 preguntas) redactadas con la evidencia | docs/informe.md'
    Add-Bitacora ("F11 | Cierre del incidente | tiempo total = {0:N2} min frente a un RTO de {1} min | Tabla 5" -f ($rtoS / 60), $cfg.RTO_MIN)
    $fases = 'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11'
    $bit = Get-Content "$Work/bitacora.md" -Encoding utf8
    $faltan = $fases | Where-Object { -not ($bit -match "\| $_ \|") }
    Assert-Lab (-not $faltan) 'Bitácora con al menos una entrada por fase F1-F11'

    # ------------------------------------------------------------------ F12
    Write-Stage 'F12' 'Entregables, evidencias, informe y cierre'
    $files = 'linea_base.txt', 'ids_afectados.csv', 'catalogo.txt', 'pg_dump.log', 'pg_restore.log', 'despues_incidente.txt',
             'validacion.txt', 'despues_recuperacion.txt', 'lab_respaldo.dump.sha256'
    $extra = 'recuperacion.txt', 'tiempos.csv', 'estado_linea_base.psv', 'estado_incidente.psv', 'estado_copia.psv', 'estado_final.psv',
             'restricciones_lab_respaldo.psv', 'restricciones_copia.psv'
    foreach ($f in $files + $extra) { Copy-Item "$Work/$f" $Evid -Force }
    $ctx = @{ Work = $Work; Cfg = $cfg; Base = $base; Post = $post; Copia = $copia; Fin = $fin; Afect = $afect; Inc = $inc; Vp = $vp
              Tiempos = $tiempos; Rto = $rtoS; Rpo = $rpoS; ConsA = $consA; ConsB = $consB; ConsF = $consF }
    New-Informe -Ctx $ctx -OutFile "$Docs/informe.md"
    Assert-Lab (Test-Path "$Docs/informe.md") 'docs/informe.md generado (Tablas 1-6, B1-B4, análisis, informe post-incidente)'

    # Cierre de la guía: eliminar la base aislada tras guardar la evidencia, sin conexiones abiertas
    $conns = Get-LabValue "SELECT count(*) FROM pg_stat_activity WHERE datname = 'lab_respaldo_restaurada'" 'postgres'
    Assert-Lab ($conns -eq '0') 'Sin conexiones abiertas a lab_respaldo_restaurada'
    docker exec $Container psql -X -q -d postgres -c 'DROP DATABASE lab_respaldo_restaurada;' | Out-Host
    Add-Bitacora 'F12 | DROP DATABASE lab_respaldo_restaurada desde postgres (0 conexiones abiertas); sin credenciales en la carpeta de trabajo | evidencia entregada'
    Copy-Item "$Work/bitacora.md" $Evid -Force
    foreach ($f in $files + 'bitacora.md') { Assert-Lab (Test-Path "$Evid/$f") "Evidencia: $f" }
    Assert-Lab (-not (Get-ChildItem $Evid -Filter *.dump)) 'Ningún respaldo binario en evidence/'
    Show-Summary
    Write-Host ("  LABORATORIO COMPLETADO - PASS  (tiempo total {0:N1} s)" -f $Total.Elapsed.TotalSeconds) -ForegroundColor Green
}
catch {
    Show-Summary
    Write-Host "  [FAIL] $($_.Exception.Message)" -ForegroundColor Red
    try { Add-Bitacora "ERROR | Ejecución detenida: $($_.Exception.Message) | consola" } catch {}
    exit 1
}



