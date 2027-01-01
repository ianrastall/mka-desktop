# Runs the shared isolated installation and uninstall check on a machine without Sophia installed.
param([string] $Preset = 'windows-msvc-release')

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'app.ps1')
$root = Split-Path -Parent $PSScriptRoot

& (Join-Path (Get-TitaniaUiRoot (Join-Path $root "build\$Preset")) 'tools\Test-TitaniaInstall.ps1') @App `
    -Setup (Join-Path $root 'SophiaSetup.exe') `
    -WorkDir (Join-Path $root 'build') -ExpectedFileTypes .mka, .sofi, .strophe -CliExe 'sophia-cli.exe'
