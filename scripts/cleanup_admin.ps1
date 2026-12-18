# ELEVATED ADMINISTRATOR CLEANUP SCRIPT
# Run in an Administrator PowerShell window after user approval:
#   pwsh -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\cleanup_admin.ps1"
param(
    [switch]$SkipDockerCompact,
    [switch]$SkipDISM,
    [string[]]$ExtraAdminPaths = @()
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script must be run in an Administrator PowerShell window."
    exit 1
}

function Get-FreeGB { [math]::Round((Get-PSDrive C).Free / 1GB, 3) }
function Log([string]$m) { Write-Output "[$(Get-Date -Format 'HH:mm:ss')] $m" }

$freeBefore = Get-FreeGB
Log "=== ADMIN CLEANUP STARTED | C: Free BEFORE: $freeBefore GB ==="

# 1. Compact Docker WSL VHDX
if (-not $SkipDockerCompact) {
    Log "--- 1. COMPACT DOCKER VHDX ---"
    Get-Process -Name 'Docker Desktop','com.docker.backend','com.docker.build','vpnkit' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    & wsl --shutdown 2>&1 | Out-Null
    Start-Sleep -Seconds 3
    $vhdx = "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx"
    if (Test-Path -LiteralPath $vhdx) {
        $vBefore = [math]::Round((Get-Item -LiteralPath $vhdx).Length / 1GB, 3)
        Log "docker_data.vhdx BEFORE: $vBefore GB"
        $dpFile = Join-Path $env:TEMP 'pc_cleanup_compact_docker.txt'
        @("select vdisk file=`"$vhdx`"","attach vdisk readonly","compact vdisk","detach vdisk","exit") | Out-File -FilePath $dpFile -Encoding ascii
        & diskpart /s $dpFile 2>&1 | Out-String | Write-Output
        Remove-Item -LiteralPath $dpFile -Force -ErrorAction SilentlyContinue
        $vAfter = [math]::Round((Get-Item -LiteralPath $vhdx).Length / 1GB, 3)
        Log "docker_data.vhdx AFTER: $vAfter GB (Freed: $([math]::Round($vBefore - $vAfter, 3)) GB)"
    }
}

# 2. Windows Update Download Cache
Log "--- 2. WINDOWS UPDATE DOWNLOAD CACHE ---"
$wuPath = 'C:\Windows\SoftwareDistribution\Download'
try {
    Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
    Stop-Service -Name bits -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (Test-Path -LiteralPath $wuPath) {
        Get-ChildItem -LiteralPath $wuPath -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Log "Cleared $wuPath"
    }
} finally {
    Start-Service -Name wuauserv -ErrorAction SilentlyContinue
    Start-Service -Name bits -ErrorAction SilentlyContinue
    Log "Restarted wuauserv & bits services."
}

# 3. Admin-Protected System & App Caches
Log "--- 3. ADMIN SYSTEM & APP CACHES ---"
foreach ($p in @(
    'C:\ProgramData\GOG.com\Galaxy\autoupdate-verified',
    'C:\ProgramData\NVIDIA Corporation\NVIDIA app\Logs',
    'C:\ProgramData\NVIDIA Corporation\CrashDumps',
    'C:\Windows\Logs',
    'C:\Windows\Temp',
    'C:\ProgramData\Microsoft\Windows\WER'
)) {
    if (Test-Path -LiteralPath $p) {
        Get-ChildItem -LiteralPath $p -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Log "Cleared contents: $p"
    }
}
foreach ($p in (@('C:\OneDriveTemp','C:\Windows\LastGood.Tmp') + $ExtraAdminPaths)) {
    if (Test-Path -LiteralPath $p) {
        Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        Log "Removed: $p"
    }
}

# 4. Windows Component Store Cleanup (DISM)
if (-not $SkipDISM) {
    Log "--- 4. DISM COMPONENT STORE CLEANUP ---"
    & dism.exe /Online /Cleanup-Image /StartComponentCleanup
}

$freeAfter = Get-FreeGB
Log ("=== ADMIN CLEANUP COMPLETE | Before: {0} GB | After: {1} GB | Net Reclaimed: +{2:N2} GB ===" -f $freeBefore, $freeAfter, ($freeAfter - $freeBefore))
