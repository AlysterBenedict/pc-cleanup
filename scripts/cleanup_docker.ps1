# PRUNE ALL DOCKER VOLUMES, CONTAINERS, IMAGES & BUILD CACHE, THEN SHUT DOWN WSL FOR VHDX COMPACTION
$ErrorActionPreference = 'SilentlyContinue'
try { $null = Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Docker" -Force -ErrorAction Stop | Select-Object -First 1 } catch { Write-Error "ACCESS_DENIED_SANDBOX"; exit 2 }

$vhdx = "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx"
$dockerExe = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$dockerDesktop = 'C:\Program Files\Docker\Docker\Docker Desktop.exe'

if (Test-Path -LiteralPath $vhdx) {
    Write-Output ("docker_data.vhdx BEFORE: {0:N2} GB" -f ((Get-Item -LiteralPath $vhdx).Length / 1GB))
}

$dockerRunning = $false
if (Test-Path -LiteralPath $dockerExe) {
    & $dockerExe info 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { $dockerRunning = $true }
    elseif (Test-Path -LiteralPath $dockerDesktop) {
        Write-Output "Starting Docker Desktop to prune volumes, images, and build cache..."
        Start-Process -FilePath $dockerDesktop
        for ($i = 1; $i -le 30; $i++) {
            Start-Sleep -Seconds 3
            & $dockerExe info 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $dockerRunning = $true; break }
        }
    }
}

if ($dockerRunning) {
    Write-Output "--- Docker disk usage BEFORE ---"
    & $dockerExe system df 2>&1 | Out-String | Write-Output
    $cids = & $dockerExe ps -aq 2>$null
    if ($cids) { & $dockerExe rm -f $cids 2>&1 | Out-Null }
    & $dockerExe volume prune -a -f 2>&1 | Out-String | Write-Output
    $vids = & $dockerExe volume ls -q 2>$null
    if ($vids) { & $dockerExe volume rm -f $vids 2>&1 | Out-Null }
    & $dockerExe system prune -a --volumes -f 2>&1 | Out-String | Write-Output
    & $dockerExe builder prune -a -f 2>&1 | Out-String | Write-Output
    Write-Output "--- Docker disk usage AFTER ---"
    & $dockerExe system df 2>&1 | Out-String | Write-Output
} else {
    Write-Output "Docker daemon not running or not installed; proceeding to WSL shutdown."
}

Get-Process -Name 'Docker Desktop','com.docker.backend','com.docker.build','vpnkit' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
& wsl --shutdown 2>&1 | Out-Null
Write-Output "Docker & WSL shut down cleanly. Ready for Admin VHDX compaction (cleanup_admin.ps1)."
