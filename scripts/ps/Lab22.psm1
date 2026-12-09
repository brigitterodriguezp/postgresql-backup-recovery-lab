# Lab22.psm1 — utilidades de consola, ejecución en el contenedor y validaciones
$script:Container = 'lab22-pg'
$script:Results = [System.Collections.Generic.List[object]]::new()
$script:StageWatch = $null
$script:StageName = $null

function Write-Stage {
    param([string]$Id, [string]$Title)
    Complete-Stage
    $script:StageName = "$Id $Title"
    $script:StageWatch = [Diagnostics.Stopwatch]::StartNew()
    Write-Host ''
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    Write-Host (" [{0}] {1}  ({2})" -f $Id, $Title, (Get-Date -Format 'HH:mm:ss')) -ForegroundColor Cyan
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
}

function Complete-Stage {
    if ($script:StageWatch) {
        $s = $script:StageWatch.Elapsed.TotalSeconds
        Write-Host (" -> {0} completada en {1:N2} s" -f $script:StageName, $s) -ForegroundColor DarkGray
        $script:Results.Add([pscustomobject]@{ Etapa = $script:StageName; Segundos = [math]::Round($s, 2); Estado = 'PASS' })
        $script:StageWatch = $null
    }
}

function Write-Cmd { param([string]$Text) Write-Host "  `$ $Text" -ForegroundColor Yellow }

function Assert-Lab {
    param([bool]$Condition, [string]$Message)
    if ($Condition) { Write-Host "  [PASS] $Message" -ForegroundColor Green }
    else {
        Write-Host "  [FAIL] $Message" -ForegroundColor Red
        if ($script:StageName) { $script:Results.Add([pscustomobject]@{ Etapa = $script:StageName; Segundos = 0; Estado = 'FAIL' }); $script:StageWatch = $null }
        throw "Validación crítica fallida: $Message"
    }
}

# Ejecuta bash dentro del contenedor en /lab22 mostrando la salida en consola
function Invoke-Lab {
    param([string]$Command, [hashtable]$Env = @{}, [switch]$AllowFail)
    $envArgs = foreach ($k in $Env.Keys) { '-e'; "$k=$($Env[$k])" }
    docker exec -w /lab22 @envArgs $script:Container bash -c $Command | Out-Host
    $rc = $LASTEXITCODE
    if ($rc -ne 0 -and -not $AllowFail) { throw "Comando falló (código $rc): $Command" }
    return $rc
}

# Devuelve la salida (texto) de un comando bash dentro del contenedor
function Get-LabOutput {
    param([string]$Command, [hashtable]$Env = @{})
    $envArgs = foreach ($k in $Env.Keys) { '-e'; "$k=$($Env[$k])" }
    $out = docker exec -w /lab22 @envArgs $script:Container bash -c $Command
    if ($LASTEXITCODE -ne 0) { throw "Comando falló (código $LASTEXITCODE): $Command" }
    return $out
}

# Consulta escalar o filas (-At, separador |)
function Get-LabValue {
    param([string]$Sql, [string]$Db = 'lab_respaldo')
    $out = docker exec $script:Container psql -X -At -F '|' -v ON_ERROR_STOP=1 -d $Db -c $Sql
    if ($LASTEXITCODE -ne 0) { throw "Consulta falló en ${Db}: $Sql" }
    return $out
}

function Add-Bitacora {
    param([string]$Text)
    docker exec -w /lab22 -e "BTXT=$Text" $script:Container bash -c 'source ./lib.sh; bitacora "$BTXT"'
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo escribir en la bitácora' }
    Write-Host "  [bitácora] $Text" -ForegroundColor DarkMagenta
}

function Wait-Captura {
    param([int]$N, [string]$Desc, [switch]$NoPause)
    Write-Host ''
    Write-Host ("  >>> PUNTO DE CONTROL - CAPTURA {0}: {1}" -f $N, $Desc) -ForegroundColor Black -BackgroundColor Yellow
    if (-not $NoPause) { [void](Read-Host '  Tome la captura y presione Enter para continuar') }
}

function Read-Meta {
    param([string]$Path)
    $h = @{}
    foreach ($l in Get-Content $Path -Encoding utf8) {
        if ($l -match '^\s*([^=]+?)=\s*(.*)$') { $h[$Matches[1].Trim()] = $Matches[2].Trim() }
    }
    return $h
}

function Read-Estado {
    param([string]$Path)
    Get-Content $Path -Encoding utf8 | Where-Object { $_ } | ForEach-Object {
        $f = $_ -split '\|'
        [pscustomobject]@{ Id = [int]$f[0]; Nombre = $f[1]; Ventas = [int]$f[2]; Total = [decimal]$f[3]; Huella = $f[4] }
    }
}

function Show-Summary {
    Complete-Stage
    Write-Host ''
    Write-Host ' RESUMEN DE ETAPAS' -ForegroundColor Cyan
    $script:Results | Format-Table -AutoSize | Out-String | Write-Host
}

Export-ModuleMember -Function *

