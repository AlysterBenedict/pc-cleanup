---
name: pc-cleanup
description: >-
  Audits and safely cleans a Windows developer PC (temp files, build/dev caches,
  obsolete IDE versions, project build outputs, uninstalled app leftovers,
  Docker VHDX compaction, and Windows DISM cleanup) while preserving system and
  dev environment functionality. Activate whenever the user says "Clean up my PC"
  or asks to audit/clean disk space, caches, or uninstalled app folders. Always
  runs a read-only audit first and waits for explicit user approval before
  deleting anything.
---

# PC System Cleanup Manager (`pc-cleanup`)

A Windows developer PC audit and cleanup workflow tailored to a Windows developer environment and saved user preferences.

> [!CAUTION]
> **MANDATORY AUDIT-FIRST GATE:** NEVER delete, prune, or modify any file before running the read-only audit, presenting the tiered audit plan with exact paths and reclaimable sizes, and receiving **explicit user approval** (e.g., "proceed" or itemized comments).

---

## Saved User Preferences (Apply Automatically Unless Overridden)

1. **Browser Caches — DO NOT ERASE:**
   - Never delete Edge, Chrome, Brave, Firefox, or Antigravity browser caches (`Cache`, `Code Cache`, `Service Worker\CacheStorage`, `GPUCache`, shader caches).
2. **LM Studio (`~/.lmstudio`) — DO NOT DELETE:**
   - Never delete local models, extensions, or backends.
3. **Tier 1 (Default Cleanup Scope — Confirm via Audit):**
   - **Dev & Build Caches:** `pip`, `npm`, `Gradle`, `NuGet`, `uv`, `Pub`, `Yarn`, `vscode-cpptools`, `MSYS2 pacman`, `electron`, `node-gyp`, `TypeScript`, `Maven`, `.skiko`, `.continue\index`, `.codex\{cache,.tmp}`, `conda clean --all --yes`.
   - **Obsolete IDE Versions:** Dynamically detect the newest active version of `AndroidStudio*` and `IntelliJIdea*` in `AppData\Local` and `AppData\Roaming`; target **only older versions** and leave the active version untouched.
   - **IDE Internal Caches:** VS Code, Antigravity IDE, and Antigravity cache/log folders only (`Cache`, `CachedData`, `CachedExtensionVSIXs`, `Code Cache`, `Crashpad`, `GPUCache`, `logs`). Never touch `User\` settings or installed extensions.
   - **Project Build Outputs:** Android `app\build`, Flutter `build`/`.dart_tool`/`android\.gradle`, Next.js `.next`, React `build`. **Always exclude** `Build/` inside Unreal Engine projects (directories containing `*.uproject`).
   - **System, GPU, Launcher & App Caches:** NVIDIA `DXCache`/`GLCache`/OTA artifacts/logs, DirectX `D3DSCache`, Intel `ShaderCache`, Ubisoft `patch`/`cache`, GOG Galaxy `autoupdate-verified`/`webcache`/`logs`, Steam `htmlcache`/`appcache`/`shadercache`, Teams `LocalCache`, old Google `previous_for_*` rollbacks, old Squirrel `app-*` & `packages` in GitHub Desktop / MongoDB Compass (keeping the newest `app-*`), updater caches (`lm-studio-updater`, `SquirrelTemp`, `GoogleUpdater\crx_cache`, `antigravity-updater`), `VN\VN\cache` (never touch `Projects` or `custom`), Temp/Logs/CrashDumps/WER/Recycle Bin, `C:\Windows\SoftwareDistribution\Download`.
   - **Uninstalled App Leftovers:** Cross-reference `Program Files`, `Program Files (x86)`, `AppData\Local\Programs`, `ProgramData`, and `AppData\{Local,Roaming,LocalLow}` against Registry Uninstall keys, AppxPackages, Windows Services, and `PATH` before flagging any folder as orphaned.
4. **Tier 2 (Only Include These 2 by Default; Skip Others Unless Requested):**
   - **INCLUDE:** `C:\flutter\bin\cache` and `DISM /Online /Cleanup-Image /StartComponentCleanup`.
   - **SKIP by default** (report as informational/opt-in in audit): Unreal Engine `DerivedDataCache` & `Zen`, `C:\DRIVER`/`C:\drivers`, `OptGuideOnDeviceModel`, project `node_modules`/`.venv`, and ML/NLP/Playwright caches (`gensim-data`, `.cache\codex-runtimes`, `ms-playwright*`, `.cache\torch`, `.cache\huggingface`, `.u2net`, `.keras`, `nltk_data`).
5. **Tier 3 (Saved Preferences):**
   - **Docker Desktop (`docker_data.vhdx`):** Delete **all** Docker volumes, containers, images, and build cache, shut down Docker/WSL, and compact `docker_data.vhdx` via `diskpart` in the Admin step.
   - **Android AVDs & SDK System Images:** Keep active AVDs and any system image referenced in `.android\avd\*\config.ini` (`image.sysdir.*`); flag **only unreferenced old system images** for deletion.
   - **Conda Environments:** List all environments with sizes and last-modified dates during the audit; only remove specific environments the user explicitly names (never auto-remove `base` or active project environments).
   - **Old Game-Save Remnants / Old Installers in Downloads:** Include for review/deletion once confirmed.
6. **Always Protected (NEVER Delete):**
   - `C:\Windows\Installer`, `C:\ProgramData\Package Cache`, `C:\ProgramData\Microsoft\VisualStudio\Packages`, `C:\hiberfil.sys`, `C:\pagefile.sys`, active Unreal projects, `VN\VN\{Projects,custom}`, browser caches/profiles, LM Studio, databases, and Git repos.

---

## Workflow

All helper scripts live in [scripts/](./scripts/). Because auditing and cleaning paths outside the current workspace requires host filesystem/registry access, run these scripts with `BypassSandbox: true` (after verifying sandbox access per terminal rules).

### Step 1: Read-Only System Audit (Mandatory First Step)
Run [audit_pc.ps1](./scripts/audit_pc.ps1) to generate structured audit reports in an output folder (e.g., `<ArtifactDir>\scratch\pc_audit`):

```powershell
pwsh -NoProfile -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\audit_pc.ps1" -OutDir "<ArtifactDir>\scratch\pc_audit"
```

Read the generated files (`1_caches.txt`, `2_projects_and_spacehogs.txt`, `3_installed_and_folders.txt`), verify any newly discovered multi-GB folders, and present an itemized audit plan artifact (`pc_cleanup_audit_plan.md`, `UserFacing: true`, `RequestFeedback: true`) grouped into:
- **Tier 1:** Default safe cleanup (respecting saved exclusions like browser caches)
- **Tier 2:** Default selected (`C:\flutter\bin\cache`, `DISM`) vs. skipped-by-preference items
- **Tier 3:** Docker volumes/VHDX, unreferenced Android SDK system images, Conda envs list, ambiguous leftovers
- **Protected Areas** and **Total Reclaimable Space**

**STOP and wait for explicit user approval before running any cleanup script.**

---

### Step 2: Execute Approved User-Space Cleanup
After approval, run [cleanup_user.ps1](./scripts/cleanup_user.ps1) with flags matching the user's exact approval:

```powershell
pwsh -NoProfile -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\cleanup_user.ps1" `
  -LogPath "<ArtifactDir>\scratch\cleanup_user_log.txt" `
  -IncludeFlutterCache `
  -IncludeOldAndroidImages `
  -ExtraDeletePaths @("C:\path\to\verified\orphan1", "C:\path\to\verified\orphan2") `
  -RemoveCondaEnvs @()
```

Optional switches (all default to `$false` to honor saved preferences):
- `-IncludeBrowserCaches` — Only pass if user explicitly asks to clear Edge/Chrome caches.
- `-IncludeFlutterCache` — Clears `C:\flutter\bin\cache` (default user preference: ON).
- `-IncludeOldAndroidImages` — Safely parses every `.android\avd\*\config.ini` and deletes only unreferenced `Android\Sdk\system-images\*` directories (default user preference: ON).
- `-RemoveCondaEnvs @('env1','env2')` — Removes only explicitly approved Conda environments.
- `-ExtraDeletePaths @(...)` — Verified uninstalled app leftovers or ambiguous remnants approved from the audit.
- `-DryRun` — Simulates and logs what would be deleted without removing anything.

---

### Step 3: Prune Docker Volumes & Shut Down WSL (If Approved)
Run [cleanup_docker.ps1](./scripts/cleanup_docker.ps1) to delete all Docker containers, volumes, images, and build cache, then shut down Docker Desktop & WSL so `docker_data.vhdx` can be compacted:

```powershell
pwsh -NoProfile -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\cleanup_docker.ps1"
```

---

### Step 4: Admin-Elevated Cleanup (Docker VHDX Compact, Windows Update, DISM, Admin Leftovers)
Non-interactive agent shells on Windows cannot trigger UAC elevation directly. Give the user this exact command to run in an **Administrator PowerShell / Windows Terminal** window:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\cleanup_admin.ps1"
```

Pass `-SkipDockerCompact`, `-SkipDISM`, or `-ExtraAdminPaths @(...)` if needed.

---

### Step 5: Post-Cleanup Verification
Run [verify_cleanup.ps1](./scripts/verify_cleanup.ps1) to verify free disk space, dev tool health (`git`, `node`, `npm`, `python`, `dotnet`, `conda`), and that all protected/preserved items (browser caches, LM Studio, active IDEs/AVDs, active projects) remain 100% intact:

```powershell
pwsh -NoProfile -File "$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\verify_cleanup.ps1"
```

---

## Common Mistakes to Avoid
- **Never delete `C:\Users\<user>\anaconda3\pkgs` directly** — always use `conda clean --all --yes` so hard-linked packages inside active Conda environments aren't corrupted.
- **Never delete `Build/` inside an Unreal Engine project** (folders containing `*.uproject`) — UE uses `Build/` for packaging icons and platform config, unlike Gradle/React `build/` outputs.
- **Never assume `docker_data.vhdx` shrinks after `docker system prune`** — WSL2 virtual disks require `wsl --shutdown` plus Admin `diskpart compact vdisk` to return freed blocks to Windows.
- **Always check `.android\avd\*\config.ini` before deleting `Android\Sdk\system-images\*`** — guarantees the active emulator image is never removed.
