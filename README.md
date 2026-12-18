# PC Cleanup (`pc-cleanup`)

A `SKILL.md`-compatible AI coding agent skill and PowerShell toolkit for auditing and safely cleaning a Windows developer PC while preserving system stability, browser caches, local AI models, active IDEs, and Git repositories.

Works with any AI coding agent that supports `SKILL.md` skills (such as Claude Code, OpenAI Codex, Cursor, Windsurf, Gemini CLI, Antigravity, OpenCode, and others), or standalone via PowerShell.

## Install into Your Coding Agent

### Option 1: Prompt Your Agent to Install It

Paste the following prompt into your AI coding agent:

```text
Please install the `pc-cleanup` skill from https://github.com/AlysterBenedict/pc-cleanup onto my system so you can discover and use it as a skill:

1. Determine your own global skills directory (or this workspace's skills directory if I specify project-only) and clone or download https://github.com/AlysterBenedict/pc-cleanup into a `pc-cleanup` folder there (for example: `~/.agents/skills/pc-cleanup`, `~/.claude/skills/pc-cleanup`, `~/.codex/skills/pc-cleanup`, `~/.cursor/skills/pc-cleanup`, `~/.gemini/config/skills/pc-cleanup`, or a workspace `.agents/skills/pc-cleanup` folder).
2. Verify that `SKILL.md` and the `scripts/` folder (`audit_pc.ps1`, `cleanup_user.ps1`, `cleanup_docker.ps1`, `cleanup_admin.ps1`, `verify_cleanup.ps1`) are present in the installed directory.
3. Update any script paths inside your installed copy of `SKILL.md` if needed so they point to the actual `scripts/` path where you installed the skill on this machine.
4. Do NOT execute any audit or cleanup scripts during installation—simply confirm that the skill is installed and tell me how to invoke it in this agent.
```

### Option 2: Manual Installation

Clone this repository into your coding agent's global or project-local skills directory (creating parent directories if needed):

```powershell
# Generic cross-agent global location
git clone https://github.com/AlysterBenedict/pc-cleanup.git "$env:USERPROFILE\.agents\skills\pc-cleanup"

# Or project-local (workspace) location
git clone https://github.com/AlysterBenedict/pc-cleanup.git ".agents\skills\pc-cleanup"
```

Common agent skill directories:

| Agent | Global Skills Path | Workspace Skills Path |
| :--- | :--- | :--- |
| Cross-agent standard | `~/.agents/skills/pc-cleanup` | `.agents/skills/pc-cleanup` |
| Claude Code | `~/.claude/skills/pc-cleanup` | `.claude/skills/pc-cleanup` |
| OpenAI Codex | `~/.codex/skills/pc-cleanup` | `.agents/skills/pc-cleanup` |
| Cursor | `~/.cursor/skills/pc-cleanup` | `.cursor/skills/pc-cleanup` |
| Gemini CLI / Antigravity | `~/.gemini/config/skills/pc-cleanup` | `.agents/skills/pc-cleanup` |

*(If you install into a directory other than `~/.gemini/config/skills/pc-cleanup`, update the script paths in `SKILL.md` or ask your agent to point them at the installed `scripts/` folder.)*

### Loading & Running the Skill

Once installed, trigger the skill in your agent by either:
- Using the skill command if supported by your agent: `/pc-cleanup` (or `$pc-cleanup`)
- Asking in natural language: `"Clean up my PC"` or `"Audit my disk space"`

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
