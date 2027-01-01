# Run inside Titania's Enter-Toolchain.ps1. Configures and builds the Release preset first.
param([string] $Preset = 'windows-msvc-release')

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'app.ps1')
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root "build\$Preset"

Push-Location $root
try {
    cmake --preset $Preset
    if ($LASTEXITCODE -ne 0) { throw "Configure failed for $Preset." }
    cmake --build --preset $Preset
    if ($LASTEXITCODE -ne 0) { throw "Build failed for $Preset." }
} finally {
    Pop-Location
}

$cache = Join-Path $build 'CMakeCache.txt'
$engineEntry = Select-String -LiteralPath $cache -Pattern '^MKA_LIBMPV_DIR:PATH=(.+)$'
$engine = $engineEntry.Matches[0].Groups[1].Value
$engineLicense = Join-Path $engine 'LICENSE.LGPL'
$dockingEntry = Select-String -LiteralPath $cache -Pattern '^QtADS_SOURCE_DIR:STATIC=(.+)$'
$dockingLicense = Join-Path $build 'Qt-Advanced-Docking-System-LICENSE.txt'
Copy-Item -LiteralPath (Join-Path $dockingEntry.Matches[0].Groups[1].Value 'LICENSE') -Destination $dockingLicense

# The shared script, in a copy with this app's own part (sophia.iss) at its end.
$ui = Get-TitaniaUiRoot $build
$kit = Join-Path $root 'build\installer-kit'
if (Test-Path -LiteralPath $kit) { Remove-Item -LiteralPath $kit -Recurse -Force }
New-Item -ItemType Directory -Path $kit | Out-Null
Copy-Item -LiteralPath (Join-Path $ui 'tools'), (Join-Path $ui 'installer') -Destination $kit -Recurse
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'sophia.iss') -Destination (Join-Path $kit 'installer')
Add-Content -LiteralPath (Join-Path $kit 'installer\Titania.iss') -Value "`r`n#include `"sophia.iss`""

& (Join-Path $kit 'tools\Build-TitaniaInstaller.ps1') @App `
    -BuildDir $build `
    -Files @('Sophia.exe', 'sophia-cli.exe', 'libmpv-2.dll', 'mka_player_ffi.dll', 'qtadvanceddocking-qt6.dll', 'canvas\SophiaCanvas.exe', 'canvas\SophiaCanvas.pck') `
    -SetupIcon (Join-Path $root 'app\resources\app.ico') `
    -OutputDir $root `
    -Notices @((Join-Path $root 'LICENSE'), (Join-Path $root 'THIRD_PARTY.md'), $engineLicense, $dockingLicense, (Join-Path $root 'third_party\godot\GODOT_LICENSES.txt')) `
    -FileTypes '.mka' -FileTypeName 'Matroska audio' -AppDescription 'Plays albums with a picture that follows the music, and their lyrics.'
