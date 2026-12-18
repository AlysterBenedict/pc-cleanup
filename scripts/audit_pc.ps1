# READ-ONLY IN-DEPTH WINDOWS PC AUDIT SCRIPT (Zero files modified or deleted)
param(
    [Parameter(Mandatory = $true)]
    [string]$OutDir
)

$ErrorActionPreference = 'SilentlyContinue'
# Preflight access check (fails fast in restricted sandbox without partial output)
try { $null = Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Google" -Force -ErrorAction Stop | Select-Object -First 1 } catch { Write-Error "ACCESS_DENIED_SANDBOX"; exit 2 }

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

function Get-DirStats([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item -or ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return $null }
    if (-not $item.PSIsContainer) {
        return [PSCustomObject]@{ Path = $Path; Bytes = $item.Length; Files = 1; LastWrite = $item.LastWriteTime }
    }
    $sum = 0L; $count = 0L
    $opts = [System.IO.EnumerationOptions]::new()
    $opts.RecurseSubdirectories = $true; $opts.IgnoreInaccessible = $true
    $opts.AttributesToSkip = [System.IO.FileAttributes]::ReparsePoint
    try {
        foreach ($f in ([System.IO.DirectoryInfo]::new($Path)).EnumerateFiles('*', $opts)) {
            $sum += $f.Length; $count++
        }
    } catch {}
    return [PSCustomObject]@{ Path = $Path; Bytes = $sum; Files = $count; LastWrite = $item.LastWriteTime }
}

function Fmt-MB([long]$Bytes) { [math]::Round($Bytes / 1MB, 2) }

function Report-List([string]$Title, [array]$Targets) {
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("=== $Title ===")
    $results = foreach ($t in $Targets) {
        $s = Get-DirStats $t.Path
        if ($s -and ($s.Bytes -gt 0 -or $s.Files -gt 0)) {
            [PSCustomObject]@{
                Category = $t.Category
                SizeMB   = Fmt-MB $s.Bytes
                Files    = $s.Files
                LastMod  = $s.LastWrite.ToString('yyyy-MM-dd')
                Path     = $t.Path
            }
        }
    }
    [void]$sb.AppendLine(($results | Sort-Object SizeMB -Descending | Format-Table -AutoSize | Out-String -Width 300))
    $tot = ($results | Measure-Object -Property SizeMB -Sum).Sum
    [void]$sb.AppendLine(("Subtotal {0}: {1:N2} MB ({2:N2} GB)" -f $Title, $tot, ($tot / 1024)))
    return $sb.ToString()
}

$U = $env:USERPROFILE; $L = $env:LOCALAPPDATA; $R = $env:APPDATA; $LL = Join-Path $U 'AppData\LocalLow'

# ==================== PART 1: DRIVES, SYSTEM, DEV & APP CACHES ====================
$p1 = [System.Text.StringBuilder]::new()
[void]$p1.AppendLine("=== DRIVES ===")
$drives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -ne $null -and $_.Name.Length -eq 1 } | ForEach-Object {
    $tot = $_.Used + $_.Free
    [PSCustomObject]@{
        Drive   = $_.Name
        TotalGB = [math]::Round($tot / 1GB, 2)
        UsedGB  = [math]::Round($_.Used / 1GB, 2)
        FreeGB  = [math]::Round($_.Free / 1GB, 2)
        FreePct = if ($tot -gt 0) { [math]::Round(($_.Free / $tot) * 100, 1) } else { 0 }
    }
}
[void]$p1.AppendLine(($drives | Format-Table -AutoSize | Out-String -Width 160))

$sysTargets = @(
    @{ Category='User Temp'; Path=$env:TEMP }
    @{ Category='Windows Temp'; Path='C:\Windows\Temp' }
    @{ Category='Windows Update Cache'; Path='C:\Windows\SoftwareDistribution\Download' }
    @{ Category='Windows Logs'; Path='C:\Windows\Logs' }
    @{ Category='Windows LastGood.Tmp'; Path='C:\Windows\LastGood.Tmp' }
    @{ Category='Windows Minidump'; Path='C:\Windows\Minidump' }
    @{ Category='Windows MEMORY.DMP'; Path='C:\Windows\MEMORY.DMP' }
    @{ Category='Windows WinSxS (DISM)'; Path='C:\Windows\WinSxS' }
    @{ Category='Windows.old'; Path='C:\Windows.old' }
    @{ Category='WER ProgramData'; Path='C:\ProgramData\Microsoft\Windows\WER' }
    @{ Category='WER User'; Path="$L\Microsoft\Windows\WER" }
    @{ Category='CrashDumps'; Path="$L\CrashDumps" }
    @{ Category='DirectX D3DSCache'; Path="$L\D3DSCache" }
    @{ Category='Explorer Thumbnails'; Path="$L\Microsoft\Windows\Explorer" }
    @{ Category='INetCache'; Path="$L\Microsoft\Windows\INetCache" }
    @{ Category='C:\tmp'; Path='C:\tmp' }
    @{ Category='C:\OneDriveTemp'; Path='C:\OneDriveTemp' }
    @{ Category='C:\DRIVER (PREF: SKIP)'; Path='C:\DRIVER' }
    @{ Category='C:\Windows\Installer (PROTECTED)'; Path='C:\Windows\Installer' }
    @{ Category='ProgramData Package Cache (PROTECTED)'; Path='C:\ProgramData\Package Cache' }
    @{ Category='Recycle Bin'; Path='C:\$Recycle.Bin' }
)
[void]$p1.AppendLine((Report-List 'SYSTEM & TEMP JUNK' $sysTargets))

$devTargets = @(
    @{ Category='pip cache'; Path="$L\pip\cache" }
    @{ Category='npm cache (Local)'; Path="$L\npm-cache" }
    @{ Category='npm dotfolder'; Path="$U\.npm" }
    @{ Category='pnpm store'; Path="$L\pnpm\store" }
    @{ Category='Yarn Cache'; Path="$L\Yarn\Cache" }
    @{ Category='Bun Cache'; Path="$U\.bun\install\cache" }
    @{ Category='node-gyp'; Path="$L\node-gyp" }
    @{ Category='TypeScript cache'; Path="$L\Microsoft\TypeScript" }
    @{ Category='vscode-cpptools'; Path="$L\Microsoft\vscode-cpptools" }
    @{ Category='uv cache'; Path="$L\uv\cache" }
    @{ Category='Anaconda pkgs (conda clean)'; Path="$U\anaconda3\pkgs" }
    @{ Category='Anaconda envs (INFO)'; Path="$U\anaconda3\envs" }
    @{ Category='Gradle caches'; Path="$U\.gradle\caches" }
    @{ Category='Gradle wrapper dists'; Path="$U\.gradle\wrapper\dists" }
    @{ Category='Gradle daemon'; Path="$U\.gradle\daemon" }
    @{ Category='Gradle native'; Path="$U\.gradle\native" }
    @{ Category='Maven repository'; Path="$U\.m2\repository" }
    @{ Category='Android cache'; Path="$U\.android\cache" }
    @{ Category='Android AVDs (INFO)'; Path="$U\.android\avd" }
    @{ Category='Android SDK system-images'; Path="$L\Android\Sdk\system-images" }
    @{ Category='Pub Cache (Dart/Flutter)'; Path="$L\Pub\Cache" }
    @{ Category='Flutter bin cache (TIER 2 DEFAULT)'; Path='C:\flutter\bin\cache' }
    @{ Category='NuGet packages'; Path="$U\.nuget\packages" }
    @{ Category='NuGet v3-cache'; Path="$L\NuGet\v3-cache" }
    @{ Category='MSYS2 pacman cache'; Path='C:\msys64\var\cache\pacman\pkg' }
    @{ Category='Cargo registry cache'; Path="$U\.cargo\registry\cache" }
    @{ Category='Go build cache'; Path="$L\go-build" }
    @{ Category='electron Cache'; Path="$L\electron\Cache" }
    @{ Category='Continue index'; Path="$U\.continue\index" }
    @{ Category='Skiko cache'; Path="$U\.skiko" }
    @{ Category='Codex cache'; Path="$U\.codex\cache" }
    @{ Category='Codex .tmp'; Path="$U\.codex\.tmp" }
    @{ Category='VS Code Caches'; Path="$R\Code\CachedExtensionVSIXs" }
    @{ Category='VS Code Cache'; Path="$R\Code\Cache" }
    @{ Category='VS Code CachedData'; Path="$R\Code\CachedData" }
    @{ Category='Antigravity IDE CachedData'; Path="$R\Antigravity IDE\CachedData" }
    @{ Category='Antigravity IDE Cache'; Path="$R\Antigravity IDE\Cache" }
    @{ Category='Antigravity CachedExtensionVSIXs'; Path="$R\Antigravity\CachedExtensionVSIXs" }
    @{ Category='Antigravity CachedData'; Path="$R\Antigravity\CachedData" }
    @{ Category='Antigravity Cache'; Path="$R\Antigravity\Cache" }
    @{ Category='JetBrains Local'; Path="$L\JetBrains" }
    @{ Category='JetBrains Roaming'; Path="$R\JetBrains" }
    @{ Category='Google Local'; Path="$L\Google" }
    @{ Category='Google Roaming'; Path="$R\Google" }
    @{ Category='Docker Data (TIER 3)'; Path="$L\Docker" }
    @{ Category='UnrealEngine Common (PREF: SKIP)'; Path="$L\UnrealEngine\Common" }
    @{ Category='LM Studio (PREF: DO NOT DELETE)'; Path="$U\.lmstudio" }
    @{ Category='Playwright (PREF: SKIP)'; Path="$L\ms-playwright" }
    @{ Category='User .cache (PREF: SKIP)'; Path="$U\.cache" }
    @{ Category='gensim-data (PREF: SKIP)'; Path="$U\gensim-data" }
)
[void]$p1.AppendLine((Report-List 'DEV & BUILD CACHES' $devTargets))

$appCacheTargets = @(
    @{ Category='NVIDIA DXCache'; Path="$L\NVIDIA\DXCache" }
    @{ Category='NVIDIA LocalLow DXCache'; Path="$LL\NVIDIA\DXCache" }
    @{ Category='NVIDIA GLCache'; Path="$L\NVIDIA\GLCache" }
    @{ Category='NVIDIA App OTA Artifacts'; Path='C:\ProgramData\NVIDIA Corporation\NVIDIA app\UpdateFramework\ota-artifacts' }
    @{ Category='NVIDIA App Logs'; Path='C:\ProgramData\NVIDIA Corporation\NVIDIA app\Logs' }
    @{ Category='NVIDIA CrashDumps'; Path='C:\ProgramData\NVIDIA Corporation\CrashDumps' }
    @{ Category='Intel ShaderCache'; Path="$LL\Intel\ShaderCache" }
    @{ Category='Ubisoft patch'; Path='C:\ProgramData\Ubisoft\Ubisoft Game Launcher\patch' }
    @{ Category='Ubisoft cache'; Path='C:\ProgramData\Ubisoft\Ubisoft Game Launcher\cache' }
    @{ Category='GOG Galaxy autoupdate'; Path='C:\ProgramData\GOG.com\Galaxy\autoupdate-verified' }
    @{ Category='GOG Galaxy webcache'; Path='C:\ProgramData\GOG.com\Galaxy\webcache' }
    @{ Category='GOG Galaxy logs'; Path='C:\ProgramData\GOG.com\Galaxy\logs' }
    @{ Category='Teams LocalCache'; Path="$L\Packages\MSTeams_8wekyb3d8bbwe\LocalCache" }
    @{ Category='Steam htmlcache'; Path="$L\Steam\htmlcache" }
    @{ Category='Steam appcache'; Path='C:\Program Files (x86)\Steam\appcache' }
    @{ Category='Steam shadercache'; Path='C:\Program Files (x86)\Steam\steamapps\shadercache' }
    @{ Category='SquirrelTemp'; Path="$L\SquirrelTemp" }
    @{ Category='lm-studio-updater'; Path="$L\lm-studio-updater" }
    @{ Category='antigravity-updater'; Path="$L\antigravity-updater" }
    @{ Category='GoogleUpdater crx_cache'; Path="$L\Google\GoogleUpdater\crx_cache" }
    @{ Category='VN cache'; Path="$L\VN\VN\cache" }
    @{ Category='EpicGamesLauncher Logs'; Path="$L\EpicGamesLauncher\Saved\Logs" }
)
[void]$p1.AppendLine((Report-List 'GPU, LAUNCHER & APP CACHES (BROWSER CACHES EXCLUDED PER PREFERENCE)' $appCacheTargets))

# Key dynamic breakdowns (IDE versions, Conda envs, Android AVDs/images, Squirrel apps, Google rollbacks)
foreach ($bd in @(
    @{ Title='IDE VERSIONS: AppData\Local\Google'; Path="$L\Google" }
    @{ Title='IDE VERSIONS: AppData\Roaming\Google'; Path="$R\Google" }
    @{ Title='IDE VERSIONS: AppData\Local\JetBrains'; Path="$L\JetBrains" }
    @{ Title='IDE VERSIONS: AppData\Roaming\JetBrains'; Path="$R\JetBrains" }
    @{ Title='GOOGLE ROLLBACKS: AppData\Local\Google\Google'; Path="$L\Google\Google" }
    @{ Title='SQUIRREL VERSIONS: GitHubDesktop'; Path="$L\GitHubDesktop" }
    @{ Title='SQUIRREL VERSIONS: MongoDBCompass'; Path="$L\MongoDBCompass" }
    @{ Title='CONDA ENVS'; Path="$U\anaconda3\envs" }
    @{ Title='ANDROID AVDS'; Path="$U\.android\avd" }
    @{ Title='ANDROID SDK SYSTEM IMAGES'; Path="$L\Android\Sdk\system-images" }
    @{ Title='UNREAL ENGINE LOCAL VERSIONS'; Path="$L\UnrealEngine" }
)) {
    if (Test-Path -LiteralPath $bd.Path) {
        [void]$p1.AppendLine("=== $($bd.Title) ===")
        $rows = Get-ChildItem -LiteralPath $bd.Path -Force | ForEach-Object {
            $s = Get-DirStats $_.FullName
            if ($s) { [PSCustomObject]@{ Name=$_.Name; SizeMB=(Fmt-MB $s.Bytes); LastMod=$s.LastWrite.ToString('yyyy-MM-dd') } }
        }
        [void]$p1.AppendLine(($rows | Sort-Object SizeMB -Descending | Format-Table -AutoSize | Out-String -Width 200))
    }
}

# Active AVD system-image references
if (Test-Path -LiteralPath "$U\.android\avd") {
    [void]$p1.AppendLine("=== ACTIVE AVD IMAGE REFERENCES ===")
    Get-ChildItem -LiteralPath "$U\.android\avd" -Filter 'config.ini' -Recurse -Depth 2 | ForEach-Object {
        $lines = Select-String -Path $_.FullName -Pattern 'image\.sysdir' | ForEach-Object { $_.Line }
        [void]$p1.AppendLine("$($_.Directory.Name) => $($lines -join '; ')")
    }
}

$p1.ToString() | Out-File -FilePath (Join-Path $OutDir '1_caches.txt') -Encoding utf8

# ==================== PART 2: TOP SPACE HOGS, VHDX & PROJECT BUILD ARTIFACTS ====================
$p2 = [System.Text.StringBuilder]::new()
function Top-Folders([string]$Root, [int]$TopN = 30, [int]$MinMB = 100) {
    [void]$p2.AppendLine("=== TOP FOLDERS IN $Root (>=$MinMB MB) ===")
    if (-not (Test-Path -LiteralPath $Root)) { return }
    $list = Get-ChildItem -LiteralPath $Root -Force | Where-Object { -not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) } | ForEach-Object {
        $s = Get-DirStats $_.FullName
        if ($s) {
            $mb = Fmt-MB $s.Bytes
            if ($mb -ge $MinMB) {
                [PSCustomObject]@{ SizeMB=$mb; SizeGB=[math]::Round($s.Bytes/1GB,2); LastMod=$_.LastWriteTime.ToString('yyyy-MM-dd'); Name=$_.Name }
            }
        }
    }
    [void]$p2.AppendLine(($list | Sort-Object SizeMB -Descending | Select-Object -First $TopN | Format-Table -AutoSize | Out-String -Width 220))
}

Top-Folders 'C:\' 25 100
Top-Folders $U 35 100
Top-Folders $L 35 100
Top-Folders $R 30 50
Top-Folders 'C:\ProgramData' 25 50

[void]$p2.AppendLine("=== WSL / DOCKER VHDX FILES ===")
Get-ChildItem -LiteralPath $L -Filter '*.vhdx' -Recurse -Depth 4 | ForEach-Object {
    [PSCustomObject]@{ SizeGB=[math]::Round($_.Length/1GB,2); LastMod=$_.LastWriteTime.ToString('yyyy-MM-dd'); Path=$_.FullName }
} | Sort-Object SizeGB -Descending | Format-Table -AutoSize | Out-String -Width 260 | ForEach-Object { [void]$p2.AppendLine($_) }

[void]$p2.AppendLine("=== PROJECT BUILD ARTIFACTS (UNREAL Build/ EXCLUDED) ===")
$projectRoots = @("$U\Documents","$U\Desktop","$U\source","$U\IdeaProjects","$U\AndroidStudioProjects","$U\anaconda_projects") | Where-Object { Test-Path -LiteralPath $_ }
$buildNames = @('node_modules','.next','.nuxt','.vite','.turbo','.parcel-cache','.angular','.svelte-kit','__pycache__','.pytest_cache','.mypy_cache','.ruff_cache','.gradle','build','target','obj','.dart_tool','CMakeFiles','cmake-build-debug','cmake-build-release','.venv','venv','dist','out')
$buildSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($n in $buildNames) { [void]$buildSet.Add($n) }
$found = [System.Collections.Generic.List[object]]::new()

function Scan-Projects([string]$Dir, [int]$Depth = 0) {
    if ($Depth -gt 7) { return }
    $subs = $null; try { $subs = ([System.IO.DirectoryInfo]::new($Dir)).GetDirectories() } catch { return }
    foreach ($sub in $subs) {
        if ($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
        if ($sub.Name -eq '.git') { continue }
        if ($buildSet.Contains($sub.Name)) {
            # ALWAYS exclude Unreal Engine Build/ folders (projects containing *.uproject)
            if ($sub.Name -ieq 'build' -and (Get-ChildItem -LiteralPath $Dir -Filter '*.uproject' -File | Select-Object -First 1)) { continue }
            $ambig = @('build','dist','out','obj','target')
            $ok = $true
            if ($ambig -contains $sub.Name.ToLower()) {
                $ok = $false
                foreach ($m in @('package.json','build.gradle','build.gradle.kts','settings.gradle','settings.gradle.kts','pubspec.yaml','Cargo.toml','pom.xml','CMakeLists.txt','vite.config.ts','next.config.js','next.config.mjs','tsconfig.json','pyproject.toml','setup.py')) {
                    if (Test-Path (Join-Path $Dir $m)) { $ok = $true; break }
                }
                if (-not $ok -and (Get-ChildItem -LiteralPath $Dir -Include '*.csproj','*.sln','*.vcxproj' -File | Select-Object -First 1)) { $ok = $true }
            }
            if ($ok) {
                $s = Get-DirStats $sub.FullName
                if ($s) {
                    $mb = Fmt-MB $s.Bytes
                    if ($mb -ge 5) {
                        $kind = if ($sub.Name -match '^(node_modules|\.venv|venv)$') { 'Dep/Env (PREF: SKIP)' } else { 'Build/Cache' }
                        $found.Add([PSCustomObject]@{ Kind=$kind; SizeMB=$mb; LastMod=$sub.LastWriteTime.ToString('yyyy-MM-dd'); DirName=$sub.Name; Path=$sub.FullName })
                    }
                }
                continue
            }
        }
        Scan-Projects -Dir $sub.FullName -Depth ($Depth + 1)
    }
}
foreach ($pr in $projectRoots) { Scan-Projects -Dir $pr -Depth 0 }
[void]$p2.AppendLine(($found | Sort-Object Kind, SizeMB -Descending | Format-Table -AutoSize | Out-String -Width 300))

[void]$p2.AppendLine("=== DOWNLOADS INSTALLERS / ISOS (>=50 MB) ===")
if (Test-Path -LiteralPath "$U\Downloads") {
    $dls = Get-ChildItem -LiteralPath "$U\Downloads" -Recurse -File | Where-Object {
        $_.Length -ge 50MB -and $_.Extension -match '^\.(exe|msi|msix|iso|img|cab|vsix|zip|7z|rar)$'
    } | Select-Object @{N='SizeMB';E={[math]::Round($_.Length/1MB,2)}}, @{N='LastMod';E={$_.LastWriteTime.ToString('yyyy-MM-dd')}}, FullName |
    Sort-Object SizeMB -Descending | Select-Object -First 30
    [void]$p2.AppendLine(($dls | Format-Table -AutoSize | Out-String -Width 260))
}
$p2.ToString() | Out-File -FilePath (Join-Path $OutDir '2_projects_and_spacehogs.txt') -Encoding utf8

# ==================== PART 3: INSTALLED APPS & UNINSTALLED ORPHAN INVENTORY ====================
$p3 = [System.Text.StringBuilder]::new()
$regPaths = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')
$installed = foreach ($rp in $regPaths) { Get-ItemProperty $rp | Where-Object { $_.DisplayName } | Select-Object DisplayName, Publisher, InstallLocation }
[void]$p3.AppendLine("=== INSTALLED PROGRAMS ($($installed.Count)) ===")
[void]$p3.AppendLine(($installed | Sort-Object DisplayName | Format-Table -AutoSize | Out-String -Width 300))

[void]$p3.AppendLine("=== NON-MS APPX PACKAGES ===")
$appx = Get-AppxPackage | Where-Object { -not $_.IsFramework -and $_.Name -notmatch '^(Microsoft\.|Windows\.|MicrosoftWindows\.)' } | Select-Object Name
[void]$p3.AppendLine(($appx | Sort-Object Name | Format-Table -AutoSize | Out-String -Width 200))

[void]$p3.AppendLine("=== NON-WINDOWS SERVICES ===")
[void]$p3.AppendLine((Get-CimInstance Win32_Service | Where-Object { $_.PathName -and $_.PathName -notmatch 'C:\\Windows\\' } | Select-Object Name, State, PathName | Format-Table -AutoSize | Out-String -Width 300))

foreach ($loc in @('C:\Program Files','C:\Program Files (x86)',"$L\Programs",'C:\ProgramData',$R,$L,$LL)) {
    [void]$p3.AppendLine("=== SUBFOLDERS IN: $loc ===")
    if (-not (Test-Path -LiteralPath $loc)) { continue }
    $rows = Get-ChildItem -LiteralPath $loc -Directory -Force | Where-Object { -not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) } | ForEach-Object {
        $s = Get-DirStats $_.FullName
        $hasExe = [bool](Get-ChildItem -LiteralPath $_.FullName -Filter '*.exe' -File -Depth 2 | Select-Object -First 1)
        [PSCustomObject]@{ SizeMB=$(if($s){Fmt-MB $s.Bytes}else{0}); LastMod=$_.LastWriteTime.ToString('yyyy-MM-dd'); HasExe=$hasExe; Name=$_.Name }
    }
    [void]$p3.AppendLine(($rows | Sort-Object Name | Format-Table -AutoSize | Out-String -Width 200))
}
$p3.ToString() | Out-File -FilePath (Join-Path $OutDir '3_installed_and_folders.txt') -Encoding utf8

Write-Output "AUDIT COMPLETE. Reports written to: $OutDir"
