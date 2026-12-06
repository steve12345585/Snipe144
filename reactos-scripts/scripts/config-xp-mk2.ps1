# SnipeBrowser - XP-MK2 experiment (code tag: xp-mk2)
#
# Same Supermium v144-r5 tree as Vista, separate out dir + WinXP/2600 marker.
# Dot-source from scripts\*-xp-mk2*.ps1 only.

$Script:SnipeRoot = Split-Path -Parent $PSScriptRoot

$Script:ExperimentTag    = "xp-mk2"
$Script:ChromiumVersion  = "144.0.7559.256"
$Script:SupermiumTag     = "v144-r5"
$Script:UngoogledTag     = "144.0.7559.132-1"

$Script:ChromiumSrc      = "C:\supermium\src"
$Script:SupermiumRoot    = "C:\supermium"
$Script:DepotTools       = "C:\chromium\depot_tools"

$Script:UngoogledRoot    = Join-Path $Script:SnipeRoot "vendor\ungoogled-chromium"
$Script:SnipePatchesDir  = Join-Path $Script:SnipeRoot "patches"
$Script:SnipeFlagsGnX86  = Join-Path $Script:SnipeRoot "flags\args-x86-xp-mk2.gn"
$Script:ChromiumOutX86   = "out\XpMk2"
$Script:InnoSetup5Dir    = Join-Path $Script:SnipeRoot "tools\inno-setup-5"
$Script:ProgwrpDir       = Join-Path $Script:SnipeRoot "third_party\supermium-progwrp"
