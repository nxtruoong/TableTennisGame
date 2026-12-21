param(
    [Parameter(Mandatory = $true)]
    [string]$Video,
    [Parameter(Mandatory = $true)]
    [string]$ActionName,
    [double]$Start = -1.0,
    [double]$End = -1.0,
    [double]$Fps = 30.0,
    [string]$Crop = '',
    [double]$CameraYawDeg = 0.0,
    [switch]$MirrorX,
    [switch]$Loop,
    [ValidateSet('DRIVE', 'CHOP', 'PUSH', 'FLAT_HIT')]
    [string]$ShotMode = 'DRIVE',
    [double]$Topspin = 0.0,
    [double]$Sidespin = 0.0,
    [int]$SmoothWindow = 7,
    [switch]$DebugOverlay,
    [switch]$SkipRebuild
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$venvPy = Join-Path $repoRoot 'tools\mocap\.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $venvPy)) {
    throw "MediaPipe venv missing. Run scripts/setup-mocap.ps1 first."
}

$poseDir = Join-Path $repoRoot 'assets\mocap_clips'
New-Item -ItemType Directory -Force -Path $poseDir | Out-Null
$outJson = Join-Path $poseDir "$ActionName.pose.json"

$pyArgs = @(
    (Join-Path $repoRoot 'tools\mocap\video_to_pose.py'),
    '--video', $Video,
    '--output', $outJson,
    '--action-name', $ActionName,
    '--fps', $Fps.ToString(),
    '--camera-yaw-deg', $CameraYawDeg.ToString(),
    '--shot-mode', $ShotMode,
    '--topspin', $Topspin.ToString(),
    '--sidespin', $Sidespin.ToString(),
    '--smooth-window', $SmoothWindow.ToString()
)
if ($Start -ge 0.0) { $pyArgs += @('--start', $Start.ToString()) }
if ($End -gt 0.0) { $pyArgs += @('--end', $End.ToString()) }
if ($Crop) { $pyArgs += @('--crop', $Crop) }
if ($MirrorX) { $pyArgs += '--mirror-x' }
if ($Loop) { $pyArgs += '--loop' }
if ($DebugOverlay) {
    $debugDir = Join-Path $repoRoot 'tools\mocap\debug'
    New-Item -ItemType Directory -Force -Path $debugDir | Out-Null
    $pyArgs += @('--debug-video', (Join-Path $debugDir "$ActionName.debug.mp4"))
}

& $venvPy @pyArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if (-not $SkipRebuild) {
    $blenderExe = if ($env:BLENDER_PATH -and (Test-Path -LiteralPath $env:BLENDER_PATH)) {
        $env:BLENDER_PATH
    } else {
        'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
    }
    & $blenderExe --background --python (Join-Path $repoRoot 'tools\blender\rig_and_animate_player.py') -- --mocap-dir $poseDir
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
