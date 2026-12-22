# Shared helpers, dot-sourced by the other scripts:  . "$PSScriptRoot\_common.ps1"
# - loads <repo>/.env (KEY=VALUE lines) into the process environment, without overriding variables already set
# - defines the list of source databases and their folders
# - wraps psql so that only its exit code decides success (Windows PowerShell 5.1 treats native stderr as errors)

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # scripts/legacy -> repo root

$envFile = Join-Path $RepoRoot '.env'
if (Test-Path $envFile) {
    foreach ($line in Get-Content $envFile -Encoding UTF8) {
        if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$' -and $line -notmatch '^\s*#') {
            $name = $Matches[1]; $value = $Matches[2].Trim('"', "'")
            if (-not [Environment]::GetEnvironmentVariable($name, 'Process')) {
                [Environment]::SetEnvironmentVariable($name, $value, 'Process')
            }
        }
    }
}

# Source databases in deployment order; folder = models/physical/<db>
$SourceDatabases = @('mdm_db', 'crm_db', 'cbs_db', 'pay_db', 'los_db', 'chn_db')
$PhysicalRoot    = Join-Path $RepoRoot 'models\physical'

$env:PGOPTIONS        = '-c client_min_messages=warning'   # hide NOTICEs
$env:PGCLIENTENCODING = 'UTF8'                             # files and catalogue text are UTF-8 (Azerbaijani letters)

function Get-PgSetting {
    param([string]$Value, [string]$EnvName, [string]$Default)
    if ($Value) { return $Value }
    $e = [Environment]::GetEnvironmentVariable($EnvName, 'Process')
    if ($e) { return $e }
    return $Default
}

function Invoke-PsqlRaw {
    # Runs psql with the given arguments; returns @{ ExitCode; Output }
    param([string]$PsqlPath, [string]$DbHost, [string]$Port, [string]$User, [string[]]$PsqlArgs, [string]$StdIn)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($StdIn) {
            $out = $StdIn | & $PsqlPath -h $DbHost -p $Port -U $User -X -q -v ON_ERROR_STOP=1 @PsqlArgs 2>&1
        } else {
            $out = & $PsqlPath -h $DbHost -p $Port -U $User -X -q -v ON_ERROR_STOP=1 @PsqlArgs 2>&1
        }
        return @{ ExitCode = $LASTEXITCODE; Output = @($out | ForEach-Object { "$_" }) }
    }
    finally { $ErrorActionPreference = $previous }
}
