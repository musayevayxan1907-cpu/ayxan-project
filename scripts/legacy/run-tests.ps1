<#
.SYNOPSIS
    Runs all tests against the deployed databases: structure checks (every DB), behavioural smoke tests (cbs, pay, los)
    and the mapping validation. Exit code 0 = all passed.
#>
param([string]$DbHost, [string]$Port, [string]$User, [string]$PsqlPath, [switch]$SkipMapping)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"
$DbHost   = Get-PgSetting $DbHost   'PGHOST'    'localhost'
$Port     = Get-PgSetting $Port     'PGPORT'    '5432'
$User     = Get-PgSetting $User     'PGUSER'    'postgres'
$PsqlPath = Get-PgSetting $PsqlPath 'PSQL_PATH' 'psql'
$tests = Join-Path $RepoRoot 'tests'
$failed = 0

foreach ($db in $SourceDatabases) {
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $db, '-A', '-t', '-F', ' | ', '-f', (Join-Path $tests '00_structure_checks.sql'))
    $bad = @($r.Output | Where-Object { $_ -match '\| f$' })
    $tables = ($r.Output | Select-Object -First 1).Split('|')[1].Trim()
    if ($r.ExitCode -ne 0 -or $bad.Count) { $failed++; Write-Host "FAIL structure $db" -ForegroundColor Red; $r.Output | ForEach-Object { Write-Host "  $_" } }
    else { Write-Host "PASS structure $db ($tables tables)" -ForegroundColor Green }
}

foreach ($t in @(@{ db = 'cbs_db'; f = 'cbs_smoke_test.sql' }, @{ db = 'pay_db'; f = 'pay_smoke_test.sql' }, @{ db = 'los_db'; f = 'los_smoke_test.sql' })) {
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $t.db, '-A', '-t', '-f', (Join-Path $tests $t.f))
    if ($r.ExitCode -ne 0 -or -not ($r.Output -match 'PASSED')) { $failed++; Write-Host "FAIL $($t.f)" -ForegroundColor Red; $r.Output | ForEach-Object { Write-Host "  $_" } }
    else { Write-Host "PASS $($t.f)" -ForegroundColor Green }
}

if (-not $SkipMapping) {
    & (Join-Path $PSScriptRoot 'validate_mapping.ps1') -DbHost $DbHost -Port $Port -User $User -PsqlPath $PsqlPath
    if ($LASTEXITCODE -ne 0) { $failed++ }
}

if ($failed) { Write-Host "$failed test group(s) FAILED" -ForegroundColor Red; exit 1 }
Write-Host 'All tests PASSED' -ForegroundColor Green
exit 0
