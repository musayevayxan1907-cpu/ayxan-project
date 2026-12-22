<#
.SYNOPSIS
    Builds mapping/mvm_to_oltp_mapping.csv from the curated specification mapping/mvm_to_oltp_mapping.spec,
    the MVM attribute inventory source/mvm_attributes.csv and the DEPLOYED source-database catalogue.

.DESCRIPTION
    Every MVM attribute of the six in-scope domains gets exactly one row with a mapping_status:
      mapped    - taken from an OLTP column (directly or with a simple transformation / join)
      derived   - computed in the lakehouse (surrogate / foreign keys, aggregates, flags, constants)
      no_source - no counterpart in the OLTP sources (reason in 'transformation')
    Rules applied when the spec has no explicit line for an attribute (in this order):
      primary key -> derived surrogate; FK -> out-of-scope domain / trade finance = no_source, otherwise resolved by
      business key (derived) or no_source when no linking key exists; audit synonyms -> mapped; source-system constants ->
      derived; same-name column in the primary / secondary source tables -> mapped; score / band / aggregate names ->
      derived; anything else -> no_source.
    The script fails (exit 1) if the spec references an unknown table / column or an attribute that is not in the MVM,
    so a DDL rename is detected immediately.

.EXAMPLE
    ./scripts/build-mapping.ps1 -Port 55432
#>
param(
    [string]$DbHost,
    [string]$Port,
    [string]$User,
    [string]$PsqlPath,
    [string]$Spec,
    [string]$Inventory,
    [string]$OutCsv,
    [string]$ReviewOut
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\_common.ps1"
$DbHost    = Get-PgSetting $DbHost   'PGHOST'    'localhost'
$Port      = Get-PgSetting $Port     'PGPORT'    '5432'
$User      = Get-PgSetting $User     'PGUSER'    'postgres'
$PsqlPath  = Get-PgSetting $PsqlPath 'PSQL_PATH' 'psql'
if (-not $Spec)      { $Spec      = Join-Path $RepoRoot 'mapping\mvm_to_oltp_mapping.spec' }
if (-not $Inventory) { $Inventory = Join-Path $RepoRoot 'source\mvm_attributes.csv' }
if (-not $OutCsv)    { $OutCsv    = Join-Path $RepoRoot 'mapping\mvm_to_oltp_mapping.csv' }
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$dbs = @{ mdm = 'mdm_db'; crm = 'crm_db'; cbs = 'cbs_db'; pay = 'pay_db'; los = 'los_db'; chn = 'chn_db' }
$inScope = 'customer', 'account', 'payment', 'loan', 'channel', 'reference'

# ---------- catalogue ----------
$cols = @{}      # "db.table" -> ordered list of columns
$pk   = @{}      # "db.table" -> pk column
$q = @"
SELECT c.relname, a.attname,
       CASE WHEN EXISTS (SELECT 1 FROM pg_constraint p WHERE p.conrelid = c.oid AND p.contype = 'p' AND p.conkey[1] = a.attnum) THEN 'Y' ELSE 'N' END
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'core' AND c.relkind IN ('r','p') AND NOT c.relispartition AND c.relname NOT LIKE 'lkp\_%'
ORDER BY c.relname, a.attnum;
"@
foreach ($db in $dbs.Values) {
    $r = Invoke-PsqlRaw $PsqlPath $DbHost $Port $User @('-d', $db, '-A', '-t', '-F', '|', '-c', $q); if ($r.ExitCode -ne 0) { throw "catalogue query failed on $db : $($r.Output -join ' ')" }; $out = $r.Output
    foreach ($l in $out) {
        $p = $l.Split('|'); $k = "$db.$($p[0])"
        if (-not $cols.ContainsKey($k)) { $cols[$k] = New-Object System.Collections.Generic.List[string] }
        $cols[$k].Add($p[1])
        if ($p[2] -eq 'Y') { $pk[$k] = $p[1] }
    }
}
function Test-Col([string]$tbl, [string]$col) { $cols.ContainsKey($tbl) -and $cols[$tbl].Contains($col) }

# ---------- spec ----------
$tables = [ordered]@{}; $cur = $null; $errors = New-Object System.Collections.Generic.List[string]
function Expand-Table([string]$t) { $p = $t.Split('.'); "$($dbs[$p[0]]).$($p[1])" }
foreach ($raw in Get-Content $Spec -Encoding UTF8) {
    $line = $raw.Trim()
    if (-not $line -or $line.StartsWith('#')) { continue }
    if ($line -match '^@(\w+\.\w+)\s*=\s*(.+)$') {
        $name = $Matches[1]; $rhs = $Matches[2]
        $cur = [ordered]@{ name = $name; oos = $null; src = @(); explicit = @{} }
        if ($rhs -match '^OUT_OF_SCOPE\s*\|\s*(.+)$') { $cur.oos = $Matches[1] }
        else { $cur.src = @($rhs.Split('+') | ForEach-Object { Expand-Table $_.Trim() }) }
        foreach ($s in $cur.src) { if (-not $cols.ContainsKey($s)) { $errors.Add("unknown source table $s in @$name") } }
        $tables[$name] = $cur; continue
    }
    if ($line -match '^([\w.]+)\s*(=|~|x)\s*(.*)$') {
        $attr = $Matches[1]; $op = $Matches[2]; $rest = $Matches[3]
        if ($attr.Contains('.')) {
            $parts = $attr.Split('.'); $cur = $tables["$($parts[0]).$($parts[1])"]; $attr = $parts[2]
            if (-not $cur) { $errors.Add("qualified line for unknown table: $line"); continue }
        }
        $ref = $rest; $note = ''
        if ($rest -match '^(.*?)\s*\|\s*(.*)$') { $ref = $Matches[1]; $note = $Matches[2] }
        $ref = $ref.Trim()
        $cur.explicit[$attr] = @{ op = $op; ref = $ref; note = $note.Trim() }
        continue
    }
    $errors.Add("unparsed line: $line")
}

function Resolve-Ref($t, [string]$ref, [string]$ctx) {
    if (-not $ref) { return $null }
    $p = $ref.Split('.')
    $search = @($t.src)
    if ($p.Count -eq 3) { $tbl = "$($dbs[$p[0]]).$($p[1])"; $col = $p[2] }
    elseif ($p.Count -eq 2) {
        $tbl = $null
        foreach ($s in $search) { if ($s.Split('.')[1] -eq $p[0]) { $tbl = $s; break } }
        if (-not $tbl) { $tbl = "$($t.src[0].Split('.')[0]).$($p[0])" }
        $col = $p[1]
    }
    else { $tbl = $t.src[0]; $col = $p[0] }
    if (-not (Test-Col $tbl $col)) { $errors.Add("$ctx -> unknown column $tbl.$col") }
    $db, $tb = $tbl.Split('.')
    return @{ db = $db; table = $tb; column = $col }
}

function Expand-Note([string]$n) {
    $n = $n -replace '\(map\)', 'value mapping (source code list -> MVM valid values)'
    return $n
}

# ---------- FK business-key candidates per MVM target table ----------
$bk = @{
 'customer.party' = 'customer_id','cif_no','*cif_no'; 'customer.individual_profile' = 'customer_id'; 'customer.corporate_profile' = 'customer_id'
 'customer.kyc_record' = 'kyc_record_id','kyc_ref'; 'customer.onboarding_case' = 'onboarding_case_id','onboarding_case_no','case_no'
 'customer.risk_rating' = 'customer_risk_rating_id'; 'customer.segment' = 'segment_id'; 'customer.account_holder' = 'account_holder_id'
 'customer.party_address' = 'customer_address_id'; 'customer.party_contact' = 'customer_contact_id'; 'customer.party_document' = 'party_document_id'
 'customer.party_identifier' = 'customer_id_document_id'; 'customer.party_relationship' = 'customer_relationship_id'
 'account.deposit_account' = 'account_id','account_no','settlement_account_no','*account_no'; 'account.holder' = 'account_holder_id'
 'account.statement' = 'statement_id'; 'account.interest_rate' = 'product_interest_rate_id'; 'account.standing_order' = 'standing_order_id','standing_order_no'
 'account.account_transaction' = 'account_transaction_id','transaction_ref'; 'account.hold' = 'account_hold_id','hold_ref'
 'account.overdraft_facility' = 'overdraft_facility_id'; 'account.direct_debit_mandate' = 'direct_debit_mandate_id','mandate_ref'
 'channel.channel' = 'channel_id','channel_code','*channel_code'; 'channel.branch' = 'branch_id','branch_code','*branch_code'
 'channel.atm' = 'atm_id','atm_code'; 'channel.digital_channel' = 'digital_application_id'; 'channel.session' = 'digital_session_id','session_ref'
 'channel.interaction' = 'interaction_id'; 'channel.atm_transaction' = 'atm_transaction_id','atm_transaction_ref'
 'loan.facility' = 'facility_id','facility_no','los_facility_no'; 'loan.credit_application' = 'credit_application_id','application_no'
 'loan.loan_account' = 'loan_account_id','loan_account_no'; 'loan.amortization_schedule' = 'repayment_schedule_id'
 'loan.drawdown' = 'disbursement_id'; 'loan.disbursement' = 'disbursement_id'; 'loan.repayment' = 'repayment_id'
 'loan.credit_review' = 'credit_review_id'; 'loan.loan_ecl_provision' = 'loan_provision_id'; 'loan.modification' = 'loan_modification_id'
 'loan.guarantee' = 'guarantee_id'; 'loan.collateral_link' = 'loan_collateral_link_id'; 'loan.covenant' = 'covenant_id'; 'loan.pricing' = 'loan_rate_history_id'
 'loan.write_off' = 'write_off_id'
 'payment.instruction' = 'payment_order_id','payment_order_ref'; 'payment.payment_transaction' = 'payment_order_id','payment_order_ref'
 'payment.beneficiary' = 'beneficiary_id'; 'payment.card' = 'card_id','card_token'; 'payment.merchant' = 'merchant_id','merchant_code'
 'payment.correspondent_bank' = 'correspondent_account_id'; 'payment.payment_channel' = 'payment_rail_id','*payment_rail_id'
 'payment.routing' = 'routing_rule_id'; 'payment.fx_transaction' = 'fx_conversion_id','deal_ref'; 'payment.payment_mandate' = 'direct_debit_mandate_id','mandate_ref'
 'payment.reconciliation' = 'reconciliation_run_id'; 'payment.status_event' = 'payment_status_event_id'; 'payment.return' = 'payment_return_id'
 'payment.clearing_record' = 'clearing_record_id'; 'payment.sanction_screening' = 'sanction_screening_result_id'; 'payment.card_transaction' = 'card_transaction_id','card_transaction_ref'
 'reference.currency' = 'currency_code','*currency_code'; 'reference.country' = 'country_code','*country_code','iso_alpha3'
 'reference.jurisdiction' = 'country_code','*country_code','iso_alpha3'; 'reference.bic_directory' = 'swift_bic','*swift_bic','bank_code','*bank_code','*_bic'
 'reference.lei_registry' = 'lei_code'; 'reference.holiday_calendar' = 'holiday_calendar_id','calendar_code'
 'reference.rate_benchmark' = 'rate_benchmark_id','benchmark_code'; 'reference.benchmark_rate_fixing' = 'benchmark_rate_fixing_id'
 'reference.exchange_rate' = 'exchange_rate_id','*currency_code'; 'reference.product_type' = 'product_type_code','*product_type_code'
 'reference.industry_code' = 'industry_code_id','industry_code'
}

function Find-Col($t, [string[]]$names) {
    # primary table first, then secondary tables; within a table the names in priority order
    foreach ($s in $t.src) {
        foreach ($n in $names) {
            if ($n.StartsWith('*')) {
                $suffix = $n.Substring(1)
                $hit = $cols[$s] | Where-Object { $_.EndsWith($suffix) } | Select-Object -First 1
                if ($hit) { return @{ tbl = $s; col = $hit } }
            } elseif ($cols[$s].Contains($n)) { return @{ tbl = $s; col = $n } }
        }
    }
    return $null
}

$audit = @{
 created_timestamp = 'created_at'; record_created_timestamp = 'created_at'; created_by = 'created_by'
 updated_timestamp = 'updated_at'; last_modified_timestamp = 'updated_at'; modified_timestamp = 'updated_at'
 last_updated_timestamp = 'updated_at'; record_updated_timestamp = 'updated_at'; last_modified_by = 'updated_by'
 version_number = 'row_version'
}
$constSystem = 'source_system', 'source_system_code', 'system_source', 'data_source_system', 'generated_by_system', 'calendar_source_system', 'relationship_source_system'
$derivedPattern = '(_score$|_band$|^average_|_average_|_count$|_ratio$|percentage$|_pct$|utilization|data_quality|cumulative|^total_|_cohort$|^days_in_period$)'

# ---------- build ----------
$inv = Import-Csv $Inventory
$rows = New-Object System.Collections.Generic.List[object]
$review = New-Object System.Collections.Generic.List[string]
foreach ($a in $inv) {
    $tname = "$($a.mvm_domain).$($a.mvm_table)"; $attr = $a.mvm_attribute
    $t = $tables[$tname]
    $r = [ordered]@{ mvm_domain = $a.mvm_domain; mvm_table = $a.mvm_table; mvm_attribute = $attr; source_db = ''; source_table = ''; source_column = ''; transformation = ''; mapping_status = '' }
    if (-not $t) { $errors.Add("no spec for table $tname"); continue }
    $set = { param($status, $ref, $note) $r.mapping_status = $status; if ($ref) { $r.source_db = $ref.db; $r.source_table = $ref.table; $r.source_column = $ref.column }; $r.transformation = $note }

    if ($t.oos) { & $set 'no_source' $null "Out of scope: $($t.oos)" }
    elseif ($t.explicit.ContainsKey($attr)) {
        $e = $t.explicit[$attr]; $note = Expand-Note $e.note
        switch ($e.op) {
            '=' { $ref = Resolve-Ref $t $e.ref "$tname.$attr"; $prim = $t.src[0].Split('.')[1]; if (-not $note) { $note = if ($ref.table -eq $prim) { 'direct' } else { "direct, joined from $($ref.db).$($ref.table)" } } elseif ($ref.table -ne $prim) { $note = "joined from $($ref.db).$($ref.table); $note" }; & $set 'mapped' $ref $note }
            '~' { $ref = $null; if ($e.ref) { $ref = Resolve-Ref $t $e.ref "$tname.$attr" }; & $set 'derived' $ref $note }
            'x' { & $set 'no_source' $null ($(if ($note) { $note } else { 'No counterpart captured in the OLTP sources' })) }
        }
    }
    elseif ($a.is_primary_key -eq 'True') {
        $pkCol = $pk[$t.src[0]]; $db, $tb = $t.src[0].Split('.')
        & $set 'derived' @{ db = $db; table = $tb; column = $pkCol } "Surrogate key generated in the lakehouse from $db.$tb.$pkCol"
    }
    elseif ($a.foreign_key_to -or $attr -eq 'aml_alert_id') {
        $target = if ($a.foreign_key_to) { $a.foreign_key_to } else { 'compliance.aml_alert.aml_alert_id' }
        $tp = $target.Split('.'); $tTable = "$($tp[0]).$($tp[1])"
        if ($inScope -notcontains $tp[0]) { & $set 'no_source' $null "FK to out-of-scope MVM domain '$($tp[0])' ($tTable)" }
        elseif ($tables[$tTable] -and $tables[$tTable].oos) { & $set 'no_source' $null "FK to out-of-scope trade-finance table $tTable" }
        else {
            $names = New-Object System.Collections.Generic.List[string]
            $names.Add($attr)
            $base = "$($tp[1])_id"
            $cands = @(); if ($bk.ContainsKey($tTable)) { $cands = $bk[$tTable] }
            if ($attr.EndsWith("_$base") -and $attr -ne $base) {
                $role = $attr.Substring(0, $attr.Length - $base.Length)
                foreach ($c in $cands) { if (-not $c.StartsWith('*')) { $names.Add($role + $c) } }
            }
            foreach ($c in $cands) { $names.Add($c) }
            if ($tTable -eq $tname) {
                $hit = Find-Col $t @($attr)
                if ($hit) { $db, $tb = $hit.tbl.Split('.'); & $set 'derived' @{ db = $db; table = $tb; column = $hit.col } "Self-reference resolved in the lakehouse via $($hit.col)" }
                else { & $set 'derived' $null "Self-reference resolved in the lakehouse (no explicit source link)" }
            } else {
                $hit = Find-Col $t $names
                if ($hit) { $db, $tb = $hit.tbl.Split('.'); & $set 'derived' @{ db = $db; table = $tb; column = $hit.col } "Resolve $tTable surrogate key by $($hit.col)" }
                else { & $set 'no_source' $null "No linking key to $tTable in the source"; $review.Add("FK-NOLINK $tname.$attr -> $tTable") }
            }
        }
    }
    elseif ($audit.ContainsKey($attr)) {
        $db, $tb = $t.src[0].Split('.'); & $set 'mapped' @{ db = $db; table = $tb; column = $audit[$attr] } 'Standard audit column'
    }
    elseif ($constSystem -contains $attr) { & $set 'derived' $null "Constant source-system code assigned at ingestion ($($t.src[0].Split('.')[0]))" }
    else {
        $hit = Find-Col $t @($attr)
        if ($hit) { $db, $tb = $hit.tbl.Split('.'); & $set 'mapped' @{ db = $db; table = $tb; column = $hit.col } 'direct' }
        elseif ($attr -match $derivedPattern) { & $set 'derived' $null 'Computed in the lakehouse (aggregate / score / band)'; $review.Add("DERIVED-PATTERN $tname.$attr") }
        else { & $set 'no_source' $null 'No counterpart captured in the OLTP sources'; $review.Add("NO-SOURCE-DEFAULT $tname.$attr") }
    }
    $rows.Add([pscustomobject]$r)
}

# unused explicit lines (typos in attribute names)
foreach ($t in $tables.Values) {
    $names = @($inv | Where-Object { "$($_.mvm_domain).$($_.mvm_table)" -eq $t.name } | ForEach-Object mvm_attribute)
    foreach ($k in $t.explicit.Keys) { if ($names -notcontains $k) { $errors.Add("spec attribute not in MVM: $($t.name).$k") } }
}

$rows | Export-Csv -Path $OutCsv -NoTypeInformation -Encoding UTF8
if ($ReviewOut) { $review | Set-Content -Path $ReviewOut -Encoding UTF8 }
"rows: $($rows.Count)"
$rows | Group-Object mapping_status | ForEach-Object { "$($_.Name): $($_.Count)" }
"errors: $($errors.Count)"
$errors | Select-Object -First 60
if ($errors.Count -gt 0) { exit 1 }
