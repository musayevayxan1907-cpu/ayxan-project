<#
.SYNOPSIS
    Regenerates every catalogue-derived artefact from the DEPLOYED source databases and the MVM mapping.

.DESCRIPTION
    Inputs : pg_catalog of mdm_db, crm_db, cbs_db, pay_db, los_db, chn_db (schema core)
             mapping/mvm_to_oltp_mapping.csv (run scripts/build-mapping.ps1 first)
    Outputs: models/logical/<system>.md         section between <!-- BEGIN GENERATED --> / <!-- END GENERATED -->
             models/physical/<db>/<db>.dbml      DBML (whole file)
             models/physical/<db>/erd.md         physical Mermaid ERD (whole file)
             dictionary/<db>.md, dictionary/<db>.csv   column-level data dictionary incl. MVM attribute links
             README.md, mapping/README.md        coverage statistics between <!-- BEGIN COVERAGE --> / <!-- END COVERAGE -->
             every project Markdown document     traceability table between <!-- BEGIN TRACEABILITY --> / <!-- END TRACEABILITY -->
    Hand-written text outside the markers is preserved.

.EXAMPLE
    ./scripts/generate-docs.ps1 -Port 55432
#>
param(
    [string]$DbHost,
    [string]$Port,
    [string]$User,
    [string]$PsqlPath
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"
$DbHost   = Get-PgSetting $DbHost   'PGHOST'    'localhost'
$Port     = Get-PgSetting $Port     'PGPORT'    '5432'
$User     = Get-PgSetting $User     'PGUSER'    'postgres'
$PsqlPath = Get-PgSetting $PsqlPath 'PSQL_PATH' 'psql'

$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8
$sep = [char]31
# non-ASCII characters are built from code points: Windows PowerShell 5.1 reads BOM-less scripts as ANSI
$EM = [string][char]0x2014; $MID = [string][char]0x00B7; $ARROW = [string][char]0x2192

$systemOf   = @{ mdm_db = 'mdm'; crm_db = 'crm'; cbs_db = 'cbs'; pay_db = 'pay'; los_db = 'los'; chn_db = 'chn' }
$systemName = @{ mdm_db = 'Reference / MDM'; crm_db = 'CRM / KYC Onboarding'; cbs_db = 'Core Banking (CIF + deposits)'
                 pay_db = 'Payments & Cards'; los_db = 'Loan Origination & Servicing'; chn_db = 'Digital & Branch Channels' }
$standardCols = 'created_at', 'created_by', 'updated_at', 'updated_by', 'row_version', 'is_deleted', 'deleted_at', 'deleted_by'
$mappingCsv = Join-Path $RepoRoot 'mapping\mvm_to_oltp_mapping.csv'

# =====================================================================================
# helpers
# =====================================================================================
function Get-Rows {
    param([string]$Database, [string]$Sql)
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $Database, '-A', '-t', '-F', $sep, '-f', '-') $Sql
    if ($r.ExitCode -ne 0) { throw "psql failed on $Database : $($r.Output -join ' ')" }
    @($r.Output | Where-Object { $_ -ne '' } | ForEach-Object { , ($_.Split($sep)) })
}

function Get-ShortType([string]$t) {
    $t = $t -replace '^character varying', 'varchar' -replace '^character\(', 'char(' -replace '^timestamp with time zone', 'timestamptz' -replace '^time without time zone', 'time'
    return $t
}

function Get-LogicalType([string]$PhysicalType, [string]$Name, [bool]$IsKey) {
    switch -Regex ($PhysicalType) {
        '^bigint$'                  { if ($IsKey -or $Name -like '*_id') { return 'Identifier' } else { return 'Integer' } }
        '^(integer|smallint)$'      { return 'Integer' }
        '^numeric\(19,4\)$'         { return 'Amount' }
        '^numeric\(9,6\)$'          { if ($Name -match '^(latitude|longitude)$') { return 'Coordinate' } else { return 'Rate' } }
        '^numeric\(19,8\)$'         { return 'FxRate' }
        '^numeric\(5,2\)$'          { return 'Percent' }
        '^numeric'                  { return 'Decimal' }
        '^date$'                    { return 'Date' }
        '^timestamp with time zone' { return 'Timestamp' }
        '^time'                     { return 'Time' }
        '^boolean$'                 { return 'Flag' }
        '^inet$'                    { return 'IpAddress' }
        '^uuid$'                    { return 'Uuid' }
        '^character\(3\)$'          { if ($Name -match 'currency') { return 'CurrencyCode' } elseif ($Name -match 'country') { return 'CountryCode' } else { return 'Code' } }
        '^character\('              { if ($Name -match '(^|_)(fin|voen|iban|cif_no|bin|mcc|lei_code|pan_hash|bank_code)$') { return 'Identifier' } else { return 'Code' } }
        '^character varying' {
            if ($Name -match '(_code|_type|_status|_role|_method|_level|_rule|_scope|_side|_basis|_source|_reason_code|^direction|^priority|^decision|^outcome|^platform|_frequency|_stage|_bucket|_operator|^role|_convention|_pattern)$') { return 'Code' }
            if ($Name -match '(_no|_ref|_number|iban|_token|login_name|_uri|_bic|_id)$') { return 'Identifier' }
            return 'Text'
        }
        default { return 'Text' }
    }
}

function ConvertTo-Cell([string]$s) { if ($null -eq $s) { return '' }; return ($s -replace '\|', '\|' -replace "`r?`n", ' ') }
function ConvertTo-DbmlText([string]$s) { if ($null -eq $s) { return '' }; return ($s -replace '\\', '\\' -replace "'", "\'" -replace "`r?`n", ' ') }

function Get-RelLink([string]$FromFile, [string]$ToPath) {
    $fromDir = Split-Path -Parent $FromFile
    $fromUri = New-Object System.Uri(($fromDir.TrimEnd('\') + '\'))
    $toUri   = New-Object System.Uri($ToPath)
    return [System.Uri]::UnescapeDataString($fromUri.MakeRelativeUri($toUri).ToString())
}

function Set-Section([string]$File, [string]$Name, [string]$Content, [switch]$AppendIfMissing) {
    $begin = "<!-- BEGIN $Name -->"; $end = "<!-- END $Name -->"
    $text = [System.IO.File]::ReadAllText($File, $utf8)
    $block = "$begin`n$($Content.TrimEnd())`n$end"
    $pattern = '(?s)' + [regex]::Escape($begin) + '.*?' + [regex]::Escape($end)
    if ($text -match $pattern) { $text = [regex]::Replace($text, $pattern, { param($m) $block }) }
    elseif ($AppendIfMissing) { $text = $text.TrimEnd() + "`n`n" + $block + "`n" }
    else { throw "Markers $Name not found in $File" }
    [System.IO.File]::WriteAllText($File, $text, $utf8)
}

function Write-File([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

function Get-AllowedValues([string[]]$Defs) {
    $parts = @()
    foreach ($d in $Defs) {
        if ($d -match '= ANY \(') {
            $vals = [regex]::Matches($d, "'([^']*)'::") | ForEach-Object { $_.Groups[1].Value }
            if ($vals) { $parts += ('one of: ' + ($vals -join ', ')) }
        } elseif ($d -match "~\*? '([^']*)'") { $parts += "pattern ``$($Matches[1])``" }
        else { $parts += ($d -replace '^CHECK \((.*)\)$', '$1') }
    }
    return ($parts -join '; ')
}

# =====================================================================================
# catalogue queries
# =====================================================================================
$qTables = @"
SELECT c.relname, coalesce(obj_description(c.oid, 'pg_class'), ''),
       CASE WHEN c.relname LIKE 'lkp\_%' THEN 'L' ELSE 'T' END, CASE WHEN c.relkind = 'p' THEN 'Y' ELSE 'N' END,
       coalesce((SELECT string_agg(a.attname, ',' ORDER BY k.ord) FROM pg_constraint p
                 CROSS JOIN LATERAL unnest(p.conkey) WITH ORDINALITY k(attnum, ord)
                 JOIN pg_attribute a ON a.attrelid = p.conrelid AND a.attnum = k.attnum
                 WHERE p.conrelid = c.oid AND p.contype = 'p'), ''),
       coalesce(pg_get_partkeydef(c.oid), '')
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition
ORDER BY c.oid;
"@

$qColumns = @"
WITH tbl AS (SELECT c.oid, c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition)
SELECT t.relname, a.attnum, a.attname, format_type(a.atttypid, a.atttypmod),
       CASE WHEN a.attnotnull THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = t.oid AND p.contype = 'p' AND a.attnum = ANY (p.conkey)) THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint u WHERE u.conrelid = t.oid AND u.contype = 'u' AND u.conkey = ARRAY[a.attnum])
              OR EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = t.oid AND i.indisunique AND NOT i.indisprimary
                         AND i.indnatts = 1 AND i.indkey[0] = a.attnum AND i.indexprs IS NULL
                         AND (i.indpred IS NULL OR pg_get_expr(i.indpred, i.indrelid) IN ('(NOT is_deleted)', '((' || quote_ident(a.attname) || ' IS NOT NULL) AND (NOT is_deleted))'))) THEN 'Y' ELSE 'N' END,
       coalesce((SELECT string_agg(pc.relname || '.' || pa.attname, ',') FROM pg_constraint f
                 JOIN pg_class pc ON pc.oid = f.confrelid
                 JOIN pg_attribute pa ON pa.attrelid = f.confrelid AND pa.attnum = f.confkey[1]
                 WHERE f.conrelid = t.oid AND f.contype = 'f' AND f.conkey = ARRAY[a.attnum]), ''),
       coalesce(col_description(t.oid, a.attnum), ''),
       CASE WHEN a.attgenerated <> '' THEN 'Y' ELSE 'N' END,
       CASE WHEN a.attidentity <> '' THEN 'Y' ELSE 'N' END,
       coalesce((SELECT pg_get_expr(d.adbin, d.adrelid) FROM pg_attrdef d WHERE d.adrelid = t.oid AND d.adnum = a.attnum), '')
FROM tbl t JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY t.oid, a.attnum;
"@

$qFks = @"
SELECT ch.relname, pa.relname, f.conname,
       CASE WHEN bool_and(a.attnotnull) THEN 'Y' ELSE 'N' END,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = f.conrelid AND p.contype = 'p' AND p.conkey = f.conkey) THEN 'Y' ELSE 'N' END,
       string_agg(a.attname, ', ' ORDER BY a.attnum),
       (SELECT string_agg(pat.attname, ', ') FROM pg_attribute pat WHERE pat.attrelid = f.confrelid AND pat.attnum = ANY (f.confkey))
FROM pg_constraint f
JOIN pg_class ch ON ch.oid = f.conrelid
JOIN pg_class pa ON pa.oid = f.confrelid
JOIN pg_namespace n ON n.oid = ch.relnamespace
JOIN pg_attribute a ON a.attrelid = f.conrelid AND a.attnum = ANY (f.conkey)
WHERE f.contype = 'f' AND n.nspname = 'core' AND NOT ch.relispartition
GROUP BY ch.relname, pa.relname, f.conname, f.conrelid, f.conkey, f.confrelid, f.confkey, ch.oid
ORDER BY ch.oid, f.conname;
"@

$qChecks = @"
SELECT c.relname, k.conname, pg_get_constraintdef(k.oid),
       (SELECT string_agg(a.attname, ',') FROM pg_attribute a WHERE a.attrelid = k.conrelid AND a.attnum = ANY (k.conkey))
FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'core' AND k.contype = 'c' AND NOT c.relispartition
ORDER BY c.oid, k.conname;
"@

$qIndexes = @"
SELECT t.relname, i.relname, CASE WHEN x.indisunique THEN 'Y' ELSE 'N' END, pg_get_indexdef(x.indexrelid)
FROM pg_index x JOIN pg_class i ON i.oid = x.indexrelid JOIN pg_class t ON t.oid = x.indrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = 'core' AND NOT t.relispartition AND NOT x.indisprimary
ORDER BY t.oid, i.relname;
"@

# =====================================================================================
# mapping (reverse index: db.table.column -> MVM attributes)
# =====================================================================================
if (-not (Test-Path $mappingCsv)) { throw "Missing $mappingCsv - run scripts/build-mapping.ps1 first." }
$mapping = Import-Csv $mappingCsv
$mvmBySource = @{}
foreach ($m in $mapping) {
    if (-not $m.source_column) { continue }
    $k = "$($m.source_db).$($m.source_table).$($m.source_column)"
    if (-not $mvmBySource.ContainsKey($k)) { $mvmBySource[$k] = New-Object System.Collections.Generic.List[string] }
    $mvmBySource[$k].Add("$($m.mvm_domain).$($m.mvm_table).$($m.mvm_attribute) ($($m.mapping_status))")
}

# =====================================================================================
# per database
# =====================================================================================
$logicalDir  = Join-Path $RepoRoot 'models\logical'
$dictDir     = Join-Path $RepoRoot 'dictionary'
$stats = @{}

foreach ($db in $SourceDatabases) {
    $sys = $systemOf[$db]
    Write-Host "Generating $db"
    $tables  = Get-Rows $db $qTables
    $columns = Get-Rows $db $qColumns
    $fks     = Get-Rows $db $qFks
    $checks  = Get-Rows $db $qChecks
    $indexes = Get-Rows $db $qIndexes
    $lookups  = @($tables | Where-Object { $_[2] -eq 'L' })
    $entities = @($tables | Where-Object { $_[2] -eq 'T' })
    $lookupSql = ($lookups | ForEach-Object { "SELECT '$($_[0])', code, name_en, coalesce(name_az, ''), sort_order FROM core.$($_[0])" }) -join "`nUNION ALL`n"
    $lookupVals = if ($lookupSql) { Get-Rows $db ($lookupSql + "`nORDER BY 1, 5, 2;") } else { @() }
    $colsOf   = @{}; foreach ($c in $columns) { if (-not $colsOf.ContainsKey($c[0])) { $colsOf[$c[0]] = New-Object System.Collections.Generic.List[object] }; $colsOf[$c[0]].Add($c) }
    $checksOf = @{}; foreach ($k in $checks) { if (-not $checksOf.ContainsKey($k[0])) { $checksOf[$k[0]] = New-Object System.Collections.Generic.List[object] }; $checksOf[$k[0]].Add($k) }
    $physDir = Join-Path $PhysicalRoot $db

    # ---------------------------------------------------------------- logical model section
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("<!-- Generated by scripts/generate-docs.ps1 from the deployed $db catalogue. Do not edit by hand. -->")
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('## Entity-relationship diagram (logical)')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('Logical domains: Identifier, Code (value from a code list or fixed value set), Text, Amount, Rate (% p.a.), FxRate, Percent, Coordinate, Date, Timestamp, Time, Flag, Integer, Decimal, IpAddress, Uuid. Code lists (`lkp_*`) and the standard audit / soft-delete columns are omitted from the diagram.')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('```mermaid')
    [void]$sb.AppendLine('erDiagram')
    foreach ($t in $entities) {
        [void]$sb.AppendLine("    $($t[0]) {")
        foreach ($c in $colsOf[$t[0]]) {
            if ($standardCols -contains $c[2]) { continue }
            $fkT = @($c[7].Split(',') | Where-Object { $_ -and $_ -notlike 'lkp_*' })
            $lt = Get-LogicalType $c[3] $c[2] (($c[5] -eq 'Y') -or $fkT.Count -gt 0)
            $keys = @(); if ($c[5] -eq 'Y') { $keys += 'PK' }; if ($fkT.Count) { $keys += 'FK' }; if ($c[6] -eq 'Y' -and $c[5] -ne 'Y') { $keys += 'UK' }
            $ks = if ($keys.Count) { ' ' + ($keys -join ', ') } else { '' }
            [void]$sb.AppendLine("        $lt $($c[2])$ks")
        }
        [void]$sb.AppendLine('    }')
    }
    foreach ($f in $fks | Where-Object { $_[1] -notlike 'lkp_*' }) {
        $p = if ($f[3] -eq 'Y') { '||' } else { '|o' }; $ch = if ($f[4] -eq 'Y') { 'o|' } else { 'o{' }
        [void]$sb.AppendLine("    $($f[1]) $p--$ch $($f[0]) : `"$($f[5])`"")
    }
    [void]$sb.AppendLine('```')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('## Entity catalogue')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('| Entity | Definition | Feeds MVM |')
    [void]$sb.AppendLine('|---|---|---|')
    foreach ($t in $entities) {
        $comment = $t[1]; $feeds = ''
        if ($comment -match '^(.*?)\s*Feeds MVM (.+?)\.?$') { $comment = $Matches[1]; $feeds = $Matches[2] }
        if ($t[3] -eq 'Y') { $comment += ' *(range-partitioned)*' }
        [void]$sb.AppendLine("| ``$($t[0])`` | $(ConvertTo-Cell $comment) | $(ConvertTo-Cell $feeds) |")
    }
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('## Relationships')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('| Child entity | Attribute(s) | Parent entity | Cardinality | Optionality (child side) |')
    [void]$sb.AppendLine('|---|---|---|---|---|')
    foreach ($f in $fks | Where-Object { $_[1] -notlike 'lkp_*' }) {
        $card = if ($f[4] -eq 'Y') { '1 : 0..1' } else { '1 : 0..N' }
        $opt  = if ($f[3] -eq 'Y') { 'mandatory' } else { 'optional' }
        [void]$sb.AppendLine("| ``$($f[0])`` | $($f[5]) | ``$($f[1])`` | $card | $opt |")
    }
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('## Attributes')
    [void]$sb.AppendLine()
    [void]$sb.AppendLine("Every entity also carries the standard columns ``$($standardCols -join ', ')`` (see the [physical model conventions](../physical/README.md)). *Optionality*: Mandatory = NOT NULL. *Domain / allowed values* come from code lists and CHECK constraints.")
    [void]$sb.AppendLine()
    foreach ($t in $entities) {
        [void]$sb.AppendLine("### $($t[0])")
        [void]$sb.AppendLine()
        [void]$sb.AppendLine('| Attribute | Domain | Allowed values / format | Optionality | Key | References | Description |')
        [void]$sb.AppendLine('|---|---|---|---|---|---|---|')
        foreach ($c in $colsOf[$t[0]]) {
            if ($standardCols -contains $c[2]) { continue }
            $targets = @($c[7].Split(',') | Where-Object { $_ })
            $entityRefs = @($targets | Where-Object { $_ -notlike 'lkp_*' })
            $lt = Get-LogicalType $c[3] $c[2] (($c[5] -eq 'Y') -or $entityRefs.Count -gt 0)
            $keys = @(); if ($c[5] -eq 'Y') { $keys += 'PK' }; if ($c[6] -eq 'Y' -and $c[5] -ne 'Y') { $keys += 'UK' }; if ($entityRefs.Count) { $keys += 'FK' }
            $refs = ($targets | ForEach-Object { $tt = $_.Split('.')[0]; if ($tt -like 'lkp_*') { "code list ``$tt``" } else { "``$tt``" } }) -join ', '
            $colChecks = @(); if ($checksOf.ContainsKey($t[0])) { $colChecks = @($checksOf[$t[0]] | Where-Object { $_[3] -eq $c[2] } | ForEach-Object { $_[2] }) }
            $allowed = Get-AllowedValues $colChecks
            if (-not $allowed -and ($targets | Where-Object { $_ -like 'lkp_*' })) { $allowed = 'see code list' }
            $desc = $c[8]; if ($c[9] -eq 'Y') { $desc = ('*(derived)* ' + $desc).Trim() }
            $opt = if ($c[4] -eq 'Y') { 'Mandatory' } else { 'Optional' }
            [void]$sb.AppendLine("| ``$($c[2])`` | $lt | $(ConvertTo-Cell $allowed) | $opt | $($keys -join ', ') | $refs | $(ConvertTo-Cell $desc) |")
        }
        if ($checksOf.ContainsKey($t[0])) {
            $multi = @($checksOf[$t[0]] | Where-Object { $_[3] -match ',' })
            if ($multi.Count) {
                [void]$sb.AppendLine()
                [void]$sb.AppendLine('Cross-attribute business rules:')
                [void]$sb.AppendLine()
                foreach ($k in $multi) { [void]$sb.AppendLine("- ``$($k[1])``: ``$(ConvertTo-Cell $k[2])``") }
            }
        }
        [void]$sb.AppendLine()
    }
    if ($lookups.Count) {
        [void]$sb.AppendLine('## Code lists')
        [void]$sb.AppendLine()
        foreach ($l in $lookups) {
            [void]$sb.AppendLine("### $($l[0])")
            [void]$sb.AppendLine()
            [void]$sb.AppendLine(($l[1] -replace '^Lookup:\s*', ''))
            [void]$sb.AppendLine()
            [void]$sb.AppendLine('| Code | Name (EN) | Name (AZ) |')
            [void]$sb.AppendLine('|---|---|---|')
            foreach ($v in $lookupVals | Where-Object { $_[0] -eq $l[0] }) { [void]$sb.AppendLine("| ``$($v[1])`` | $(ConvertTo-Cell $v[2]) | $(ConvertTo-Cell $v[3]) |") }
            [void]$sb.AppendLine()
        }
    }
    Set-Section (Join-Path $logicalDir "$sys.md") 'GENERATED' $sb.ToString()

    # ---------------------------------------------------------------- DBML
    $d = New-Object System.Text.StringBuilder
    [void]$d.AppendLine("// $db - $($systemName[$db]) - generated by scripts/generate-docs.ps1 from the deployed catalogue. Do not edit by hand.")
    [void]$d.AppendLine("// Paste into https://dbdiagram.io or render with any DBML tool.")
    [void]$d.AppendLine("Project $db {")
    [void]$d.AppendLine("  database_type: 'PostgreSQL'")
    [void]$d.AppendLine("  Note: 'Source system: $($systemName[$db]). Schema core. Standard audit / soft-delete columns are included.'")
    [void]$d.AppendLine('}')
    [void]$d.AppendLine()
    foreach ($t in $tables) {
        [void]$d.AppendLine("Table core.$($t[0]) [note: '$(ConvertTo-DbmlText $t[1])'] {")
        $pkCols = @($t[4].Split(',') | Where-Object { $_ })
        foreach ($c in $colsOf[$t[0]]) {
            $set = @()
            if ($pkCols.Count -eq 1 -and $pkCols[0] -eq $c[2]) { $set += 'pk' }
            if ($c[10] -eq 'Y') { $set += 'increment' }
            if ($c[4] -eq 'Y' -and -not ($set -contains 'pk')) { $set += 'not null' }
            if ($c[6] -eq 'Y' -and -not ($set -contains 'pk')) { $set += 'unique' }
            if ($c[11] -and $c[10] -ne 'Y') {
                $def = $c[11]
                if ($def -match "^'(.*)'::") { $set += "default: '$($Matches[1])'" }
                elseif ($def -match '^(true|false|-?[0-9.]+)$') { $set += "default: $def" }
                else { $set += "default: ``$def``" }
            }
            if ($c[8]) { $set += "note: '$(ConvertTo-DbmlText $c[8])'" }
            $setStr = if ($set.Count) { ' [' + ($set -join ', ') + ']' } else { '' }
            [void]$d.AppendLine("  $($c[2]) $(Get-ShortType $c[3])$setStr")
        }
        $tIdx = @($indexes | Where-Object { $_[0] -eq $t[0] })
        if ($pkCols.Count -gt 1 -or $tIdx.Count) {
            [void]$d.AppendLine('  indexes {')
            if ($pkCols.Count -gt 1) { [void]$d.AppendLine("    ($($pkCols -join ', ')) [pk]") }
            foreach ($ix in $tIdx) {
                $def = $ix[3]; $where = ''
                if ($def -match '^(.*?) WHERE (.*)$') { $def = $Matches[1]; $where = $Matches[2] }
                if ($def -match 'USING \w+ \((.*)\)$') {
                    $colsTxt = $Matches[1]
                    $cols = if ($colsTxt -match '^[a-z0-9_]+(, [a-z0-9_]+)*$') { "($colsTxt)" } else { '`' + $colsTxt + '`' }
                    $opts = @("name: '$($ix[1])'"); if ($ix[2] -eq 'Y') { $opts += 'unique' }
                    if ($where) { $opts += "note: 'WHERE $(ConvertTo-DbmlText $where)'" }
                    [void]$d.AppendLine("    $cols [$($opts -join ', ')]")
                }
            }
            [void]$d.AppendLine('  }')
        }
        [void]$d.AppendLine('}')
        [void]$d.AppendLine()
    }
    foreach ($f in $fks) { [void]$d.AppendLine("Ref $($f[2]): core.$($f[0]).$($f[5]) > core.$($f[1]).$($f[6])") }
    Write-File (Join-Path $physDir "$db.dbml") $d.ToString()

    # ---------------------------------------------------------------- physical ERD (Mermaid)
    $e = New-Object System.Text.StringBuilder
    [void]$e.AppendLine("# Physical ERD $EM ``$db`` $MID $($systemName[$db])")
    [void]$e.AppendLine()
    [void]$e.AppendLine("<!-- Generated by scripts/generate-docs.ps1 from the deployed $db catalogue. Do not edit by hand. -->")
    [void]$e.AppendLine()
    [void]$e.AppendLine("PostgreSQL 18, schema ``core``. Types are PostgreSQL types written Mermaid-safe (``varchar_30`` = ``varchar(30)``, ``numeric_19_4`` = ``numeric(19,4)``). Code-list tables (``lkp_*``) are included. The 8 standard columns (``$($standardCols -join ', ')``) exist on every table and are omitted for readability. DDL: [``models/physical/$db/``](./) $MID DBML: [$db.dbml]($db.dbml) $MID Logical model: [../../logical/$sys.md](../../logical/$sys.md)")
    [void]$e.AppendLine()
    [void]$e.AppendLine('> **Not visually checked:** this diagram was validated only syntactically (no Mermaid renderer available). Open it in the VS Code Markdown preview or on GitHub to view it.')
    [void]$e.AppendLine()
    [void]$e.AppendLine('```mermaid')
    [void]$e.AppendLine('erDiagram')
    foreach ($t in $tables) {
        [void]$e.AppendLine("    $($t[0]) {")
        foreach ($c in $colsOf[$t[0]]) {
            if ($standardCols -contains $c[2]) { continue }
            $ty = (Get-ShortType $c[3]) -replace '[\(,]', '_' -replace '[\) ]', ''
            $keys = @(); if ($c[5] -eq 'Y') { $keys += 'PK' }; if ($c[7]) { $keys += 'FK' }; if ($c[6] -eq 'Y' -and $c[5] -ne 'Y') { $keys += 'UK' }
            $ks = if ($keys.Count) { ' ' + ($keys -join ', ') } else { '' }
            [void]$e.AppendLine("        $ty $($c[2])$ks")
        }
        [void]$e.AppendLine('    }')
    }
    foreach ($f in $fks) {
        $p = if ($f[3] -eq 'Y') { '||' } else { '|o' }; $ch = if ($f[4] -eq 'Y') { 'o|' } else { 'o{' }
        [void]$e.AppendLine("    $($f[1]) $p--$ch $($f[0]) : `"$($f[2])`"")
    }
    [void]$e.AppendLine('```')
    [void]$e.AppendLine()
    [void]$e.AppendLine('<!-- BEGIN TRACEABILITY -->')
    [void]$e.AppendLine('<!-- END TRACEABILITY -->')
    Write-File (Join-Path $physDir 'erd.md') $e.ToString()

    # ---------------------------------------------------------------- dictionary (CSV + MD)
    $dictRows = New-Object System.Collections.Generic.List[object]
    foreach ($t in $tables) {
        foreach ($c in $colsOf[$t[0]]) {
            $chk = @(); if ($checksOf.ContainsKey($t[0])) { $chk = @($checksOf[$t[0]] | Where-Object { ($_[3].Split(',')) -contains $c[2] } | ForEach-Object { "$($_[1]): $($_[2])" }) }
            $k = "$db.$($t[0]).$($c[2])"
            $mvm = if ($mvmBySource.ContainsKey($k)) { ($mvmBySource[$k] | Sort-Object -Unique) -join '; ' } else { '' }
            $dictRows.Add([pscustomobject][ordered]@{
                database = $db; table = $t[0]; table_kind = $(if ($t[2] -eq 'L') { 'code list' } elseif ($t[3] -eq 'Y') { 'partitioned table' } else { 'table' })
                ordinal = [int]$c[1]; column = $c[2]; data_type = (Get-ShortType $c[3]); nullable = $(if ($c[4] -eq 'Y') { 'NO' } else { 'YES' })
                default = $(if ($c[10] -eq 'Y') { 'GENERATED ALWAYS AS IDENTITY' } elseif ($c[9] -eq 'Y') { 'GENERATED (stored)' } else { $c[11] })
                primary_key = $(if ($c[5] -eq 'Y') { 'Y' } else { '' }); unique_key = $(if ($c[6] -eq 'Y') { 'Y' } else { '' })
                foreign_key = $c[7]; check_constraints = ($chk -join ' | ')
                is_standard_column = $(if ($standardCols -contains $c[2]) { 'Y' } else { '' })
                description = $c[8]; mvm_attributes = $mvm
            })
        }
    }
    $dictRows | Export-Csv -Path (Join-Path $dictDir "$db.csv") -NoTypeInformation -Encoding UTF8

    $m = New-Object System.Text.StringBuilder
    [void]$m.AppendLine("# Data dictionary $EM ``$db`` $MID $($systemName[$db])")
    [void]$m.AppendLine()
    [void]$m.AppendLine("<!-- Generated by scripts/generate-docs.ps1 from the deployed $db catalogue and mapping/mvm_to_oltp_mapping.csv. Do not edit by hand. -->")
    [void]$m.AppendLine()
    [void]$m.AppendLine("Every column of every table in schema ``core`` (incl. code lists and the standard audit / soft-delete columns). Machine-readable copy: [$db.csv]($db.csv). **MVM attributes** lists the MVM attributes fed by the column, with their mapping status (from [mapping/mvm_to_oltp_mapping.csv](../mapping/mvm_to_oltp_mapping.csv)).")
    [void]$m.AppendLine()
    $mappedCols = @($dictRows | Where-Object { $_.mvm_attributes }).Count
    [void]$m.AppendLine("Tables: **$($tables.Count)** ($($entities.Count) business + $($lookups.Count) code lists) $MID Columns: **$($dictRows.Count)** $MID Columns feeding at least one MVM attribute: **$mappedCols**")
    [void]$m.AppendLine()
    foreach ($t in $tables) {
        $kind = if ($t[2] -eq 'L') { 'code list' } elseif ($t[3] -eq 'Y') { "partitioned: $($t[5])" } else { 'table' }
        [void]$m.AppendLine("## core.$($t[0])")
        [void]$m.AppendLine()
        [void]$m.AppendLine("*$kind* $EM $(ConvertTo-Cell $t[1])")
        [void]$m.AppendLine()
        [void]$m.AppendLine('| # | Column | Type | Null | Default | Keys | Constraints | Description | MVM attributes |')
        [void]$m.AppendLine('|---|---|---|---|---|---|---|---|---|')
        foreach ($r in $dictRows | Where-Object { $_.table -eq $t[0] }) {
            $keys = @(); if ($r.primary_key) { $keys += 'PK' }; if ($r.unique_key) { $keys += 'UK' }; if ($r.foreign_key) { $keys += "FK $ARROW ``$($r.foreign_key)``" }
            $cons = ($r.check_constraints -split ' \| ' | Where-Object { $_ } | ForEach-Object { "``$_``" }) -join '<br>'
            $desc = if ($r.is_standard_column) { "*(standard)* $($r.description)" } else { $r.description }
            $mvm = ($r.mvm_attributes -split '; ' | Where-Object { $_ }) -join '<br>'
            [void]$m.AppendLine("| $($r.ordinal) | ``$($r.column)`` | ``$($r.data_type)`` | $(if ($r.nullable -eq 'YES') { 'Y' } else { '' }) | $(ConvertTo-Cell $r.default) | $(ConvertTo-Cell ($keys -join ', ')) | $(ConvertTo-Cell $cons) | $(ConvertTo-Cell $desc) | $(ConvertTo-Cell $mvm) |")
        }
        [void]$m.AppendLine()
    }
    [void]$m.AppendLine('<!-- BEGIN TRACEABILITY -->')
    [void]$m.AppendLine('<!-- END TRACEABILITY -->')
    Write-File (Join-Path $dictDir "$db.md") $m.ToString()

    $stats[$db] = @{ tables = $entities.Count; lookups = $lookups.Count; columns = $dictRows.Count; mappedCols = $mappedCols
                     mvmRows = @($mapping | Where-Object { $_.source_db -eq $db }).Count }
}

# =====================================================================================
# coverage statistics
# =====================================================================================
function Get-Reason($row) {
    if ($row.mapping_status -ne 'no_source') { return $null }
    $t = $row.transformation
    if ($t -like 'FK to out-of-scope MVM domain*') { return 'FK to an out-of-scope MVM domain' }
    if ($t -like 'Out of scope:*') { return 'Out-of-scope trade-finance table' }
    if ($t -like 'No linking key*') { return 'No linking key in the sources' }
    if ($t -match 'not applicable|US |US-specific|FATCA|FDIC|OFAC|ACH|Fedwire|UCC|escheat|Regulation|IRS|CCAR|CECL|PCI') { return 'Jurisdiction-specific (US) or not allowed (PCI)' }
    return 'Not captured in the OLTP sources'
}
$total = $mapping.Count
$cnt = @{}; foreach ($s in 'mapped', 'derived', 'no_source') { $cnt[$s] = @($mapping | Where-Object { $_.mapping_status -eq $s }).Count }
function Get-Pct([int]$n) { if ($total -eq 0) { return '0.0' }; return ('{0:N1}' -f (100.0 * $n / $total)) }
$cov = New-Object System.Text.StringBuilder
[void]$cov.AppendLine("<!-- Generated by scripts/generate-docs.ps1 from mapping/mvm_to_oltp_mapping.csv. -->")
[void]$cov.AppendLine()
[void]$cov.AppendLine("MVM source of truth: ``model.json`` (Banking v1 MVM), domains customer, account, payment, loan, channel, reference $EM **$total attributes** in **$(@($mapping | Select-Object mvm_domain, mvm_table -Unique).Count) tables**.")
[void]$cov.AppendLine()
[void]$cov.AppendLine('| Status | Attributes | Share | Meaning |')
[void]$cov.AppendLine('|---|---:|---:|---|')
[void]$cov.AppendLine("| mapped | $($cnt.mapped) | $(Get-Pct $cnt.mapped) % | taken from an OLTP column (directly or with a simple transformation / join) |")
[void]$cov.AppendLine("| derived | $($cnt.derived) | $(Get-Pct $cnt.derived) % | computed in the lakehouse (surrogate / foreign keys, aggregates, flags, constants) |")
[void]$cov.AppendLine("| no_source | $($cnt.no_source) | $(Get-Pct $cnt.no_source) % | no counterpart in the OLTP sources |")
[void]$cov.AppendLine("| **total** | **$total** | 100 % | |")
[void]$cov.AppendLine()
[void]$cov.AppendLine('By MVM domain:')
[void]$cov.AppendLine()
[void]$cov.AppendLine('| MVM domain | Tables | Attributes | mapped | derived | no_source |')
[void]$cov.AppendLine('|---|---:|---:|---:|---:|---:|')
foreach ($g in $mapping | Group-Object mvm_domain) {
    $tb = @($g.Group | Select-Object -ExpandProperty mvm_table -Unique).Count
    $mp = @($g.Group | Where-Object mapping_status -eq 'mapped').Count; $dv = @($g.Group | Where-Object mapping_status -eq 'derived').Count; $ns = @($g.Group | Where-Object mapping_status -eq 'no_source').Count
    [void]$cov.AppendLine("| $($g.Name) | $tb | $($g.Count) | $mp | $dv | $ns |")
}
[void]$cov.AppendLine()
[void]$cov.AppendLine('Why attributes are `no_source`:')
[void]$cov.AppendLine()
[void]$cov.AppendLine('| Reason | Attributes |')
[void]$cov.AppendLine('|---|---:|')
foreach ($g in $mapping | Where-Object mapping_status -eq 'no_source' | Group-Object { Get-Reason $_ } | Sort-Object Count -Descending) { [void]$cov.AppendLine("| $($g.Name) | $($g.Count) |") }
$covText = $cov.ToString()
Set-Section (Join-Path $RepoRoot 'README.md') 'COVERAGE' $covText
Set-Section (Join-Path $RepoRoot 'mapping\README.md') 'COVERAGE' $covText

# table-level lineage: MVM table -> OLTP source tables (from mapped / derived rows)
$tl = New-Object System.Text.StringBuilder
[void]$tl.AppendLine('<!-- Generated by scripts/generate-docs.ps1 from mvm_to_oltp_mapping.csv. -->')
[void]$tl.AppendLine()
[void]$tl.AppendLine('| MVM table | Attributes | mapped | derived | no_source | OLTP source tables (attributes supplied) |')
[void]$tl.AppendLine('|---|---:|---:|---:|---:|---|')
foreach ($g in $mapping | Group-Object { "$($_.mvm_domain).$($_.mvm_table)" }) {
    $mp = @($g.Group | Where-Object mapping_status -eq 'mapped').Count; $dv = @($g.Group | Where-Object mapping_status -eq 'derived').Count; $ns = @($g.Group | Where-Object mapping_status -eq 'no_source').Count
    $srcs = $g.Group | Where-Object { $_.source_table } | Group-Object { "$($_.source_db).$($_.source_table)" } | Sort-Object Count -Descending | ForEach-Object { "``$($_.Name)`` ($($_.Count))" }
    $srcText = if ($srcs) { $srcs -join ', ' } else { "$EM (out of scope)" }
    [void]$tl.AppendLine("| ``$($g.Name)`` | $($g.Count) | $mp | $dv | $ns | $srcText |")
}
Set-Section (Join-Path $RepoRoot 'mapping\README.md') 'TABLE-LINEAGE' $tl.ToString()

# =====================================================================================
# traceability footers
# =====================================================================================
$conceptual = Join-Path $RepoRoot 'models\conceptual\conceptual_model.md'
function Get-TraceTable([string]$File, [string[]]$Dbs) {
    $t = New-Object System.Text.StringBuilder
    [void]$t.AppendLine('## Traceability')
    [void]$t.AppendLine()
    [void]$t.AppendLine('<!-- Generated by scripts/generate-docs.ps1. -->')
    [void]$t.AppendLine()
    [void]$t.AppendLine('| System | Conceptual | Logical | Physical | Dictionary | Lineage |')
    [void]$t.AppendLine('|---|---|---|---|---|---|')
    foreach ($db in $Dbs) {
        $sys = $systemOf[$db]; $pd = Join-Path $PhysicalRoot $db
        $c  = "[conceptual model]($(Get-RelLink $File $conceptual))"
        $l  = "[$sys.md]($(Get-RelLink $File (Join-Path $logicalDir "$sys.md")))"
        $p  = "[DDL]($(Get-RelLink $File ($pd + '\'))) $MID [DBML]($(Get-RelLink $File (Join-Path $pd "$db.dbml"))) $MID [ERD]($(Get-RelLink $File (Join-Path $pd 'erd.md')))"
        $dd = "[$db.md]($(Get-RelLink $File (Join-Path $dictDir "$db.md"))) $MID [csv]($(Get-RelLink $File (Join-Path $dictDir "$db.csv")))"
        $li = "[mvm_to_oltp_mapping.csv]($(Get-RelLink $File $mappingCsv)) $EM $($stats[$db].mvmRows) MVM attributes sourced from ``$db``"
        [void]$t.AppendLine("| ``$db`` $($systemName[$db]) | $c | $l | $p | $dd | $li |")
    }
    [void]$t.AppendLine()
    [void]$t.AppendLine("Lineage rules and coverage: [mapping/README.md]($(Get-RelLink $File (Join-Path $RepoRoot 'mapping\README.md'))) $MID deliberate deviations from the MVM: [overrides/README.md]($(Get-RelLink $File (Join-Path $RepoRoot 'overrides\README.md'))) $MID MVM source description: [source/mvm_model.md]($(Get-RelLink $File (Join-Path $RepoRoot 'source\mvm_model.md')))")
    return $t.ToString()
}

$docFiles = New-Object System.Collections.Generic.List[object]
foreach ($db in $SourceDatabases) {
    $docFiles.Add(@{ file = (Join-Path $logicalDir "$($systemOf[$db]).md"); dbs = @($db) })
    $docFiles.Add(@{ file = (Join-Path (Join-Path $PhysicalRoot $db) 'erd.md'); dbs = @($db) })
    $docFiles.Add(@{ file = (Join-Path $dictDir "$db.md"); dbs = @($db) })
}
foreach ($rel in 'README.md', 'PROGRESS.md', 'models\conceptual\conceptual_model.md', 'models\physical\README.md', 'dictionary\glossary-az.md',
                 'mapping\README.md', 'overrides\README.md', 'source\mvm_model.md', 'source\source_systems.md') {
    $docFiles.Add(@{ file = (Join-Path $RepoRoot $rel); dbs = $SourceDatabases })
}
foreach ($d in $docFiles) {
    if (-not (Test-Path $d.file)) { Write-Warning "missing document $($d.file)"; continue }
    Set-Section $d.file 'TRACEABILITY' (Get-TraceTable $d.file $d.dbs) -AppendIfMissing
}

Write-Host ("Generated docs for {0} databases; mapping rows: {1} (mapped {2}, derived {3}, no_source {4})." -f $SourceDatabases.Count, $total, $cnt.mapped, $cnt.derived, $cnt.no_source) -ForegroundColor Green
