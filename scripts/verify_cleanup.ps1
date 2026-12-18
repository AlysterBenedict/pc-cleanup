# POST-CLEANUP DISK SPACE, DEV TOOLS & PRESERVED ITEMS VERIFICATION
$ErrorActionPreference = 'SilentlyContinue'
try { $null = Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Google" -Force -ErrorAction Stop | Select-Object -First 1 } catch { Write-Error "ACCESS_DENIED_SANDBOX"; exit 2 }

$U = $env:USERPROFILE; $L = $env:LOCALAPPDATA

Write-Output "=== DISK SPACE ==="
$d = Get-PSDrive C
$tot = [math]::Round(($d.Used + $d.Free)/1GB, 2)
$used = [math]::Round($d.Used/1GB, 2)
$free = [math]::Round($d.Free/1GB, 2)
$pct = [math]::Round(($d.Free / ($d.Used + $d.Free))*100, 1)
Write-Output "C:\ Total: $tot GB | Used: $used GB | Free: $free GB ($pct% free)"

Write-Output "`n=== DEV TOOLS HEALTH CHECK ==="
foreach ($cmd in @('git','node','npm','python','dotnet')) {
    $v = & $cmd --version 2>&1
    Write-Output ("{0,-8}: {1}" -f $cmd, ($v | Select-Object -First 1))
}
if (Test-Path -LiteralPath "$U\anaconda3\Scripts\conda.exe") {
    Write-Output "`n=== CONDA ENVS ==="
    & "$U\anaconda3\Scripts\conda.exe" env list 2>&1 | Out-String | Write-Output
}

Write-Output "=== PRESERVED ITEMS CHECK ==="
foreach ($p in @(
    @{ Name='Edge Browser Cache'; Path="$L\Microsoft\Edge\User Data\Default\Cache\Cache_Data" }
    @{ Name='Chrome Browser Cache'; Path="$L\Google\Chrome\User Data\Default\Cache\Cache_Data" }
    @{ Name='LM Studio Models'; Path="$U\.lmstudio\models" }
    @{ Name='Unreal Engine DDC'; Path="$L\UnrealEngine\Common\DerivedDataCache" }
    @{ Name='C:\DRIVER Archive'; Path='C:\DRIVER' }
    @{ Name='VN Projects'; Path="$L\VN\VN\Projects" }
)) {
    Write-Output ("{0,-28}: {1}" -f $p.Name, $(if(Test-Path -LiteralPath $p.Path){'INTACT'}else{'NOT PRESENT'}))
}
