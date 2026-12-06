# SnipeBrowser - ReactOS SKU config (dot-source from ReactOS\scripts\*-reactos*.ps1)
#
# Tree: C:\supermium\src  Out: out\ReactOS  Marker: ReactOS/0.3

$Script:ReactOSRoot = Split-Path -Parent $PSScriptRoot
$Script:SnipeRoot   = Split-Path -Parent $Script:ReactOSRoot

$Script:ExperimentTag   = "reactos"
$Script:ChromiumVersion = "144.0.7559.256"
$Script:SupermiumTag    = "v144-r5"

$Script:ChromiumSrc     = "C:\supermium\src"
$Script:SupermiumRoot   = "C:\supermium"
$Script:DepotTools      = "C:\chromium\depot_tools"

$Script:SnipeFlagsGnX86 = Join-Path $Script:ReactOSRoot "flags\args-x86-reactos.gn"
$Script:ChromiumOutX86  = "out\ReactOS"
$Script:InnoSetup5Dir   = Join-Path $Script:SnipeRoot "tools\inno-setup-5"
$Script:ProgwrpDir      = Join-Path $Script:SnipeRoot "third_party\supermium-progwrp"

# Portable zip naming: SnipeBrowser-<ver>-win-x86-reactos-RC01-portable.zip …
function Get-SnipeReactosNextRcNumber {
    param(
        [Parameter(Mandatory = $true)][string]$DistDir,
        [Parameter(Mandatory = $true)][string]$Version
    )
    $max = 0
    if (Test-Path $DistDir) {
        Get-ChildItem -LiteralPath $DistDir -File -Filter "SnipeBrowser-$Version-win-x86-reactos-*.zip" -ErrorAction SilentlyContinue |
            ForEach-Object {
                if ($_.Name -match '-reactos-RC(\d+)-portable\.zip$') {
                    $n = [int]$Matches[1]
                    if ($n -gt $max) { $max = $n }
                }
            }
    }
    return ($max + 1)
}

function Get-SnipeReactosZipName {
    param(
        [Parameter(Mandatory = $true)][string]$Version,
        [Parameter(Mandatory = $true)][int]$Rc
    )
    $rcTag = 'RC{0:D2}' -f $Rc
    if ($Rc -ge 100) { $rcTag = 'RC{0}' -f $Rc }
    return "SnipeBrowser-$Version-win-x86-reactos-$rcTag-portable.zip"
}

