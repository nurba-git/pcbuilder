# Draws an illustration for every product in api/products.json:
#   api/images/<id>.png        - picture of the component (by category, in brand colours)
#   api/images/<id>_specs.png  - "spec card" with the key specifications (2nd carousel page)
# These are original illustrations, not manufacturer photos.
# Run: powershell -ExecutionPolicy Bypass -File tool/make_product_images.ps1
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'api/images'
New-Item -ItemType Directory -Force $out | Out-Null
$products = Get-Content (Join-Path $root 'api/products.json') -Raw -Encoding UTF8 | ConvertFrom-Json

$script:W = 800; $script:H = 600
function C([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
function Brush($c) { New-Object System.Drawing.SolidBrush $c }
function Pen($c, [float]$w) { New-Object System.Drawing.Pen $c, $w }
function RR([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure(); return $p
}
function FillRR($g, $c, $x, $y, $w, $h, $r) { $g.FillPath((Brush $c), (RR $x $y $w $h $r)) }
function Grad($x, $y, $w, $h, $c1, $c2, [float]$angle = 90) {
    New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.RectangleF $x, $y, $w, $h), $c1, $c2, $angle
}

function BrandColor($p) {
    $b = if ($p.specifications.chipBrand) { $p.specifications.chipBrand } else { $p.brand }
    switch -Wildcard ($b) {
        'AMD' { return C '#ED1C24' } 'Intel' { return C '#0071C5' } 'NVIDIA' { return C '#76B900' }
        'Kingston' { return C '#E2231A' } 'Corsair' { return C '#F5C400' } 'G.Skill' { return C '#D4AF37' }
        'Samsung' { return C '#1428A0' } 'Western Digital' { return C '#E9E9E9' } 'Crucial' { return C '#0077C8' }
        'Seagate' { return C '#6EBE49' } 'Noctua' { return C '#9C6B4E' } default { return C '#6366F1' }
    }
}

function Fan($g, [float]$cx, [float]$cy, [float]$r, $accent) {
    $g.FillEllipse((Brush (C '#11151F')), $cx - $r, $cy - $r, 2 * $r, 2 * $r)
    $g.DrawEllipse((Pen (C '#3A4356') 3), $cx - $r, $cy - $r, 2 * $r, 2 * $r)
    $blade = Brush (C '#2A3142')
    for ($i = 0; $i -lt 9; $i++) {
        $st = $g.Save(); $g.TranslateTransform($cx, $cy); $g.RotateTransform($i * 40)
        $g.FillPie($blade, - $r * 0.9, - $r * 0.9, $r * 1.8, $r * 1.8, 0, 24)
        $g.Restore($st)
    }
    $hub = $r * 0.32
    $g.FillEllipse((Brush $accent), $cx - $hub, $cy - $hub, 2 * $hub, 2 * $hub)
    $g.FillEllipse((Brush (C '#11151F')), $cx - $hub * 0.55, $cy - $hub * 0.55, $hub * 1.1, $hub * 1.1)
}

function Txt($g, [string]$s, [float]$size, $color, [float]$x, [float]$y, [float]$w, [float]$h, [string]$align = 'Center', [string]$style = 'Bold') {
    $f = New-Object System.Drawing.Font 'Segoe UI', $size, ([System.Drawing.FontStyle]::$style), ([System.Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::$align; $sf.LineAlignment = 'Center'; $sf.Trimming = 'EllipsisCharacter'
    $g.DrawString($s, $f, (Brush $color), (New-Object System.Drawing.RectangleF $x, $y, $w, $h), $sf)
}

function Draw-Cpu($g, $p, $a) {
    $s = 300; $x = ($script:W - $s) / 2; $y = 120
    FillRR $g (C '#1F6F3F') ($x - 20) ($y - 20) ($s + 40) ($s + 40) 18       # substrate
    for ($i = 0; $i -lt 12; $i++) { $g.FillRectangle((Brush (C '#C9A227')), $x - 10 + $i * 27, $y + $s + 8, 8, 10) }
    $g.FillPath((Grad $x $y $s $s (C '#E8EBF0') (C '#9AA3B2') 60), (RR $x $y $s $s 22))  # heat spreader
    $g.DrawPath((Pen (C '#7B8494') 3), (RR ($x + 18) ($y + 18) ($s - 36) ($s - 36) 16))
    FillRR $g $a ($x + 30) ($y + 36) 120 34 8
    Txt $g $p.brand.ToUpper() 22 ([System.Drawing.Color]::White) ($x + 30) ($y + 36) 120 34
    $model = ($p.name -replace '^(AMD|Intel)\s+', '')
    Txt $g $model 30 (C '#1A1F2B') ($x + 20) ($y + 110) ($s - 40) 90
    Txt $g ([string]$p.specifications.socket) 22 (C '#4B5563') ($x + 20) ($y + 210) ($s - 40) 40
}

function Draw-Gpu($g, $p, $a) {
    $x = 90; $y = 170; $w = 620; $h = 230
    FillRR $g (C '#2B3242') $x $y $w $h 26
    $g.FillPath((Grad $x $y $w 50 (C '#3B4458') (C '#2B3242')), (RR $x $y $w 60 26))
    $g.FillRectangle((Brush $a), $x + 30, $y + $h - 18, $w - 60, 6)                   # accent strip
    $fans = if ($p.specifications.length -gt 300) { 3 } else { 2 }
    $r = if ($fans -eq 3) { 88 } else { 96 }
    for ($i = 0; $i -lt $fans; $i++) { Fan $g ($x + $w * ($i + 0.5) / $fans) ($y + $h / 2 - 4) $r $a }
    $g.FillRectangle((Brush (C '#C9A227')), $x + 120, $y + $h, 300, 16)                # PCIe contacts
    $g.FillRectangle((Brush (C '#8A93A5')), $x - 18, $y + 20, 18, $h - 30)            # bracket
}

function Draw-Board($g, $p, $a) {
    $form = [string]$p.specifications.formFactor
    $bw = switch ($form) { 'ATX' { 420 } 'Micro-ATX' { 370 } default { 300 } }
    $bh = switch ($form) { 'ATX' { 470 } 'Micro-ATX' { 400 } default { 300 } }
    $x = ($script:W - $bw) / 2; $y = (560 - $bh) / 2 + 10
    FillRR $g (C '#1B2230') $x $y $bw $bh 10
    $grid = Pen (C '#243045') 1
    for ($i = 20; $i -lt $bw; $i += 24) { $g.DrawLine($grid, $x + $i, $y, $x + $i, $y + $bh) }
    $g.FillRectangle((Brush (C '#3B4458')), $x + 50, $y + 50, 110, 110)               # socket
    $g.DrawRectangle((Pen (C '#C0C7D4') 3), $x + 62, $y + 62, 86, 86)
    $slots = [int]$p.specifications.memorySlots
    for ($i = 0; $i -lt $slots; $i++) { $g.FillRectangle((Brush $a), $x + 190 + $i * 22, $y + 40, 10, 150) }
    $g.FillRectangle((Brush (C '#5B6478')), $x + 20, $y + $bh * 0.58, $bw - 70, 18)     # PCIe x16
    if ($bh -gt 320) { $g.FillRectangle((Brush (C '#5B6478')), $x + 20, $y + $bh * 0.78, $bw - 120, 12) }
    $g.FillRectangle((Brush (C '#4B5563')), $x + 6, $y + 30, 30, 160)                 # I/O
    FillRR $g (C '#2B3242') ($x + $bw - 150) ($y + $bh - 90) 130 70 10                  # chipset
    Txt $g ([string]$p.specifications.chipset) 26 ([System.Drawing.Color]::White) ($x + $bw - 150) ($y + $bh - 90) 130 70
}

function Draw-Ram($g, $p, $a) {
    $mods = [Math]::Min([int]$p.specifications.modules, 4)
    for ($m = 0; $m -lt $mods; $m++) {
        $x = 110 + $m * 18; $y = 130 + $m * 40; $w = 560; $h = 150
        $g.FillRectangle((Brush (C '#1E5B3A')), $x, $y + $h - 30, $w, 34)
        for ($i = 0; $i -lt 40; $i++) { $g.FillRectangle((Brush (C '#C9A227')), $x + 10 + $i * 13.5, $y + $h - 2, 8, 12) }
        $g.FillPath((Grad $x $y $w $h (C '#2E3546') (C '#151A24')), (RR $x $y $w ($h - 20) 12))
        $g.FillRectangle((Brush $a), $x, $y + 16, $w, 8)
        Txt $g ($p.brand.ToUpper()) 26 ([System.Drawing.Color]::White) ($x + 20) ($y + 40) 260 50 'Near'
        Txt $g ("$($p.specifications.memoryType)-$($p.specifications.speed)") 22 (C '#C0C7D4') ($x + 280) ($y + 40) 260 50 'Far'
    }
}

function Draw-Storage($g, $p, $a) {
    $iface = [string]$p.specifications.interface; $type = [string]$p.specifications.type
    if ($type -eq 'HDD') {
        FillRR $g (C '#9AA3B2') 220 110 360 400 20
        $g.FillEllipse((Grad 260 150 280 280 (C '#E8EBF0') (C '#6B7280') 45), 260, 150, 280, 280)
        $g.FillEllipse((Brush (C '#4B5563')), 380, 270, 40, 40)
        $g.DrawLine((Pen (C '#2B3242') 12), 520, 440, 420, 300)
        FillRR $g $a 250 450 300 40 8
        Txt $g "$([int]$p.specifications.capacity / 1000) TB HDD" 22 ([System.Drawing.Color]::White) 250 450 300 40
    } elseif ($iface -like '*NVMe*') {
        $x = 120; $y = 230; $w = 560; $h = 150
        FillRR $g (C '#1B2230') $x $y $w $h 12
        for ($i = 0; $i -lt 3; $i++) { FillRR $g (C '#3B4458') ($x + 150 + $i * 120) ($y + 30) 100 90 6 }
        FillRR $g (C '#4B5563') ($x + 30) ($y + 35) 90 80 6
        for ($i = 0; $i -lt 18; $i++) { $g.FillRectangle((Brush (C '#C9A227')), $x + $w, $y + 12 + $i * 7.2, 14, 4) }
        $g.FillRectangle((Brush $a), $x, $y + $h - 12, $w, 6)
        Txt $g "M.2 NVMe • $($p.specifications.capacity) GB" 24 (C '#C0C7D4') $x ($y + $h + 20) $w 40
    } else {
        FillRR $g (C '#2B3242') 200 140 400 300 20
        $g.FillRectangle((Brush $a), 200, 200, 400, 8)
        Txt $g ($p.brand.ToUpper()) 34 ([System.Drawing.Color]::White) 200 230 400 60
        Txt $g "SATA SSD • $($p.specifications.capacity) GB" 22 (C '#C0C7D4') 200 300 400 50
    }
}

function Draw-Psu($g, $p, $a) {
    $g.FillPath((Grad 190 130 420 340 (C '#2B3242') (C '#151A24')), (RR 190 130 420 340 18))
    Fan $g 400 290 120 $a
    $grill = Pen (C '#4B5563') 2
    for ($i = -100; $i -le 100; $i += 25) { $g.DrawLine($grill, 290, 290 + $i, 510, 290 + $i) }
    FillRR $g $a 220 420 360 36 8
    Txt $g "$($p.specifications.wattage) W • $($p.specifications.efficiency)" 22 ([System.Drawing.Color]::White) 220 420 360 36
}

function Draw-Case($g, $p, $a) {
    $forms = @($p.specifications.supportedFormFactors)
    $bw = if ($forms -contains 'ATX') { 300 } else { 250 }; $bh = if ($forms -contains 'ATX') { 470 } else { 380 }
    $x = ($script:W - $bw) / 2; $y = (560 - $bh) / 2 + 10
    FillRR $g (C '#1B2230') $x $y $bw $bh 16
    FillRR $g (C '#22304A') ($x + 18) ($y + 18) ($bw - 70) ($bh - 36) 10               # glass panel
    $g.DrawPath((Pen (C '#4B5A78') 2), (RR ($x + 18) ($y + 18) ($bw - 70) ($bh - 36) 10))
    $fans = [Math]::Floor(($bh - 60) / 120)
    for ($i = 0; $i -lt $fans; $i++) {
        $cy = $y + 70 + $i * 120
        $g.DrawEllipse((Pen $a 5), $x + $bw - 46 - 40, $cy - 40, 80, 80)
    }
    $g.FillRectangle((Brush (C '#2B3242')), $x + 40, $y + $bh * 0.55, $bw - 110, 26)    # GPU inside
    $g.FillRectangle((Brush (C '#2B3242')), $x + 40, $y + 50, 70, 70)                 # cooler inside
}

function Draw-Cooler($g, $p, $a) {
    if ($p.specifications.type -eq 'Liquid') {
        FillRR $g (C '#1B2230') 120 130 560 150 12
        for ($i = 0; $i -lt 3; $i++) { Fan $g (215 + $i * 185) 205 66 $a }
        $g.DrawBezier((Pen (C '#11151F') 14), 300, 290, 300, 380, 380, 400, 400, 420)
        $g.DrawBezier((Pen (C '#11151F') 14), 500, 290, 500, 380, 420, 400, 400, 420)
        $g.FillEllipse((Brush (C '#2B3242')), 340, 400, 120, 120)
        $g.DrawEllipse((Pen $a 5), 360, 420, 80, 80)
    } elseif ([int]$p.specifications.height -lt 60) {
        FillRR $g (C '#9AA3B2') 220 330 360 60 8
        for ($i = 0; $i -lt 28; $i++) { $g.FillRectangle((Brush (C '#C0C7D4')), 226 + $i * 12.6, 250, 6, 80) }
        $g.FillEllipse((Brush (C '#11151F')), 300, 235, 200, 60)
    } else {
        $towers = if ([int]$p.specifications.tdpRating -ge 240) { 2 } else { 1 }
        for ($t = 0; $t -lt $towers; $t++) {
            $x = if ($towers -eq 2) { 220 + $t * 210 } else { 300 }
            for ($i = 0; $i -lt 30; $i++) { $g.FillRectangle((Brush (C '#C0C7D4')), $x, 110 + $i * 12.5, 150, 6) }
        }
        for ($i = 0; $i -lt 4; $i++) { $g.FillRectangle((Brush (C '#C77B3B')), 330 + $i * 40, 480, 14, 40) }
        $fx = if ($towers -eq 2) { 400 } else { 270 }
        FillRR $g (C '#2B3242') ($fx - 105) 190 210 210 18
        Fan $g $fx 295 95 $a
    }
}

function Draw-Background($g, $accent) {
    $g.FillRectangle((Grad 0 0 $script:W $script:H (C '#151B28') (C '#0B0F19') 90), 0, 0, $script:W, $script:H)
    $glow = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glow.AddEllipse(150, 60, 500, 480)
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $glow
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb(70, $accent)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, $accent))
    $g.FillPath($pgb, $glow)
}

function New-Canvas {
    $bmp = New-Object System.Drawing.Bitmap $script:W, $script:H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    return @($bmp, $g)
}

$count = 0
foreach ($p in $products) {
    $a = BrandColor $p
    # ---- main illustration
    $bmp, $g = New-Canvas
    Draw-Background $g $a
    switch ($p.category) {
        'CPU' { Draw-Cpu $g $p $a } 'GPU' { Draw-Gpu $g $p $a } 'Motherboard' { Draw-Board $g $p $a }
        'RAM' { Draw-Ram $g $p $a } 'Storage' { Draw-Storage $g $p $a } 'PSU' { Draw-Psu $g $p $a }
        'Case' { Draw-Case $g $p $a } 'Cooler' { Draw-Cooler $g $p $a }
    }
    Txt $g $p.brand.ToUpper() 20 $a 24 18 400 32 'Near'
    Txt $g 'Illustration' 14 (C '#64748B') ($script:W - 224) ($script:H - 34) 200 24 'Far' 'Regular'
    $bmp.Save((Join-Path $out "$($p.id).png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()

    # ---- spec card
    $bmp, $g = New-Canvas
    Draw-Background $g $a
    Txt $g ($p.category.ToUpper() + ' • ' + $p.brand.ToUpper()) 20 $a 40 30 720 34 'Near'
    Txt $g $p.name 34 ([System.Drawing.Color]::White) 40 66 720 90 'Near'
    $y = 180; $n = 0
    foreach ($prop in $p.specifications.PSObject.Properties) {
        if ($prop.Name -in @('tier', 'supportedChipsets', 'biosUpdateChipsets') -or $n -ge 7) { continue }
        $val = if ($prop.Value -is [array]) { ($prop.Value -join ', ') } else { [string]$prop.Value }
        if ($val -eq 'True') { $val = 'Yes' } elseif ($val -eq 'False') { $val = 'No' }
        $label = ($prop.Name -creplace '([A-Z])', ' $1')
        $label = $label.Substring(0, 1).ToUpper() + $label.Substring(1).ToLower()
        FillRR $g ([System.Drawing.Color]::FromArgb(140, (C '#1E2636'))) 40 $y 720 46 10
        Txt $g $label 20 (C '#94A3B8') 60 $y 330 46 'Near' 'Regular'
        Txt $g $val 22 ([System.Drawing.Color]::White) 380 $y 360 46 'Far'
        $y += 54; $n++
    }
    $bmp.Save((Join-Path $out "$($p.id)_specs.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    $count++
}
Write-Output "Drew $count products into $out"
