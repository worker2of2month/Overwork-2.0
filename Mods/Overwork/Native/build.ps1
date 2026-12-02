[CmdletBinding()]
param(
    [switch]$Test,
    [switch]$ImportAssets
)
$ErrorActionPreference = 'Stop'
$source = $PSScriptRoot
$build = Join-Path $source 'build'
$cmake = (Get-Command cmake.exe -ErrorAction SilentlyContinue).Source
if (-not $cmake) {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (Test-Path -LiteralPath $vswhere) {
        $cmake = & $vswhere -latest -products '*' -find '**\bin\cmake.exe' | Select-Object -First 1
    }
}
if (-not $cmake) { throw 'Install CMake and the Visual Studio Desktop development with C++ workload.' }

& $cmake -S $source -B $build
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $cmake --build $build --config Release --parallel 1
if ($LASTEXITCODE) { exit $LASTEXITCODE }

if ($ImportAssets) {
    $mod = Split-Path $source -Parent
    $game = Split-Path (Split-Path $mod -Parent) -Parent
    $dataDirs = @(Get-ChildItem -LiteralPath $game -Directory -Filter '*_Data' |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'globalgamemanagers') })
    if ($dataDirs.Count -ne 1) { throw 'Expected one installed game data directory next to Mods.' }
    $exe = Get-ChildItem -LiteralPath $build -Recurse -File -Filter UTPRmaster.exe |
        Where-Object { $_.Directory.Name -eq 'Release' -or $_.Directory.FullName -eq $build } |
        Select-Object -First 1
    if (-not $exe) { throw 'Release executable is missing.' }
    $uv = (Get-Command uv -ErrorAction SilentlyContinue).Source
    if ($uv) {
        $python = $uv
        $prefix = @('run', '--no-project', '--with', 'UnityPy==1.25.4', '--with', 'numpy', 'python')
    } else {
        $python = (Get-Command python).Source
        $prefix = @()
    }
    & $python @prefix (Join-Path $source 'tools/import_overworld.py') $dataDirs[0].FullName (Join-Path $exe.DirectoryName 'ow-assets')
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
    & $python @prefix (Join-Path $source 'tools/import_shaders.py') (Join-Path $mod 'Shaders') (Join-Path $game 'Default/Shaders') --output (Join-Path $exe.DirectoryName 'shader-assets')
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}

if ($Test) {
    $ctest = Join-Path (Split-Path $cmake -Parent) 'ctest.exe'
    & $ctest --test-dir $build -C Release --output-on-failure
    exit $LASTEXITCODE
}
