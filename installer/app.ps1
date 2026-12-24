$App = @{
    AppName        = 'MKA Desktop'
    AppExe         = 'MkaDesktop.exe'
    AppId          = '09B84A4A-1134-47A3-8841-7CE2AC18DCD5'
    AppUserModelId = 'IanRastall.MkaDesktop'
}

function Get-TitaniaUiRoot([string] $BuildDir) {
    $cache = Join-Path $BuildDir 'CMakeCache.txt'
    if (!(Test-Path -LiteralPath $cache)) { throw "Configure and build $BuildDir first." }
    $override = Select-String -LiteralPath $cache -Pattern '^FETCHCONTENT_SOURCE_DIR_TITANIA_UI:\w+=(.+)$' | Select-Object -First 1
    if ($override) { return $override.Matches[0].Groups[1].Value }
    return Join-Path $BuildDir '_deps\titania_ui-src'
}
