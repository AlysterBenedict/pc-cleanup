# SAFE PARAMETERIZED USER-SPACE PC CLEANUP SCRIPT
# Run ONLY after presenting audit results and receiving explicit user approval.
param(
    [Parameter(Mandatory = $true)]
    [string]$LogPath,
    [switch]$IncludeFlutterCache,
    [switch]$IncludeOldAndroidImages,
    [switch]$IncludeBrowserCaches,
    [string[]]$RemoveCondaEnvs = @(),
    [string[]]$ExtraDeletePaths = @(),
    [switch]$DryRun
)

$ErrorActionPreference = 'SilentlyContinue'
try { $null = Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Google" -Force -ErrorAction Stop | Select-Object -First 1 } catch { Write-Error "ACCESS_DENIED_SANDBOX"; exit 2 }

$sb = [System.Text.StringBuilder]::new()
function Log([string]$m) { [void]$sb.AppendLine($m); Write-Output $m }
function Get-FreeGB { [math]::Round((Get-PSDrive C).Free / 1GB, 3) }
function Get-DirBytes([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0L }
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item -or ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return 0L }
    if (-not $item.PSIsContainer) { return $item.Length }
    $sum = 0L
    $opts = [System.IO.EnumerationOptions]::new()
    $opts.RecurseSubdirectories = $true; $opts.IgnoreInaccessible = $true
    $opts.AttributesToSkip = [System.IO.FileAttributes]::ReparsePoint
    try { foreach ($f in ([System.IO.DirectoryInfo]::new($Path)).EnumerateFiles('*', $opts)) { $sum += $f.Length } } catch {}
    return $sum
}

$script:AdminNeeded = [System.Collections.Generic.List[string]]::new()
function Remove-SafePath([string]$Label, [string]$Path, [switch]$ContentsOnly) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $before = Get-DirBytes $Path
    if ($before -eq 0 -and $ContentsOnly) { return }
    if ($DryRun) {
        Log ("DRYRUN          | Would free ~{0,9:N2} MB | {1} ({2})" -f ($before/1MB), $Label, $Path)
        return
    }
    if ($ContentsOnly) {
        Get-ChildItem -LiteralPath $Path -Force | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    } else {
        Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue
    }
    $after = Get-DirBytes $Path
    $freedMB = [math]::Round(($before - $after) / 1MB, 2)
    $remMB = [math]::Round($after / 1MB, 2)
    $status = if ($after -eq 0 -and ($ContentsOnly -or -not (Test-Path -LiteralPath $Path))) { 'OK' } elseif ($freedMB -gt 0) { 'PARTIAL' } else { 'ADMIN_OR_LOCKED' }
    if ($status -ne 'OK' -and $remMB -gt 0.5 -and $Path -match '^C:\\(Windows|Program Files|ProgramData|OneDriveTemp)') {
        $script:AdminNeeded.Add("$Label ($remMB MB left) :: $Path")
    }
    Log ("{0,-15} | Freed: {1,9:N2} MB | Left: {2,8:N2} MB | {3}" -f $status, $freedMB, $remMB, $Label)
}

$U = $env:USERPROFILE; $L = $env:LOCALAPPDATA; $R = $env:APPDATA; $LL = "$U\AppData\LocalLow"
$freeBefore = Get-FreeGB
Log "=== PC CLEANUP (USER SPACE) | DryRun=$DryRun | C: Free BEFORE: $freeBefore GB ==="

# --- 1. DEV & BUILD CACHES ---
Log "`n--- TIER 1A: DEV & BUILD CACHES ---"
foreach ($item in @(
    @('pip cache', "$L\pip\cache"),
    @('Gradle caches', "$U\.gradle\caches"),
    @('Gradle wrapper dists', "$U\.gradle\wrapper\dists"),
    @('Gradle daemon', "$U\.gradle\daemon"),
    @('Gradle native', "$U\.gradle\native"),
    @('Gradle .tmp', "$U\.gradle\.tmp"),
    @('vscode-cpptools', "$L\Microsoft\vscode-cpptools"),
    @('npm-cache (Local)', "$L\npm-cache"),
    @('.npm cache', "$U\.npm"),
    @('NuGet packages', "$U\.nuget\packages"),
    @('NuGet v3-cache', "$L\NuGet\v3-cache"),
    @('uv cache', "$L\uv\cache"),
    @('Continue index', "$U\.continue\index"),
    @('Pub Cache', "$L\Pub\Cache"),
    @('Yarn Cache', "$L\Yarn\Cache"),
    @('electron Cache', "$L\electron\Cache"),
    @('MSYS2 pacman cache', 'C:\msys64\var\cache\pacman\pkg'),
    @('Codex cache', "$U\.codex\cache"),
    @('Codex .tmp', "$U\.codex\.tmp"),
    @('node-gyp', "$L\node-gyp"),
    @('Skiko cache', "$U\.skiko"),
    @('TypeScript cache', "$L\Microsoft\TypeScript"),
    @('Maven repo', "$U\.m2\repository"),
    @('Android cache', "$U\.android\cache"),
    @('matplotlib cache', "$U\.matplotlib")
)) { Remove-SafePath $item[0] $item[1] -ContentsOnly }

# Dynamic obsolete IDE versions (always keep the newest modified version!)
foreach ($ide in @(
    @{ Base="$L\Google"; Pattern='AndroidStudio*'; Label='Old Local' },
    @{ Base="$R\Google"; Pattern='AndroidStudio*'; Label='Old Roaming' },
    @{ Base="$L\JetBrains"; Pattern='IntelliJIdea*'; Label='Old Local' },
    @{ Base="$R\JetBrains"; Pattern='IntelliJIdea*'; Label='Old Roaming' }
)) {
    if (Test-Path -LiteralPath $ide.Base) {
        $dirs = Get-ChildItem -LiteralPath $ide.Base -Directory -Filter $ide.Pattern | Sort-Object LastWriteTime -Descending
        if ($dirs.Count -gt 1) {
            Log "Keeping active IDE dir: $($dirs[0].FullName)"
            $dirs | Select-Object -Skip 1 | ForEach-Object { Remove-SafePath "$($ide.Label) $($_.Name)" $_.FullName }
        }
    }
}

# VS Code / Antigravity IDE / Antigravity internal caches (never touch User/ or extensions!)
foreach ($app in @(
    @{ Name='VS Code'; Root="$R\Code"; Subs=@('CachedExtensionVSIXs','Cache','CachedData','Crashpad','GPUCache','logs','Code Cache') },
    @{ Name='Antigravity IDE'; Root="$R\Antigravity IDE"; Subs=@('CachedData','Cache','Crashpad','CachedExtensionVSIXs','GPUCache') },
    @{ Name='Antigravity'; Root="$R\Antigravity"; Subs=@('CachedExtensionVSIXs','CachedData','Crashpad','Code Cache','Cache','GrShaderCache','GPUCache','logs') }
)) {
    foreach ($sub in $app.Subs) { Remove-SafePath "$($app.Name) $sub" (Join-Path $app.Root $sub) -ContentsOnly }
}

# --- 2. PROJECT BUILD OUTPUTS (EXCLUDING UNREAL Build/ & EXCLUDING node_modules/.venv) ---
Log "`n--- TIER 1B: PROJECT BUILD OUTPUTS ---"
$projRoots = @("$U\Documents","$U\Desktop","$U\source","$U\IdeaProjects","$U\AndroidStudioProjects") | Where-Object { Test-Path -LiteralPath $_ }
$targetBuildNames = @('.next','.nuxt','.vite','.turbo','.parcel-cache','.dart_tool','.gradle','build','target','obj')
$bSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($n in $targetBuildNames) { [void]$bSet.Add($n) }

function Clean-ProjectBuilds([string]$Dir, [int]$Depth = 0) {
    if ($Depth -gt 7) { return }
    $subs = $null; try { $subs = ([System.IO.DirectoryInfo]::new($Dir)).GetDirectories() } catch { return }
    foreach ($sub in $subs) {
        if ($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
        if ($sub.Name -in @('.git','node_modules','.venv','venv')) { continue }
        if ($bSet.Contains($sub.Name)) {
            if ($sub.Name -ieq 'build' -and (Get-ChildItem -LiteralPath $Dir -Filter '*.uproject' -File | Select-Object -First 1)) { continue }
            $ok = $true
            if ($sub.Name.ToLower() -in @('build','target','obj')) {
                $ok = $false
                foreach ($m in @('package.json','build.gradle','build.gradle.kts','settings.gradle','settings.gradle.kts','pubspec.yaml','Cargo.toml','pom.xml','CMakeLists.txt')) {
                    if (Test-Path (Join-Path $Dir $m)) { $ok = $true; break }
                }
                if (-not $ok -and (Get-ChildItem -LiteralPath $Dir -Include '*.csproj','*.sln' -File | Select-Object -First 1)) { $ok = $true }
            }
            if ($ok) {
                if ((Get-DirBytes $sub.FullName) -ge 5MB) {
                    Remove-SafePath ("Build: " + ($sub.FullName -replace [regex]::Escape($U), '~')) $sub.FullName
                }
                continue
            }
        }
        Clean-ProjectBuilds -Dir $sub.FullName -Depth ($Depth + 1)
    }
}
foreach ($pr in $projRoots) { Clean-ProjectBuilds -Dir $pr -Depth 0 }

# --- 3. SYSTEM, GPU, LAUNCHER & APP CACHES ---
Log "`n--- TIER 1C: GPU, LAUNCHER & APP CACHES (Browser caches preserved unless -IncludeBrowserCaches) ---"
foreach ($item in @(
    @('NVIDIA Local DXCache', "$L\NVIDIA\DXCache"),
    @('NVIDIA LocalLow DXCache', "$LL\NVIDIA\DXCache"),
    @('NVIDIA GLCache', "$L\NVIDIA\GLCache"),
    @('DirectX D3DSCache', "$L\D3DSCache"),
    @('Intel ShaderCache', "$LL\Intel\ShaderCache"),
    @('lm-studio-updater', "$L\lm-studio-updater"),
    @('SquirrelTemp', "$L\SquirrelTemp"),
    @('GoogleUpdater crx_cache', "$L\Google\GoogleUpdater\crx_cache"),
    @('antigravity-updater', "$L\antigravity-updater"),
    @('Teams LocalCache', "$L\Packages\MSTeams_8wekyb3d8bbwe\LocalCache"),
    @('Steam htmlcache', "$L\Steam\htmlcache"),
    @('Steam appcache', 'C:\Program Files (x86)\Steam\appcache'),
    @('Steam shadercache', 'C:\Program Files (x86)\Steam\steamapps\shadercache'),
    @('User Temp', $env:TEMP),
    @('CrashDumps', "$L\CrashDumps"),
    @('INetCache', "$L\Microsoft\Windows\INetCache"),
    @('WER User', "$L\Microsoft\Windows\WER"),
    @('VN cache', "$L\VN\VN\cache"),
    @('EpicGamesLauncher Logs', "$L\EpicGamesLauncher\Saved\Logs"),
    @('Ubisoft patch', 'C:\ProgramData\Ubisoft\Ubisoft Game Launcher\patch'),
    @('Ubisoft cache', 'C:\ProgramData\Ubisoft\Ubisoft Game Launcher\cache'),
    @('NVIDIA App ota-artifacts', 'C:\ProgramData\NVIDIA Corporation\NVIDIA app\UpdateFramework\ota-artifacts'),
    @('GOG Galaxy webcache', 'C:\ProgramData\GOG.com\Galaxy\webcache'),
    @('GOG Galaxy logs', 'C:\ProgramData\GOG.com\Galaxy\logs')
)) { Remove-SafePath $item[0] $item[1] -ContentsOnly }

# Dynamic Google App old rollbacks (keep latest & profiles)
if (Test-Path -LiteralPath "$L\Google\Google") {
    Get-ChildItem -LiteralPath "$L\Google\Google" -Directory -Filter 'previous_for_*' | ForEach-Object {
        Remove-SafePath "Google old $($_.Name)" $_.FullName
    }
}
# Dynamic Squirrel old app versions (keep newest app-*!)
foreach ($sq in @(@('GitHubDesktop', "$L\GitHubDesktop"), @('MongoDBCompass', "$L\MongoDBCompass"))) {
    if (Test-Path -LiteralPath $sq[1]) {
        $apps = Get-ChildItem -LiteralPath $sq[1] -Directory -Filter 'app-*' | Sort-Object LastWriteTime -Descending
        if ($apps.Count -gt 1) {
            Log "Keeping active $($sq[0]): $($apps[0].Name)"
            $apps | Select-Object -Skip 1 | ForEach-Object { Remove-SafePath "$($sq[0]) old $($_.Name)" $_.FullName }
        }
        Remove-SafePath "$($sq[0]) packages" (Join-Path $sq[1] 'packages') -ContentsOnly
    }
}
# Browser caches ONLY if explicitly requested
if ($IncludeBrowserCaches) {
    foreach ($br in @(@('Edge', "$L\Microsoft\Edge\User Data"), @('Chrome', "$L\Google\Chrome\User Data"))) {
        if (Test-Path -LiteralPath $br[1]) {
            Get-ChildItem -LiteralPath $br[1] -Directory | Where-Object { $_.Name -match '^(Default|Profile \d+)$' } | ForEach-Object {
                foreach ($sub in @('Cache\Cache_Data','Code Cache','GPUCache','Service Worker\CacheStorage')) {
                    Remove-SafePath "$($br[0]) $($_.Name) $sub" (Join-Path $_.FullName $sub) -ContentsOnly
                }
            }
        }
    }
}
if (-not $DryRun) {
    Get-ChildItem -LiteralPath "$L\Microsoft\Windows\Explorer" -Filter 'thumbcache_*.db' -Force | Remove-Item -Force -ErrorAction SilentlyContinue
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
}

# --- 4. TIER 2 (DEFAULT USER PREFERENCE: FLUTTER BIN CACHE) ---
if ($IncludeFlutterCache) {
    Log "`n--- TIER 2 (SELECTED): FLUTTER BIN CACHE ---"
    Remove-SafePath 'Flutter bin cache' 'C:\flutter\bin\cache' -ContentsOnly
}

# --- 5. TIER 3: UNREFERENCED OLD ANDROID SYSTEM IMAGES ---
if ($IncludeOldAndroidImages -and (Test-Path -LiteralPath "$L\Android\Sdk\system-images")) {
    Log "`n--- TIER 3 (SELECTED): UNREFERENCED ANDROID SDK SYSTEM IMAGES ---"
    $activeRefs = @()
    if (Test-Path -LiteralPath "$U\.android\avd") {
        $activeRefs = Get-ChildItem -LiteralPath "$U\.android\avd" -Filter 'config.ini' -Recurse -Depth 2 | ForEach-Object {
            Select-String -Path $_.FullName -Pattern 'image\.sysdir' | ForEach-Object { $_.Line }
        }
    }
    $refText = ($activeRefs -join ' ')
    Log "Active AVD references: $refText"
    if ($refText) {
        Get-ChildItem -LiteralPath "$L\Android\Sdk\system-images" -Directory | ForEach-Object {
            if ($refText -notmatch [regex]::Escape($_.Name)) {
                Remove-SafePath "Unreferenced Android SDK image $($_.Name)" $_.FullName
            } else {
                Log "KEEP (active AVD) | $($_.Name)"
            }
        }
    } else {
        Log "WARN: No active AVD config.ini references found; skipping system-images removal for safety."
    }
}

# --- 6. EXTRA AUDIT-APPROVED ORPHANS / REMNANTS ---
if ($ExtraDeletePaths.Count -gt 0) {
    Log "`n--- APPROVED UNINSTALLED LEFTOVERS & EXTRA PATHS ---"
    foreach ($ep in $ExtraDeletePaths) { Remove-SafePath "Approved: $ep" $ep }
}

# --- 7. CONDA CLEAN & EXPLICITLY APPROVED ENV REMOVALS ---
$conda = "$U\anaconda3\Scripts\conda.exe"
if (Test-Path -LiteralPath $conda) {
    Log "`n--- CONDA MAINTENANCE ---"
    foreach ($envName in $RemoveCondaEnvs) {
        if ($envName -eq 'base') { Log "SAFETY SKIP: Never remove base env."; continue }
        if ($DryRun) { Log "DRYRUN: Would remove conda env $envName" }
        else {
            & $conda env remove -n $envName -y 2>&1 | Out-String | ForEach-Object { Log $_.Trim() }
            $envDir = "$U\anaconda3\envs\$envName"
            if (Test-Path -LiteralPath $envDir) { Remove-SafePath "Conda leftover $envName" $envDir }
        }
    }
    if (-not $DryRun) {
        & $conda clean --all --yes 2>&1 | Out-String | ForEach-Object { Log $_.Trim() }
    }
}

$freeAfter = Get-FreeGB
Log ("`n=== USER CLEANUP COMPLETE | Before: {0} GB | After: {1} GB | Net Reclaimed: +{2:N2} GB ===" -f $freeBefore, $freeAfter, ($freeAfter - $freeBefore))
$sb.ToString() | Out-File -FilePath $LogPath -Encoding utf8
