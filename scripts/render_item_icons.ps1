# Rasterize the vector source at 2x and export both a contact sheet and pixel data.
# Invoked by build_item_icons.cjs. WPF uses the SVG mini-language for paths.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
$scene = Get-Content -Raw -Encoding utf8 build/shop-art.json | ConvertFrom-Json
$brushes = @{}
function Get-Paint([string]$name) {
    if (!$name) { return $null }
    if ($brushes.ContainsKey($name)) { return $brushes[$name] }
    $colors = $name.TrimStart('*').Split('/')
    if ($colors.Length -eq 1) {
        $b = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString("#$name"))
    } else {
        if ($name.StartsWith('*')) {
            $b = [Windows.Media.RadialGradientBrush]::new()
            $b.GradientOrigin = [Windows.Point]::new(0.38,0.29)
        } else {
            $b = [Windows.Media.LinearGradientBrush]::new()
            $b.EndPoint = [Windows.Point]::new(0.5,1)
        }
        for ($k=0; $k -lt $colors.Length; $k++) {
            $c = [Windows.Media.ColorConverter]::ConvertFromString("#"+$colors[$k])
            $b.GradientStops.Add([Windows.Media.GradientStop]::new($c,($k/($colors.Length-1))))
        }
    }
    $b.Freeze()
    $brushes[$name] = $b
    return $b
}
$visual = [Windows.Media.DrawingVisual]::new()
$dc = $visual.RenderOpen()
$i = 0
foreach ($tile in $scene) {
    $dc.PushTransform([Windows.Media.TranslateTransform]::new(($i%9)*96,[Math]::Floor($i/9)*96))
    $dc.PushTransform([Windows.Media.ScaleTransform]::new(.96,.96))
    $dc.PushClip([Windows.Media.RectangleGeometry]::new([Windows.Rect]::new(0,0,100,100)))
    foreach ($shape in $tile.shapes) {
        $path,$fill,$stroke,$width,$rotation = $shape
        $pen = $null
        if ($stroke) {
            $pen = [Windows.Media.Pen]::new((Get-Paint $stroke),$width)
            $pen.LineJoin = 'Round'
            $pen.StartLineCap = 'Round'
            $pen.EndLineCap = 'Round'
        }
        if ($rotation) { $dc.PushTransform([Windows.Media.RotateTransform]::new($rotation,50,50)) }
        $dc.DrawGeometry((Get-Paint $fill),$pen,[Windows.Media.Geometry]::Parse($path))
        if ($rotation) { $dc.Pop() }
    }
    $dc.Pop()
    $dc.Pop()
    $dc.Pop()
    $i++
}
$dc.Close()
$image = [Windows.Media.Imaging.RenderTargetBitmap]::new(864,1152,96,96,[Windows.Media.PixelFormats]::Pbgra32)
$image.Render($visual)
$encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($image))
$file = [IO.File]::Create((Join-Path $PWD 'assets/items/shop.png'))
try { $encoder.Save($file) } finally { $file.Dispose() }
$bytes = [byte[]]::new(864*1152*4)
$image.CopyPixels($bytes,864*4,0)
[IO.File]::WriteAllBytes((Join-Path $PWD 'build/shop.bgra'),$bytes)
