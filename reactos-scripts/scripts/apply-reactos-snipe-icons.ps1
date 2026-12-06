# Generate ReactOS/NT5-safe classic BMP ICO + PNG sizes from branding/source/snipe-icon.png,
# then install into C:\supermium\src chrome theme paths (exe + scaled logos).
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Root = "F:\Dropbox\SnipeBrowser"
$Source = Join-Path $Root "branding\source\snipe-icon.png"
$Out = Join-Path $Root "branding\chromium"
$SrcTree = "C:\supermium\src"
if (-not (Test-Path $Source)) { throw "Missing $Source" }
New-Item -ItemType Directory -Force -Path $Out | Out-Null

function New-SquarePng([string]$Src, [int]$Size, [string]$Dst) {
  $orig = [Drawing.Image]::FromFile($Src)
  try {
    $bmp = New-Object Drawing.Bitmap $Size, $Size
    $g = [Drawing.Graphics]::FromImage($bmp)
    try {
      $g.SmoothingMode = 'AntiAlias'
      $g.InterpolationMode = 'HighQualityBicubic'
      $g.PixelOffsetMode = 'HighQuality'
      $g.CompositingQuality = 'HighQuality'
      $g.Clear([Drawing.Color]::Transparent)
      $g.DrawImage($orig, 0, 0, $Size, $Size)
    } finally { $g.Dispose() }
    $bmp.Save($Dst, [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
  } finally { $orig.Dispose() }
}

function Get-BgraBottomUp([Drawing.Bitmap]$bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $rect = New-Object Drawing.Rectangle 0, 0, $w, $h
  $data = $bmp.LockBits($rect, [Drawing.Imaging.ImageLockMode]::ReadOnly, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $stride = $data.Stride
    $bytes = New-Object byte[] ($stride * $h)
    [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    # Format32bppArgb memory layout is BGRA; ICO XOR bitmap wants bottom-up BGRA.
    $out = New-Object byte[] (4 * $w * $h)
    $oi = 0
    for ($y = $h - 1; $y -ge 0; $y--) {
      $si = $y * $stride
      for ($x = 0; $x -lt $w; $x++) {
        $out[$oi++] = $bytes[$si + 4*$x + 0] # B
        $out[$oi++] = $bytes[$si + 4*$x + 1] # G
        $out[$oi++] = $bytes[$si + 4*$x + 2] # R
        $out[$oi++] = $bytes[$si + 4*$x + 3] # A
      }
    }
    return $out
  } finally { $bmp.UnlockBits($data) }
}

function Get-AndMask([Drawing.Bitmap]$bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $stride = [Math]::Ceiling($w / 32.0) * 4
  $mask = New-Object byte[] ($stride * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      if ($c.A -lt 128) {
        $byteIndex = ($h - 1 - $y) * $stride + [Math]::Floor($x / 8)
        $bit = 7 - ($x % 8)
        $mask[$byteIndex] = $mask[$byteIndex] -bor (1 -shl $bit)
      }
    }
  }
  return $mask
}

function New-ClassicIco([string]$SrcPng, [int[]]$Sizes, [string]$DstIco) {
  $images = @()
  foreach ($s in $Sizes) {
    $tmp = Join-Path $env:TEMP ("snipe_ico_$s.png")
    New-SquarePng $SrcPng $s $tmp
    $bmp = New-Object Drawing.Bitmap $tmp
    $xor = Get-BgraBottomUp $bmp
    $and = Get-AndMask $bmp
    $images += ,@{ Size = $s; Bmp = $bmp; Xor = $xor; And = $and; Tmp = $tmp }
  }

  $ms = New-Object IO.MemoryStream
  $bw = New-Object IO.BinaryWriter $ms
  $bw.Write([uint16]0)
  $bw.Write([uint16]1)
  $bw.Write([uint16]$images.Count)

  $headerSize = 6 + 16 * $images.Count
  $offset = $headerSize
  $payloads = @()
  foreach ($img in $images) {
    $s = $img.Size
    $bih = New-Object IO.MemoryStream
    $bb = New-Object IO.BinaryWriter $bih
    $bb.Write([uint32]40)          # biSize
    $bb.Write([int32]$s)           # biWidth
    $bb.Write([int32](2 * $s))     # biHeight (xor+and)
    $bb.Write([uint16]1)           # planes
    $bb.Write([uint16]32)          # bitCount
    $bb.Write([uint32]0)           # compression
    $bb.Write([uint32]($img.Xor.Length + $img.And.Length))
    $bb.Write([int32]0); $bb.Write([int32]0); $bb.Write([uint32]0); $bb.Write([uint32]0)
    $bb.Write($img.Xor)
    $bb.Write($img.And)
    $bb.Flush()
    $blob = $bih.ToArray()
    $bb.Dispose(); $bih.Dispose()
    $payloads += ,$blob

    $bw.Write([byte]$(if ($s -ge 256) { 0 } else { $s }))
    $bw.Write([byte]$(if ($s -ge 256) { 0 } else { $s }))
    $bw.Write([byte]0)
    $bw.Write([byte]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]$blob.Length)
    $bw.Write([uint32]$offset)
    $offset += $blob.Length
  }
  foreach ($blob in $payloads) { $bw.Write($blob) }
  $bw.Flush()
  [IO.File]::WriteAllBytes($DstIco, $ms.ToArray())
  $bw.Dispose(); $ms.Dispose()

  foreach ($img in $images) {
    $img.Bmp.Dispose()
    Remove-Item $img.Tmp -Force -ErrorAction SilentlyContinue
  }
}

Write-Host "=== PNG sizes ==="
foreach ($s in @(16,22,24,32,48,64,96,128,192,256,512)) {
  $p = Join-Path $Out "product_logo_$s.png"
  New-SquarePng $Source $s $p
  Write-Host "  $s -> $p"
}

Write-Host "=== Classic BMP ICO (NT5/ReactOS-safe) ==="
$ico = Join-Path $Out "snipe.ico"
New-ClassicIco $Source @(16,24,32,48,64,128,256) $ico
Write-Host "  -> $ico ($((Get-Item $ico).Length) bytes)"

Write-Host "=== Install into supermium theme ==="
$winDirs = @(
  (Join-Path $SrcTree "chrome\app\theme\chromium\win"),
  (Join-Path $SrcTree "chrome\app\theme\google_chrome\win")
)
foreach ($winDst in $winDirs) {
  New-Item -ItemType Directory -Force -Path $winDst | Out-Null
  foreach ($name in @("chromium.ico","app_list.ico","chromium_doc.ico","chromium_pdf.ico","chrome.ico","chrome_sxs.ico","chrome_dev.ico","chrome_beta.ico","app_list_sxs.ico","chrome_doc.ico","chrome_pdf.ico")) {
    Copy-Item -Force $ico (Join-Path $winDst $name)
  }
  Write-Host "  icos -> $winDst"
}

$logoDst = Join-Path $SrcTree "chrome\app\theme\chromium"
New-Item -ItemType Directory -Force -Path $logoDst | Out-Null
Copy-Item -Force (Join-Path $Out "product_logo_*.png") $logoDst
Copy-Item -Force (Join-Path $Root "branding\BRANDING") $logoDst -ErrorAction SilentlyContinue

$d100 = Join-Path $SrcTree "chrome\app\theme\default_100_percent\chromium"
$d200 = Join-Path $SrcTree "chrome\app\theme\default_200_percent\chromium"
New-Item -ItemType Directory -Force -Path $d100,$d200 | Out-Null
Copy-Item -Force (Join-Path $Out "product_logo_16.png") (Join-Path $d100 "product_logo_16.png")
Copy-Item -Force (Join-Path $Out "product_logo_32.png") (Join-Path $d100 "product_logo_32.png")
Copy-Item -Force (Join-Path $Out "product_logo_32.png") (Join-Path $d200 "product_logo_16.png")
Copy-Item -Force (Join-Path $Out "product_logo_64.png") (Join-Path $d200 "product_logo_32.png")
Write-Host "  scaled logos -> default_100/200_percent"

# Also polish wordmarks used on chrome://version
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root "scripts\windows\apply-branding-polish-vista-supermium.ps1")

Write-Host "=== Force ninja to relink chrome.exe resources ==="
Get-ChildItem (Join-Path $SrcTree "chrome\app\theme\chromium\win\*.ico") | ForEach-Object { $_.LastWriteTime = Get-Date }
Get-ChildItem (Join-Path $SrcTree "chrome\app\chrome_exe.rc") | ForEach-Object { $_.LastWriteTime = Get-Date }

Write-Host "DONE icon install"
