<#
.SYNOPSIS
    Independent validation of mapping/mvm_to_oltp_mapping.csv against source/mvm_attributes.csv and the deployed catalogue.
    Exit code 0 = valid, 1 = problems found (listed).
#>
param([string]$DbHost, [string]$Port, [string]$User, [string]$PsqlPath)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"
$DbHost   = Get-PgSetting $DbHost   'PGHOST'    'localhost'
$Port     = Get-PgSetting $Port     'PGPORT'    '5432'
$User     = Get-PgSetting $User     'PGUSER'    'postgres'
$PsqlPath = Get-PgSetting $PsqlPath 'PSQL_PATH' 'psql'

$inv = Import-Csv (Join-Path $RepoRoot 'source\mvm_attributes.csv')
$map = Import-Csv (Join-Path $RepoRoot 'mapping\mvm_to_oltp_mapping.csv')
$problems = New-Object System.Collections.Generic.List[string]

$expected = @{}; foreach ($a in $inv) { $expected["$($a.mvm_domain).$($a.mvm_table).$($a.mvm_attribute)"] = 0 }
foreach ($m in $map) {
    $k = "$($m.mvm_domain).$($m.mvm_table).$($m.mvm_attribute)"
    if (-not $expected.ContainsKey($k)) { $problems.Add("not an MVM attribute: $k") } else { $expected[$k]++ }
    if ('mapped', 'derived', 'no_source' -notcontains $m.mapping_status) { $problems.Add("invalid status '$($m.mapping_status)' for $k") }
    if ($m.mapping_status -eq 'mapped' -and -not $m.source_column) { $problems.Add("mapped without source column: $k") }
    if ($m.mapping_status -eq 'no_source' -and $m.source_column) { $problems.Add("no_source with a source column: $k") }
    if (-not $m.transformation) { $problems.Add("empty transformation: $k") }
}
foreach ($k in $expected.Keys) { if ($expected[$k] -ne 1) { $problems.Add("MVM attribute present $($expected[$k]) times: $k") } }

$cat = @{}
foreach ($db in $SourceDatabases) {
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $db, '-A', '-t', '-F', '.', '-c',
        "SELECT c.relname, a.attname FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition AND a.attnum > 0 AND NOT a.attisdropped")
    if ($r.ExitCode -ne 0) { throw "catalogue query failed on $db" }
    foreach ($l in $r.Output) { if ($l) { $cat["$db.$l"] = $true } }
}
foreach ($m in $map | Where-Object { $_.source_column }) {
    $k = "$($m.source_db).$($m.source_table).$($m.source_column)"
    if (-not $cat.ContainsKey($k)) { $problems.Add("unknown source column $k (for $($m.mvm_table).$($m.mvm_attribute))") }
}

Write-Host ("mapping rows: {0}; MVM attributes: {1}; problems: {2}" -f $map.Count, $inv.Count, $problems.Count)
$problems | Select-Object -First 50 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
if ($problems.Count -gt 0) { exit 1 } else { Write-Host 'mapping validation PASSED' -ForegroundColor Green; exit 0 }
