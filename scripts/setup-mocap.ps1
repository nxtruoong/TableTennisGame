$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repoRoot = Split-Path -Parent $PSScriptRoot
$mocapDir = Join-Path $repoRoot 'tools\mocap'
$venvDir = Join-Path $mocapDir '.venv'
$modelDir = Join-Path $mocapDir 'models'
$modelPath = Join-Path $modelDir 'pose_landmarker_heavy.task'

function Resolve-Python311 {
    if ($env:MOCAP_PYTHON -and (Test-Path -LiteralPath $env:MOCAP_PYTHON)) {
        return $env:MOCAP_PYTHON
    }
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python310\python.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c) {
            return $c
        }
    }
    throw "Could not locate Python 3.10-3.12 (required for MediaPipe wheels). Set MOCAP_PYTHON."
}

New-Item -ItemType Directory -Force -Path $modelDir | Out-Null
$venvPy = Join-Path $venvDir 'Scripts\python.exe'
if (-not (Test-Path -LiteralPath $venvPy)) {
    $py = Resolve-Python311
    & $py -m venv $venvDir
}

& $venvPy -m pip install --upgrade pip
& $venvPy -m pip install mediapipe opencv-python scipy numpy certifi

if (-not (Test-Path -LiteralPath $modelPath) -or (Get-Item -LiteralPath $modelPath).Length -lt 25000000) {
    & $venvPy -c "import urllib.request, ssl, certifi; ctx=ssl.create_default_context(cafile=certifi.where()); data=urllib.request.urlopen('https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task', context=ctx).read(); open(r'$modelPath', 'wb').write(data); print('Downloaded model bytes:', len(data))"
}

& $venvPy -c "import mediapipe as mp, cv2, scipy, numpy; print('Mocap venv ready:', mp.__version__, cv2.__version__, scipy.__version__, numpy.__version__)"
