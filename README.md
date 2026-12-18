# PC Cleanup (`pc-cleanup`)

An Antigravity agent skill and PowerShell toolkit for auditing and safely cleaning a Windows developer PC while preserving system stability, browser caches, local AI models, active IDEs, and Git repositories.

## Install into Your Agent

### Option 1: Prompt Your Agent to Install It

Paste the following prompt into your Antigravity (or compatible AI coding) agent:

```text
Please install the `pc-cleanup` skill from https://github.com/AlysterBenedict/pc-cleanup onto my machine:

1. Clone or download https://github.com/AlysterBenedict/pc-cleanup into my global skills directory at `~/.gemini/config/skills/pc-cleanup` (Windows: `%USERPROFILE%\.gemini\config\skills\pc-cleanup`), or into `.agents/skills/pc-cleanup` if I ask for a workspace-only install.
2. Verify that `SKILL.md` and the `scripts/` directory (`audit_pc.ps1`, `cleanup_user.ps1`, `cleanup_docker.ps1`, `cleanup_admin.ps1`, `verify_cleanup.ps1`) are present at the target path.
3. Confirm that all script paths referenced in `SKILL.md` resolve to the installed `scripts/` directory on this machine (`$env:USERPROFILE\.gemini\config\skills\pc-cleanup\scripts\...`).
4. Do NOT run any cleanup or audit scripts during installation—just confirm once the `pc-cleanup` skill is installed and ready to invoke via `/pc-cleanup` or "Clean up my PC".
```

### Option 2: Manual Installation

Clone directly into your global Antigravity skills folder (available across all projects):

```powershell
git clone https://github.com/AlysterBenedict/pc-cleanup.git "$env:USERPROFILE\.gemini\config\skills\pc-cleanup"
```

Or clone into a specific project's workspace skills folder:

```powershell
git clone https://github.com/AlysterBenedict/pc-cleanup.git ".agents\skills\pc-cleanup"
```

### Loading & Running the Skill

Once installed, trigger the skill in your agent chat by either:
- Running `/pc-cleanup`
- Asking `"Clean up my PC"` or `"Audit my disk space"`

> **Note:** The skill enforces a mandatory read-only audit first and waits for your explicit approval before deleting anything.

## Repository Structure

- `SKILL.md` — Skill definition, saved preferences, and mandatory audit-first workflow.
- `scripts/audit_pc.ps1` — Read-only system audit generating tiered reports (`1_caches.txt`, `2_projects_and_spacehogs.txt`, `3_installed_and_folders.txt`).
- `scripts/cleanup_user.ps1` — Parameterized user-space cleanup with `-DryRun` support and preference switches.
- `scripts/cleanup_docker.ps1` — Prunes Docker containers, volumes, images, and build cache, then shuts down Docker & WSL.
- `scripts/cleanup_admin.ps1` — Elevated cleanup for `docker_data.vhdx` compaction, Windows Update cache, admin system caches, and DISM component store cleanup.
- `scripts/verify_cleanup.ps1` — Post-cleanup verification of free disk space, dev tools (`git`, `node`, `npm`, `python`, `dotnet`, `conda`), and preserved items.

## Direct Script Usage (Without an Agent)

1. Run `scripts/audit_pc.ps1 -OutDir "<output-folder>"` first and review the generated reports before deleting anything.
2. Execute `scripts/cleanup_user.ps1` with only the flags you want enabled (`-DryRun` supported).
3. Optionally run `scripts/cleanup_docker.ps1` followed by `scripts/cleanup_admin.ps1` in an Administrator PowerShell window.
4. Run `scripts/verify_cleanup.ps1` to confirm disk space reclaimed and environment health.
