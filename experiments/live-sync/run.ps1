# Measures the built player's picture against its sound, in about half a minute. The clicks are played
# at 1/1000 of full level. The player's window stays over the others meanwhile.
param([string]$Preset = 'windows-msvc-release')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$out = "$root\build\live-sync"
$bin = "$root\build\$Preset\bin"
. D:\titania\toolchain\Enter-Toolchain.ps1 *> $null
New-Item -ItemType Directory -Force $out | Out-Null
Push-Location $out
try {
    cl /nologo /std:c++latest /EHsc /O2 /W4 "$PSScriptRoot\main.cpp" /Fe:live_sync.exe /link user32.lib gdi32.lib ole32.lib mmdevapi.lib | Out-Null
    if ($LASTEXITCODE) { throw 'The measuring program could not be built.' }
} finally { Pop-Location }
python "$PSScriptRoot\clicks.py" $out
ffmpeg -v error -y -i "$out\clicks.wav" -c:a flac -f matroska "$out\clicks.sofi"
if ($LASTEXITCODE) { throw 'Could not pack the test album.' }
"open $out\clicks.sofi", 'settle', 'vol 10', 'sleep 1500', 'quit' | & "$bin\sophia-cli.exe" --data "$out\data" --ao null | Out-Null
$player = Start-Process "$bin\Sophia.exe" -PassThru -ArgumentList "--data `"$out\data`" --canvas --patch --play `"$out\clicks.sofi`""
try {
    Start-Sleep 6
    & "$out\live_sync.exe" $player.Id 12
} finally {
    [void]$player.CloseMainWindow()
    if (-not $player.WaitForExit(8000)) { $player.Kill() }
}
