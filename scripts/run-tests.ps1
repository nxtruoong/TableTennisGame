$ErrorActionPreference = 'Stop'

function Resolve-GodotConsole {
    if ($env:GODOT_CONSOLE_PATH -and (Test-Path -LiteralPath $env:GODOT_CONSOLE_PATH)) {
        return $env:GODOT_CONSOLE_PATH
    }

    foreach ($cmdName in @('godot_console', 'godot4', 'godot')) {
        $cmd = Get-Command -Name $cmdName -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source) {
            return $cmd.Source
        }
    }

    $fallback = 'C:\Users\MODERN15\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe'
    if (Test-Path -LiteralPath $fallback) {
        return $fallback
    }

    throw "Could not locate Godot 4.8 console binary. Set GODOT_CONSOLE_PATH or add Godot to PATH."
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$godotExe = Resolve-GodotConsole
$classCache = Join-Path $repoRoot '.godot\global_script_class_cache.cfg'

$needsImport = -not (Test-Path -LiteralPath $classCache)
if (-not $needsImport) {
    $cacheTime = (Get-Item -LiteralPath $classCache).LastWriteTimeUtc
    $srcDir = Join-Path $repoRoot 'src'
    $testsDir = Join-Path $repoRoot 'tests'
    $gdFiles = @()
    if (Test-Path -LiteralPath $srcDir) {
        $gdFiles += Get-ChildItem -Path $srcDir -Filter '*.gd' -Recurse
    }
    if (Test-Path -LiteralPath $testsDir) {
        $gdFiles += Get-ChildItem -Path $testsDir -Filter '*.gd' -Recurse
    }
    foreach ($file in $gdFiles) {
        if ($file.LastWriteTimeUtc -gt $cacheTime) {
            $needsImport = $true
            break
        }
    }
}

if ($needsImport) {
    & $godotExe --headless --path $repoRoot --import
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}

$output = & $godotExe --headless --path $repoRoot --script res://tests/run_tests.gd 2>&1
$exitCode = $LASTEXITCODE
$hasScriptError = $false
foreach ($line in $output) {
    $text = $line.ToString()
    Write-Output $text
    if ($text -match 'SCRIPT ERROR:|Parse Error:|Compile Error:') {
        $hasScriptError = $true
    }
}

if ($exitCode -ne 0) {
    exit $exitCode
}
if ($hasScriptError) {
    exit 1
}
exit 0
