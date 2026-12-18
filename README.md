# PC Cleanup (`pc-cleanup`)

An Antigravity agent skill and PowerShell toolkit for auditing and safely cleaning a Windows developer PC while preserving system stability, browser caches, local AI models, active IDEs, and Git repositories.

## Structure

- `SKILL.md` — Skill definition, saved preferences, and mandatory audit-first workflow.
- `scripts/audit_pc.ps1` — Read-only system audit generating tiered reports (`1_caches.txt`, `2_projects_and_spacehogs.txt`, `3_installed_and_folders.txt`).
- `scripts/cleanup_user.ps1` — Parameterized user-space cleanup with `-DryRun` support and preference switches.
- `scripts/cleanup_docker.ps1` — Prunes Docker containers, volumes, images, and build cache, then shuts down Docker & WSL.
- `scripts/cleanup_admin.ps1` — Elevated cleanup for `docker_data.vhdx` compaction, Windows Update cache, admin system caches, and DISM component store cleanup.
- `scripts/verify_cleanup.ps1` — Post-cleanup verification of free disk space, dev tools (`git`, `node`, `npm`, `python`, `dotnet`, `conda`), and preserved items.

## Usage

1. Always run `scripts/audit_pc.ps1` first and review the generated reports before deleting anything.
2. Execute `scripts/cleanup_user.ps1` with only the flags you want enabled (`-DryRun` supported).
3. Optionally run `scripts/cleanup_docker.ps1` followed by `scripts/cleanup_admin.ps1` in an Administrator PowerShell window.
4. Run `scripts/verify_cleanup.ps1` to confirm disk space reclaimed and environment health.
