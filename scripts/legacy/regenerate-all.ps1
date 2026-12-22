<#
.SYNOPSIS
    One command after any DDL change: redeploy -> test -> rebuild mapping -> regenerate all generated documents.

.DESCRIPTION
    1. scripts/deploy-all.ps1 -Recreate   (skipped with -NoDeploy; DEV databases only - drops and recreates them)
    2. structure checks + smoke tests      (scripts/run-tests.ps1 -SkipMapping)
    3. scripts/build-mapping.ps1           (fails on unknown columns / attributes)
    4. tests/validate_mapping.ps1
    5. scripts/generate-docs.ps1           (logical sections, DBML, physical ERDs, dictionary, coverage, traceability)
    Stops at the first failing step.

.EXAMPLE
    ./scripts/regenerate-all.ps1                 # uses .env
.EXAMPLE
    ./scripts/regenerate-all.ps1 -Port 55432 -PsqlPath C:\pg\bin\psql.exe
#>
param([string]$DbHost, [string]$Port, [string]$User, [string]$PsqlPath, [switch]$NoDeploy)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"
$conn = @{}
if ($DbHost)   { $conn.DbHost = $DbHost }
if ($Port)     { $conn.Port = $Port }
if ($User)     { $conn.User = $User }
if ($PsqlPath) { $conn.PsqlPath = $PsqlPath }

function Invoke-Step([string]$Name, [scriptblock]$Block) {
    Write-Host "`n### $Name" -ForegroundColor Cyan
    $global:LASTEXITCODE = 0
    & $Block
    if ($LASTEXITCODE -ne 0) { throw "Step failed: $Name (exit code $LASTEXITCODE)" }
}

if (-not $NoDeploy) { Invoke-Step 'Deploy all databases' { & "$PSScriptRoot\deploy-all.ps1" @conn -Recreate } }
Invoke-Step 'Structure checks and smoke tests' { & "$PSScriptRoot\run-tests.ps1" @conn -SkipMapping }
Invoke-Step 'Build MVM -> OLTP mapping'        { & "$PSScriptRoot\build-mapping.ps1" @conn }
Invoke-Step 'Validate mapping'                 { & "$PSScriptRoot\validate_mapping.ps1" @conn }
Invoke-Step 'Generate documents'               { & "$PSScriptRoot\generate-docs.ps1" @conn }
Write-Host "`nAll generated artefacts are up to date." -ForegroundColor Green
