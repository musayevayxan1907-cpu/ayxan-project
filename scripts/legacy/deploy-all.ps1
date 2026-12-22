<#
.SYNOPSIS
    Creates the six source OLTP databases (mdm_db, crm_db, cbs_db, pay_db, los_db, chn_db) and deploys their DDL.

.DESCRIPTION
    For every database folder under models/physical/ (in deployment order):
      1. 00_create_database.sql                 -> executed in the maintenance database (postgres)
      2. models/physical/common/00_conventions.sql -> executed in the new database
      3. 01_lookups.sql .. 05_cdc_publication.sql  -> executed in the new database
    psql runs with ON_ERROR_STOP, so the script stops at the first error.
    Connection defaults come from parameters, then PGHOST / PGPORT / PGUSER (also read from .env), then localhost:5432 / postgres.
    The password is taken by psql from PGPASSWORD (e.g. in .env).

.EXAMPLE
    ./scripts/deploy-all.ps1                      # uses .env
.EXAMPLE
    ./scripts/deploy-all.ps1 -Port 55432 -Recreate -Only cbs_db,los_db   # DEV ONLY: drops and recreates
#>
param(
    [string]$DbHost,
    [string]$Port,
    [string]$User,
    [string]$PsqlPath,
    [string[]]$Only = @(),
    [switch]$Recreate
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"

$DbHost   = Get-PgSetting $DbHost   'PGHOST'   'localhost'
$Port     = Get-PgSetting $Port     'PGPORT'   '5432'
$User     = Get-PgSetting $User     'PGUSER'   'postgres'
$PsqlPath = Get-PgSetting $PsqlPath 'PSQL_PATH' 'psql'
$common   = Join-Path $PhysicalRoot 'common\00_conventions.sql'

function Invoke-PsqlFile {
    param([string]$Database, [string]$File)
    Write-Host ("  -> {0,-8} {1}" -f $Database, (Resolve-Path -Relative $File))
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $Database, '-f', $File)
    $r.Output | ForEach-Object { Write-Host "     $_" }
    if ($r.ExitCode -ne 0) { throw "psql failed on $File (exit code $($r.ExitCode))" }
}

function Invoke-PsqlCommand {
    param([string]$Database, [string]$Sql)
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $Database, '-c', $Sql)
    $r.Output | ForEach-Object { Write-Host "     $_" }
    if ($r.ExitCode -ne 0) { throw "psql failed on: $Sql (exit code $($r.ExitCode))" }
}

Push-Location $RepoRoot
try {
    foreach ($db in $SourceDatabases) {
        if ($Only.Count -gt 0 -and $Only -notcontains $db) { continue }
        Write-Host "=== $db ===" -ForegroundColor Cyan
        $dir = Join-Path $PhysicalRoot $db

        if ($Recreate) { Invoke-PsqlCommand -Database 'postgres' -Sql "DROP DATABASE IF EXISTS $db WITH (FORCE);" }

        Invoke-PsqlFile -Database 'postgres' -File (Join-Path $dir '00_create_database.sql')
        Invoke-PsqlFile -Database $db        -File $common

        Get-ChildItem $dir -Filter '*.sql' |
            Where-Object { $_.Name -ne '00_create_database.sql' } |
            Sort-Object Name |
            ForEach-Object { Invoke-PsqlFile -Database $db -File $_.FullName }
    }
    Write-Host 'Deployment finished.' -ForegroundColor Green
}
finally { Pop-Location }
