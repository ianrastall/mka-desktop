# Exports the canvas program, builds the test window and runs its checks, in about a minute.
# -Short leaves out resizing and crashes. -Look opens the window and leaves it open.
# The window stays over the others during the checks but does not take the keyboard.
param([string]$Song = 'build\test-song', [switch]$Short, [switch]$Look)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$out = "$root\build\godot-window"
. D:\titania\toolchain\Enter-Toolchain.ps1
New-Item -ItemType Directory -Force "$root\build\canvas", "$out\pictures" | Out-Null
$godot = "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path "$root\canvases" --export-release Windows ../build/canvas/canvas.exe | Out-Null
if ($LASTEXITCODE) { throw 'The canvas program could not be exported.' }
cmake -S $PSScriptRoot -B $out -G Ninja -DCMAKE_BUILD_TYPE=Release | Out-Null
cmake --build $out
if ($LASTEXITCODE) { throw 'The test window could not be built.' }
$more = @('--lead', '73')
if (-not $Look) { $more += '--test', '--pictures', "$out\pictures" }
if ($Short) { $more += '--short' }
& "$out\godot_window.exe" "$root\build\canvas\canvas.exe" '' (Resolve-Path (Join-Path $root $Song)).Path @more
exit $LASTEXITCODE
