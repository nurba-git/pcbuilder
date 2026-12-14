# Draws the PCBuilder microchip logo into assets/icon/*.png
# Run: powershell -ExecutionPolicy Bypass -File tool/make_icons.ps1
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'assets/icon'
New-Item -ItemType Directory -Force $out | Out-Null

function New-RoundedRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

# Draws the chip centred in a square of $size with the given scale (0..1).
function Draw-Chip($g, [int]$size, [float]$scale, $color) {
    $c = $size / 2
    $body = $size * 0.42 * $scale
    $pinLen = $size * 0.09 * $scale
    $pinW = $size * 0.035 * $scale
    $brush = New-Object System.Drawing.SolidBrush $color

    # pins: 4 per side
    for ($i = 0; $i -lt 4; $i++) {
        $offset = -$body / 2 + $body * (0.17 + $i * 0.22)
        $g.FillRectangle($brush, $c + $offset - $pinW / 2, $c - $body / 2 - $pinLen, $pinW, $pinLen + 2)
        $g.FillRectangle($brush, $c + $offset - $pinW / 2, $c + $body / 2 - 2, $pinW, $pinLen + 2)
        $g.FillRectangle($brush, $c - $body / 2 - $pinLen, $c + $offset - $pinW / 2, $pinLen + 2, $pinW)
        $g.FillRectangle($brush, $c + $body / 2 - 2, $c + $offset - $pinW / 2, $pinLen + 2, $pinW)
    }
    # chip body (outline) and core
    $pen = New-Object System.Drawing.Pen $color, ($size * 0.035 * $scale)
    $bodyPath = New-RoundedRect ($c - $body / 2) ($c - $body / 2) $body $body ($body * 0.14)
    $g.DrawPath($pen, $bodyPath)
    $core = $body * 0.42
    $corePath = New-RoundedRect ($c - $core / 2) ($c - $core / 2) $core $core ($core * 0.18)
    $g.FillPath($brush, $corePath)
}

function New-Canvas([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.Clear([System.Drawing.Color]::Transparent)
    return @($bmp, $g)
}

$size = 1024
$white = [System.Drawing.Color]::White
$c1 = [System.Drawing.ColorTranslator]::FromHtml('#6366F1')
$c2 = [System.Drawing.ColorTranslator]::FromHtml('#06B6D4')

# 1) Full app icon: gradient rounded square + white chip
$bmp, $g = New-Canvas $size
$rect = New-Object System.Drawing.RectangleF 0, 0, $size, $size
$grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $c1, $c2, 45
$g.FillPath($grad, (New-RoundedRect 0 0 $size $size ($size * 0.22)))
Draw-Chip $g $size 1.0 $white
$bmp.Save((Join-Path $out 'app_icon.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

# 2) Android adaptive foreground: chip only, inside the safe zone
$bmp, $g = New-Canvas $size
Draw-Chip $g $size 0.62 $white
$bmp.Save((Join-Path $out 'app_icon_foreground.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

# 3) Splash logo: gradient circle with chip (transparent background)
$s = 768
$bmp, $g = New-Canvas $s
$rect = New-Object System.Drawing.RectangleF 0, 0, $s, $s
$grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $c1, $c2, 45
$g.FillEllipse($grad, $s * 0.1, $s * 0.1, $s * 0.8, $s * 0.8)
Draw-Chip $g $s 0.85 $white
$bmp.Save((Join-Path $out 'splash_logo.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()

Write-Output "Icons written to $out"
