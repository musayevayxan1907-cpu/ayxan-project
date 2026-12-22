<#
.SYNOPSIS
    Builds presentation/layihe_teqdimati.pptx with the locally installed Microsoft PowerPoint (COM automation).
    All slide text and speaker notes come from presentation/content.json (UTF-8); this script is pure ASCII
    because Windows PowerShell 5.1 reads BOM-less scripts as ANSI.
.EXAMPLE
    ./presentation/build_presentation.ps1                    # writes the .pptx
    ./presentation/build_presentation.ps1 -PngDir C:\tmp\png # also exports every slide as PNG for review
#>
param(
    [string]$Out,
    [string]$ContentFile,
    [string]$PngDir
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Out)         { $Out = Join-Path $here 'layihe_teqdimati.pptx' }
if (-not $ContentFile) { $ContentFile = Join-Path $here 'content.json' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$CT = [System.IO.File]::ReadAllText($ContentFile, $utf8) | ConvertFrom-Json

# ---------------------------------------------------------------- palette (hex -> BGR int for COM)
function Get-Rgb([string]$hex) {
    $r = [Convert]::ToInt32($hex.Substring(0, 2), 16); $g = [Convert]::ToInt32($hex.Substring(2, 2), 16); $b = [Convert]::ToInt32($hex.Substring(4, 2), 16)
    return [int]($r + 256 * $g + 65536 * $b)
}
$DARK = '0F3D3E'; $TEAL = '1A7F8E'; $AMBER = 'E3A53C'; $TINT = 'EAF3F3'; $TEXT = '1F2A30'; $MUTED = '5F6B73'
$LGRAY = 'C3CBD0'; $WHITE = 'FFFFFF'; $SOFT = 'B9DDE1'
$HEAD = 'Cambria'; $BODY = 'Calibri'
$CR = [string][char]13
$CHECK = [string][char]0x2713
$ARROWCH = [string][char]0x2192

# ---------------------------------------------------------------- helpers
function Add-Text($s, [string]$text, [double]$x, [double]$y, [double]$w, [double]$h, [double]$size,
                  [string]$color = $TEXT, [switch]$Bold, [switch]$Italic, [int]$Align = 1, [string]$Font = $BODY,
                  [int]$Anchor = 1, [string]$Name) {
    $sh = $s.Shapes.AddTextbox(1, $x, $y, $w, $h)
    $tf = $sh.TextFrame
    $tf.WordWrap = -1; $tf.AutoSize = 0
    $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 2; $tf.MarginBottom = 2
    $tf.VerticalAnchor = $Anchor
    $tr = $tf.TextRange
    $tr.Text = $text
    $tr.Font.Name = $Font; $tr.Font.Size = $size; $tr.Font.Bold = $(if ($Bold) { -1 } else { 0 }); $tr.Font.Italic = $(if ($Italic) { -1 } else { 0 })
    $tr.Font.Color.RGB = (Get-Rgb $color)
    $tr.ParagraphFormat.Alignment = $Align
    $sh.TextFrame2.AutoSize = 0; $sh.TextFrame.AutoSize = 0          # keep the box size (else anchor has no effect)
    $sh.Top = $y; $sh.Height = $h
    $sh.TextFrame.VerticalAnchor = $Anchor
    $sh.TextFrame2.VerticalAnchor = $Anchor
    if ($Name) { $sh.Name = $Name }
    return $sh
}

function Add-Bullets($s, [string[]]$items, [double]$x, [double]$y, [double]$w, [double]$h, [double]$size, [string]$color = $TEXT, [string]$Name) {
    $sh = Add-Text $s ($items -join $CR) $x $y $w $h $size $color -Name $Name
    $tr = $sh.TextFrame.TextRange
    $tr.ParagraphFormat.Bullet.Visible = -1
    $tr.ParagraphFormat.Bullet.Character = 8226
    $tr.ParagraphFormat.Bullet.Font.Color.RGB = (Get-Rgb $TEAL)
    $tr.ParagraphFormat.SpaceAfter = 8
    $sh.TextFrame.Ruler.Levels(1).FirstMargin = 0
    $sh.TextFrame.Ruler.Levels(1).LeftMargin = 16
    return $sh
}

function Add-Box($s, [double]$x, [double]$y, [double]$w, [double]$h, [string]$fill, [string]$line = $null, [int]$Type = 5, [string]$Name) {
    $sh = $s.Shapes.AddShape($Type, $x, $y, $w, $h)
    $sh.Fill.Visible = -1; $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (Get-Rgb $fill)
    if ($line) { $sh.Line.Visible = -1; $sh.Line.ForeColor.RGB = (Get-Rgb $line); $sh.Line.Weight = 1 } else { $sh.Line.Visible = 0 }
    $sh.Shadow.Visible = 0
    if ($Type -eq 5) { $sh.Adjustments.Item(1) = 0.08 }
    if ($Name) { $sh.Name = $Name }
    return $sh
}

function Add-Badge($s, [string]$label, [double]$x, [double]$y, [double]$d, [string]$fill = $TEAL, [string]$color = $WHITE, [double]$size = 16, [string]$Font = $BODY, [string]$Name) {
    $sh = Add-Box $s $x $y $d $d $fill $null 9 $Name
    $tf = $sh.TextFrame; $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 0; $tf.MarginBottom = 0; $tf.WordWrap = 0
    $tr = $tf.TextRange; $tr.Text = $label
    $tr.Font.Name = $Font; $tr.Font.Size = $size; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (Get-Rgb $color)
    $tr.ParagraphFormat.Alignment = 2; $tf.VerticalAnchor = 3
    return $sh
}

function Add-Arrow($s, [double]$x, [double]$y, [double]$w, [double]$h, [string]$fill = $LGRAY, [string]$Name) {
    return (Add-Box $s $x $y $w $h $fill $null 33 $Name)
}

function New-ContentSlide($pres, [int]$index, [string]$title, [string]$section) {
    $s = $pres.Slides.Add($index, 11)          # ppLayoutTitleOnly
    $t = $s.Shapes.Title
    $t.Left = 40; $t.Top = 24; $t.Width = 880; $t.Height = 62
    $tf = $t.TextFrame; $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.VerticalAnchor = 3; $tf.WordWrap = -1
    $tr = $tf.TextRange; $tr.Text = $title
    $tr.Font.Name = $HEAD; $tr.Font.Size = 30; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (Get-Rgb $DARK)
    $tr.ParagraphFormat.Alignment = 1
    return $s
}

function Add-Footer($s, [int]$num, [string]$source) {
    if ($source) { [void](Add-Text $s $source 40 510 600 18 10 $MUTED -Name 'Source') }
    [void](Add-Text $s ([string]$num) 860 510 60 18 10 $MUTED -Align 3 -Name 'SlideNumber')
}

function Set-Notes($s, [string]$notes) { $s.NotesPage.Shapes.Placeholders(2).TextFrame.TextRange.Text = $notes }

function Set-DarkBackground($s) { $s.FollowMasterBackground = 0; $s.Background.Fill.Solid(); $s.Background.Fill.ForeColor.RGB = (Get-Rgb $DARK) }

# ---------------------------------------------------------------- PowerPoint
$app = New-Object -ComObject PowerPoint.Application
$hadOpenPresentations = $app.Presentations.Count     # never close the user's own presentations
$pres = $app.Presentations.Add(-1)                    # charts need a document window
try { $pres.Windows(1).WindowState = 2 } catch { }    # minimised
try {
    $pres.PageSetup.SlideWidth = 960; $pres.PageSetup.SlideHeight = 540
    $pres.SlideMaster.Theme.ThemeFontScheme.MajorFont.Item(1).Name = $HEAD
    $pres.SlideMaster.Theme.ThemeFontScheme.MinorFont.Item(1).Name = $BODY

    # ======================= 1. Title (dark)
    $d = $CT.s1
    $s = New-ContentSlide $pres 1 $d.title
    Set-DarkBackground $s
    $t = $s.Shapes.Title; $t.Left = 60; $t.Top = 150; $t.Width = 820; $t.Height = 80
    $t.TextFrame.TextRange.Font.Size = 44; $t.TextFrame.TextRange.Font.Color.RGB = (Get-Rgb $WHITE)
    [void](Add-Text $s $d.subtitle 60 240 760 90 22 $SOFT -Name 'Subtitle')
    [void](Add-Text $s $d.meta 60 420 500 24 15 $AMBER -Bold -Name 'Meta')
    [void](Add-Badge $s '' 790 60 34 $AMBER -Name 'Motif1')
    [void](Add-Badge $s '' 834 60 34 $TEAL -Name 'Motif2')
    [void](Add-Badge $s '' 878 60 34 $SOFT -Name 'Motif3')
    Set-Notes $s $d.notes

    # ======================= 2. Problem
    $d = $CT.s2
    $s = New-ContentSlide $pres 2 $d.title
    [void](Add-Box $s 40 110 330 250 $TINT -Name 'LeftCard')
    [void](Add-Text $s $d.left_title 64 128 290 30 20 $DARK -Bold -Name 'LeftTitle')
    [void](Add-Bullets $s @($d.left_items) 64 172 290 180 18 -Name 'LeftItems')
    [void](Add-Text $s $d.middle 385 160 190 56 16 $TEAL -Bold -Align 2 -Name 'Question')
    [void](Add-Arrow $s 400 222 160 64 $AMBER -Name 'Arrow')
    [void](Add-Box $s 590 110 330 250 $TINT -Name 'RightCard')
    [void](Add-Text $s $d.right_title 614 128 290 30 20 $DARK -Bold -Name 'RightTitle')
    [void](Add-Bullets $s @($d.right_items) 614 172 290 180 18 -Name 'RightItems')
    [void](Add-Badge $s '!' 40 392 40 $AMBER $DARK 20 -Name 'AnalogyBadge')
    [void](Add-Text $s $d.analogy 96 386 824 52 17 $TEXT -Italic -Anchor 3 -Name 'Analogy')
    Add-Footer $s 2 $null
    Set-Notes $s $d.notes

    # ======================= 3. Concepts
    $d = $CT.s3
    $s = New-ContentSlide $pres 3 $d.title
    $xs = 40, 350, 660
    for ($i = 0; $i -lt 3; $i++) {
        $c = $d.cards[$i]; $x = $xs[$i]
        [void](Add-Box $s $x 110 280 370 $TINT -Name "Card$($i+1)")
        [void](Add-Badge $s ([string]($i + 1)) ($x + 20) 128 40 $TEAL $WHITE 18 -Name "Badge$($i+1)")
        [void](Add-Text $s $c.name ($x + 20) 180 240 56 20 $DARK -Bold -Font $HEAD -Name "Name$($i+1)")
        [void](Add-Text $s $c.what ($x + 20) 240 240 120 16 $TEXT -Name "What$($i+1)")
        [void](Add-Text $s $CT.analogy_label ($x + 20) 372 240 22 15 $TEAL -Bold -Name "AnLabel$($i+1)")
        [void](Add-Text $s $c.analogy ($x + 20) 396 240 70 15 $TEXT -Italic -Name "Analogy$($i+1)")
    }
    Add-Footer $s 3 $null
    Set-Notes $s $d.notes

    # ======================= 4. Goal
    $d = $CT.s4
    $s = New-ContentSlide $pres 4 $d.title
    $fx = 40, 355, 670; $fills = $TEAL, $TINT, $DARK; $fcol = $WHITE, $DARK, $WHITE
    for ($i = 0; $i -lt 3; $i++) {
        $f = $d.flow[$i]
        $b = Add-Box $s $fx[$i] 118 250 110 $fills[$i] -Name "Flow$($i+1)"
        [void](Add-Text $s $f.head ($fx[$i] + 18) 134 214 36 22 $fcol[$i] -Bold -Font $HEAD -Align 2 -Name "FlowHead$($i+1)")
        [void](Add-Text $s $f.sub ($fx[$i] + 18) 176 214 40 15 $fcol[$i] -Align 2 -Name "FlowSub$($i+1)")
        if ($i -lt 2) { [void](Add-Arrow $s ($fx[$i] + 258) 156 50 34 $AMBER -Name "FlowArrow$($i+1)") }
    }
    for ($i = 0; $i -lt 3; $i++) {
        $y = 268 + 70 * $i
        [void](Add-Badge $s ([string]($i + 1)) 40 $y 40 $AMBER $DARK 18 -Name "PointBadge$($i+1)")
        [void](Add-Text $s $d.points[$i] 96 $y 820 40 19 $TEXT -Anchor 3 -Name "Point$($i+1)")
    }
    Add-Footer $s 4 $null
    Set-Notes $s $d.notes

    # ======================= 5. Scope
    $d = $CT.s5
    $s = New-ContentSlide $pres 5 $d.title
    for ($i = 0; $i -lt 6; $i++) {
        $sy = $d.systems[$i]; $x = 40 + 310 * ($i % 3); $y = 100 + 136 * [math]::Floor($i / 3)
        [void](Add-Box $s $x $y 280 122 $TINT -Name "Sys$($i+1)")
        [void](Add-Badge $s $sy.code ($x + 16) ($y + 16) 50 $TEAL $WHITE 15 -Name "SysBadge$($i+1)")
        [void](Add-Text $s $sy.name ($x + 78) ($y + 14) 192 26 18 $DARK -Bold -Name "SysName$($i+1)")
        [void](Add-Text $s $sy.desc ($x + 78) ($y + 42) 192 40 14 $TEXT -Name "SysDesc$($i+1)")
        [void](Add-Text $s $sy.tables ($x + 16) ($y + 92) 250 20 14 $TEAL -Bold -Name "SysTables$($i+1)")
    }
    for ($i = 0; $i -lt 4; $i++) {
        $st = $d.stats[$i]; $x = 40 + 225 * $i
        [void](Add-Text $s $st.n $x 384 210 56 44 $TEAL -Bold -Font $HEAD -Name "StatN$($i+1)")
        [void](Add-Text $s $st.l $x 442 210 24 16 $MUTED -Name "StatL$($i+1)")
    }
    Add-Footer $s 5 $d.source
    Set-Notes $s $d.notes

    # ======================= 6. Azerbaijan context
    $d = $CT.s6
    $s = New-ContentSlide $pres 6 $d.title
    for ($i = 0; $i -lt 6; $i++) {
        $it = $d.items[$i]; $x = 40 + 450 * [math]::Floor($i / 3); $y = 112 + 120 * ($i % 3)
        $pill = Add-Box $s $x $y 180 90 $TEAL -Name "Key$($i+1)"
        $tf = $pill.TextFrame; $tf.WordWrap = -1; $tf.MarginLeft = 8; $tf.MarginRight = 8
        $tr = $tf.TextRange; $tr.Text = $it.k; $tr.Font.Name = $BODY; $tr.Font.Size = 18; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (Get-Rgb $WHITE); $tr.ParagraphFormat.Alignment = 2; $tf.VerticalAnchor = 3
        [void](Add-Text $s $it.v ($x + 196) $y 234 90 17 $TEXT -Anchor 3 -Name "Val$($i+1)")
    }
    Add-Footer $s 6 $null
    Set-Notes $s $d.notes

    # ======================= 7. Three levels
    $d = $CT.s7
    $s = New-ContentSlide $pres 7 $d.title
    $xs = 40, 350, 660
    for ($i = 0; $i -lt 3; $i++) {
        $l = $d.levels[$i]; $x = $xs[$i]
        [void](Add-Box $s $x 108 260 300 $TINT -Name "Level$($i+1)")
        [void](Add-Badge $s ([string]($i + 1)) ($x + 20) 126 44 $TEAL $WHITE 20 -Name "LevelBadge$($i+1)")
        $pill = Add-Box $s ($x + 80) 132 160 34 $AMBER -Name "House$($i+1)"
        $tr = $pill.TextFrame.TextRange; $tr.Text = $l.house; $tr.Font.Name = $BODY; $tr.Font.Size = 16; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (Get-Rgb $DARK); $tr.ParagraphFormat.Alignment = 2
        [void](Add-Text $s $l.name ($x + 20) 190 220 34 24 $DARK -Bold -Font $HEAD -Name "LevelName$($i+1)")
        [void](Add-Text $s $l.desc ($x + 20) 234 220 110 18 $TEXT -Name "LevelDesc$($i+1)")
        [void](Add-Text $s $l.file ($x + 20) 366 220 24 14 $MUTED -Font 'Consolas' -Name "LevelFile$($i+1)")
        if ($i -lt 2) { [void](Add-Arrow $s ($x + 268) 243 34 30 $AMBER -Name "LevelArrow$($i+1)") }
    }
    Add-Footer $s 7 $null
    Set-Notes $s $d.notes

    # ======================= 8. Results (table)
    $d = $CT.s8
    $s = New-ContentSlide $pres 8 $d.title
    $rows = @($d.rows)
    $tsh = $s.Shapes.AddTable($rows.Count + 1, 3, 40, 104, 880, 340)
    $tsh.Name = 'ResultsTable'
    $tbl = $tsh.Table
    $tbl.Columns(1).Width = 170; $tbl.Columns(2).Width = 330; $tbl.Columns(3).Width = 380
    for ($r = 1; $r -le $rows.Count + 1; $r++) {
        for ($c = 1; $c -le 3; $c++) {
            $cell = $tbl.Cell($r, $c)
            if ($r -eq 1) { $txt = $d.headers[$c - 1]; $fill = $DARK; $col = $WHITE; $bold = -1 }
            else { $txt = $rows[$r - 2][$c - 1]; $fill = $(if ($r % 2 -eq 0) { $WHITE } else { $TINT }); $col = $TEXT; $bold = $(if ($c -eq 1) { -1 } else { 0 }) }
            $cell.Shape.Fill.Solid(); $cell.Shape.Fill.ForeColor.RGB = (Get-Rgb $fill)
            $tr = $cell.Shape.TextFrame.TextRange; $tr.Text = $txt
            $tr.Font.Name = $(if ($c -eq 1 -and $r -gt 1) { 'Consolas' } else { $BODY }); $tr.Font.Size = 15; $tr.Font.Bold = $bold; $tr.Font.Color.RGB = (Get-Rgb $col)
            if ($c -eq 1 -and $r -gt 1) { $tr.Font.Color.RGB = (Get-Rgb $TEAL) }
            $cell.Shape.TextFrame.VerticalAnchor = 3
            $cell.Shape.TextFrame.MarginLeft = 10; $cell.Shape.TextFrame.MarginTop = 4; $cell.Shape.TextFrame.MarginBottom = 4
            foreach ($bi in 1, 2, 3, 4) { $cell.Borders($bi).Visible = 0 }
        }
    }
    Add-Footer $s 8 $d.source
    Set-Notes $s $d.notes

    # ======================= 9. Mapping statistics (chart)
    $d = $CT.s9
    $s = New-ContentSlide $pres 9 $d.title
    [void](Add-Text $s $d.dict_text 40 96 880 24 16 $TEXT -Name 'DictText')
    [void](Add-Text $s $d.map_text 40 122 880 24 16 $TEXT -Name 'MapText')
    $csh = $s.Shapes.AddChart2(-1, -4120, 40, 158, 420, 320)    # xlDoughnut
    $csh.Name = 'MappingChart'
    $ch = $csh.Chart
    # the embedded Excel workbook can take a moment to become available - retry briefly
    $wb = $null
    for ($try = 1; $try -le 10 -and -not $wb; $try++) {
        try { $ch.ChartData.Activate(); $wb = $ch.ChartData.Workbook } catch { }
        if (-not $wb) { Start-Sleep -Milliseconds 800 }
    }
    if (-not $wb) { throw 'Chart data workbook did not open (Excel)' }
    $ws = $wb.Worksheets(1)
    $ws.Range('A1:D20').ClearContents()
    $ws.Range('A1').Value2 = 'status'; $ws.Range('B1').Value2 = 'attributes'
    for ($i = 0; $i -lt 3; $i++) { $ws.Range("A$($i+2)").Value2 = $d.chart_cats[$i]; $ws.Range("B$($i+2)").Value2 = [double]$d.chart_vals[$i] }
    try { $ws.ListObjects(1).Resize($ws.Range('A1:B4')) } catch { }
    $ch.SetSourceData("='" + $ws.Name + "'!`$A`$1:`$B`$4")
    $wb.Close()
    $ch.HasLegend = $false
    # the automatic title (series name) only disappears after an explicit on/off toggle
    $ch.HasTitle = $true; $ch.ChartTitle.Text = 'x'; $ch.HasTitle = $false
    $ch.ChartArea.Format.Fill.Visible = 0; $ch.ChartArea.Format.Line.Visible = 0
    $ch.ChartGroups(1).DoughnutHoleSize = 55
    $ser = $ch.SeriesCollection(1)
    $pf = $TEAL, $AMBER, $LGRAY; $lf = $WHITE, $DARK, $DARK
    $ser.HasDataLabels = $true
    for ($i = 1; $i -le 3; $i++) {
        $pt = $ser.Points($i)
        $pt.Format.Fill.Solid(); $pt.Format.Fill.ForeColor.RGB = (Get-Rgb $pf[$i - 1]); $pt.Format.Line.Visible = -1; $pt.Format.Line.ForeColor.RGB = (Get-Rgb $WHITE)
        $dl = $pt.DataLabel; $dl.ShowValue = $true; $dl.ShowCategoryName = $false; $dl.ShowPercentage = $false; $dl.ShowSeriesName = $false
        $f = $dl.Format.TextFrame2.TextRange.Font; $f.Size = 15; $f.Bold = -1; $f.Name = $BODY; $f.Fill.ForeColor.RGB = (Get-Rgb $lf[$i - 1])
    }
    [void](Add-Text $s '3535' 190 290 120 34 28 $DARK -Bold -Font $HEAD -Align 2 -Name 'ChartTotal')
    [void](Add-Text $s 'atribut' 190 322 120 22 14 $MUTED -Align 2 -Name 'ChartTotalLabel')
    for ($i = 0; $i -lt 3; $i++) {
        $lg = $d.legend[$i]; $y = 172 + 86 * $i
        [void](Add-Badge $s '' 500 ($y + 6) 26 $pf[$i] -Name "LegendDot$($i+1)")
        [void](Add-Text $s $lg.k 540 $y 150 30 18 $DARK -Bold -Font 'Consolas' -Name "LegendKey$($i+1)")
        [void](Add-Text $s "$($lg.n)  ($($lg.p))" 700 $y 220 30 22 $TEAL -Bold -Font $HEAD -Align 3 -Name "LegendNum$($i+1)")
        [void](Add-Text $s $lg.d 540 ($y + 34) 380 26 15 $TEXT -Name "LegendDesc$($i+1)")
    }
    [void](Add-Box $s 500 438 420 50 $TINT -Name 'ExampleBox')
    [void](Add-Text $s $d.example 514 440 396 46 14 $TEXT -Italic -Anchor 3 -Name 'Example')
    Add-Footer $s 9 $d.source
    Set-Notes $s $d.notes

    # ======================= 10. Traceability chain
    $d = $CT.s10
    $s = New-ContentSlide $pres 10 $d.title
    $w = 152; $gap = 30
    for ($i = 0; $i -lt 5; $i++) {
        $k = $d.chain[$i]; $x = 40 + ($w + $gap) * $i
        $fill = $(if ($i -eq 4) { $TEAL } else { $TINT }); $c1 = $(if ($i -eq 4) { $WHITE } else { $DARK }); $c2 = $(if ($i -eq 4) { $WHITE } else { $TEAL })
        [void](Add-Box $s $x 120 $w 170 $fill -Name "Chain$($i+1)")
        [void](Add-Badge $s ([string]($i + 1)) ($x + 14) 134 34 $AMBER $DARK 16 -Name "ChainBadge$($i+1)")
        [void](Add-Text $s $k.step ($x + 14) 178 ($w - 28) 30 21 $c1 -Bold -Font $HEAD -Name "ChainStep$($i+1)")
        [void](Add-Text $s $k.level ($x + 14) 210 ($w - 28) 22 14 $c2 -Bold -Name "ChainLevel$($i+1)")
        [void](Add-Text $s $k.ex ($x + 14) 236 ($w - 24) 46 13 $c1 -Name "ChainEx$($i+1)")
        if ($i -lt 4) { [void](Add-Arrow $s ($x + $w + 4) 192 22 26 $AMBER -Name "ChainArrow$($i+1)") }
    }
    [void](Add-Text $s $d.lineage 40 318 880 28 18 $DARK -Bold -Name 'Lineage')
    [void](Add-Badge $s '!' 40 362 36 $AMBER $DARK 18 -Name 'AnalogyBadge')
    [void](Add-Text $s $d.analogy 90 358 830 44 16 $TEXT -Italic -Anchor 3 -Name 'Analogy')
    [void](Add-Text $s $d.footnote 40 420 880 24 15 $MUTED -Name 'Footnote')
    Add-Footer $s 10 $null
    Set-Notes $s $d.notes

    # ======================= 11. Quality
    $d = $CT.s11
    $s = New-ContentSlide $pres 11 $d.title
    for ($i = 0; $i -lt 4; $i++) {
        $k = $d.checks[$i]; $y = 108 + 92 * $i
        [void](Add-Badge $s $CHECK 40 ($y + 10) 34 $TEAL $WHITE 18 'Segoe UI Symbol' -Name "CheckBadge$($i+1)")
        [void](Add-Text $s $k.n 86 $y 110 50 36 $TEAL -Bold -Font $HEAD -Name "CheckN$($i+1)")
        [void](Add-Text $s $k.l 86 ($y + 48) 320 26 15 $TEXT -Name "CheckL$($i+1)")
    }
    [void](Add-Text $s $d.fix_title 440 104 480 28 19 $DARK -Bold -Name 'FixTitle')
    $fixes = @($d.fixes)
    $tsh = $s.Shapes.AddTable($fixes.Count, 2, 440, 140, 480, 300)
    $tsh.Name = 'FixTable'
    $tbl = $tsh.Table; $tbl.Columns(1).Width = 260; $tbl.Columns(2).Width = 220
    for ($r = 1; $r -le $fixes.Count; $r++) {
        for ($c = 1; $c -le 2; $c++) {
            $cell = $tbl.Cell($r, $c)
            $cell.Shape.Fill.Solid(); $cell.Shape.Fill.ForeColor.RGB = (Get-Rgb $(if ($c -eq 1) { $TINT } else { $WHITE }))
            $tr = $cell.Shape.TextFrame.TextRange
            $tr.Text = $(if ($c -eq 2) { "$ARROWCH " + $fixes[$r - 1][1] } else { $fixes[$r - 1][0] })
            $tr.Font.Name = $BODY; $tr.Font.Size = 15; $tr.Font.Bold = 0; $tr.Font.Color.RGB = (Get-Rgb $(if ($c -eq 2) { $TEAL } else { $TEXT }))
            $cell.Shape.TextFrame.VerticalAnchor = 3; $cell.Shape.TextFrame.MarginLeft = 10
            foreach ($bi in 1, 2, 4) { $cell.Borders($bi).Visible = 0 }
            $cell.Borders(3).Visible = -1; $cell.Borders(3).ForeColor.RGB = (Get-Rgb $WHITE); $cell.Borders(3).Weight = 3
        }
    }
    Add-Footer $s 11 $d.source
    Set-Notes $s $d.notes

    # ======================= 12. Decisions
    $d = $CT.s12
    $s = New-ContentSlide $pres 12 $d.title
    for ($i = 0; $i -lt 4; $i++) {
        $k = $d.decisions[$i]; $x = 40 + 450 * ($i % 2); $y = 108 + 166 * [math]::Floor($i / 2)
        [void](Add-Box $s $x $y 430 150 $TINT -Name "Decision$($i+1)")
        [void](Add-Badge $s $CHECK ($x + 20) ($y + 20) 40 $TEAL $WHITE 20 'Segoe UI Symbol' -Name "DecisionBadge$($i+1)")
        [void](Add-Text $s $k.h ($x + 76) ($y + 22) 334 36 19 $DARK -Bold -Anchor 3 -Name "DecisionHead$($i+1)")
        [void](Add-Text $s $k.d ($x + 76) ($y + 64) 334 76 15 $TEXT -Name "DecisionText$($i+1)")
    }
    [void](Add-Text $s $d.date 40 448 500 24 15 $MUTED -Italic -Name 'Date')
    Add-Footer $s 12 $null
    Set-Notes $s $d.notes

    # ======================= 13. Not verified / open questions
    $d = $CT.s13
    $s = New-ContentSlide $pres 13 $d.title
    [void](Add-Box $s 40 108 430 300 $TINT -Name 'NotCard')
    [void](Add-Badge $s '!' 62 126 40 $AMBER $DARK 20 -Name 'NotBadge')
    [void](Add-Text $s $d.not_title 116 126 330 40 20 $DARK -Bold -Anchor 3 -Name 'NotTitle')
    [void](Add-Bullets $s @($d.not_items) 62 184 390 210 18 -Name 'NotItems')
    [void](Add-Box $s 490 108 430 300 $TINT -Name 'OpenCard')
    [void](Add-Badge $s '?' 512 126 40 $TEAL $WHITE 20 -Name 'OpenBadge')
    [void](Add-Text $s $d.open_title 566 126 330 40 20 $DARK -Bold -Anchor 3 -Name 'OpenTitle')
    [void](Add-Bullets $s @($d.open_items) 512 184 390 210 18 -Name 'OpenItems')
    Add-Footer $s 13 $d.source
    Set-Notes $s $d.notes

    # ======================= 14. Next steps (dark)
    $d = $CT.s14
    $s = New-ContentSlide $pres 14 $d.title
    Set-DarkBackground $s
    $s.Shapes.Title.TextFrame.TextRange.Font.Color.RGB = (Get-Rgb $WHITE)
    for ($i = 0; $i -lt 4; $i++) {
        $y = 112 + 66 * $i
        [void](Add-Badge $s ([string]($i + 1)) 60 $y 42 $AMBER $DARK 18 -Name "StepBadge$($i+1)")
        [void](Add-Text $s $d.steps[$i] 120 $y 780 42 20 $WHITE -Anchor 3 -Name "Step$($i+1)")
    }
    [void](Add-Box $s 60 392 840 86 $TEAL -Name 'ConclusionBox')
    [void](Add-Text $s $d.conclusion 84 396 792 78 20 $WHITE -Bold -Anchor 3 -Name 'Conclusion')
    [void](Add-Text $s '14' 860 510 60 18 10 $SOFT -Align 3 -Name 'SlideNumber')
    Set-Notes $s $d.notes

    # ======================= sections
    $secs = @($CT.sections)
    for ($i = $secs.Count - 1; $i -ge 0; $i--) { [void]$pres.SectionProperties.AddBeforeSlide([int]$secs[$i].at, [string]$secs[$i].name) }
    $sp = $pres.SectionProperties
    for ($i = $sp.Count; $i -ge 1; $i--) { if ($sp.SlidesCount($i) -eq 0) { $sp.Delete($i, $false) } }   # drop the empty default section

    # ======================= save + optional PNG export
    if (Test-Path $Out) { Remove-Item $Out -Force }
    $pres.SaveAs($Out, 24)
    if ($PngDir) {
        if (-not (Test-Path $PngDir)) { New-Item -ItemType Directory -Force $PngDir | Out-Null }
        Get-ChildItem $PngDir -Filter 'slide-*.png' -ErrorAction SilentlyContinue | Remove-Item -Force
        for ($i = 1; $i -le $pres.Slides.Count; $i++) { $pres.Slides($i).Export((Join-Path $PngDir ('slide-{0:D2}.png' -f $i)), 'PNG', 1600, 900) }
    }
    Write-Host "Saved $Out ($($pres.Slides.Count) slides)"
}
finally {
    $pres.Close()
    if ($hadOpenPresentations -eq 0 -and $app.Presentations.Count -eq 0) { $app.Quit() }   # quit only if PowerPoint was not in use
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($pres)
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($app)
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
}
