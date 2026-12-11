---
name: jig-doctor
description: "Use when diagnosing every detected jig installation for Claude Code, Codex, and Antigravity across current project and user scopes, plus repository profile, migration, protection, guard, rubric, README profile, and legacy state. Read-only; fixes are delegated to jig-setup, jig-update, github-sync, version-rubric, and readme."
---

# jig Doctor

Use this repository skill to diagnose the installed jig state across every supported target and scope. This skill never modifies files or settings.

## Distribution Model

Each CLI is installed on its own, but diagnosis inventories all of them before judging any one instance.

- **Claude Code plugin** is host-managed and may be enabled at project, local, user, or managed scope. Its skills are namespaced as `/jig:<skill>` and its host version is not compared with file payload tags.
- **Claude Code standalone** is a compatibility installation under `.claude/skills` or `~/.claude/skills`. A current installation has a `.jig-installation` ledger plus per-skill `.jig-provenance`; a verified legacy copy may have no ledger yet.
- **Codex plugin** is host-managed too, installed user-global through `codex plugin add jig@jig` from the same payload as the Claude Code plugin. Its skills are namespaced `jig:<skill>` and it carries no jig version stamp.
- **Codex legacy files** are the retired `.agents/skills/jig-*` installation the jig installer used to write. It still loads, but the installer no longer targets Codex; report it as a migration to the plugin, owned by `jig-update`.
- **Antigravity plugin** is a user-global installation verified by the host inventory and the official native manifest identity. Its skill names carry the same prefix as the file installations.
- **Antigravity files** use project and global rules files that carry independent managed blocks and version stamps; skill roots differ by scope.

## Installation Inventory

Use this exact contract, shared with `jig-update`. Inventory all rows before deciding that jig is absent or healthy.

<!-- jig:start installation-inventory -->
| Target | Scope | Installation evidence |
|---|---|---|
| Claude Code | project | `jig@jig` enabled in `.claude/settings.json` |
| Claude Code | local | `jig@jig` enabled in `.claude/settings.local.json` |
| Claude Code | user | `jig@jig` enabled in `~/.claude/settings.json` |
| Claude Code | managed | `jig@jig` reported at managed scope by `claude plugin list --json` |
| Claude Code standalone | project | valid `.jig-installation` or verified legacy jig skill set under `./.claude/skills` |
| Claude Code standalone | user | valid `.jig-installation` or verified legacy jig skill set under `~/.claude/skills` |
| Codex | user | `jig@jig` installed in `codex plugin list --json`, or `[plugins."jig@jig"]` in `${CODEX_HOME:-~/.codex}/config.toml` |
| Codex legacy files | project | jig managed block in `./AGENTS.md` |
| Codex legacy files | global | jig managed block in `~/.codex/AGENTS.md` |
| Antigravity plugin | user | `agy plugin list --json` lists `jig` and its reported plugin directory has a root `plugin.json` with `name: jig` and `repository: https://github.com/0x0w1/jig` |
| Antigravity files | project | jig managed block in `./GEMINI.md` |
| Antigravity files | global | jig managed block in `~/.gemini/GEMINI.md` |
<!-- jig:end installation-inventory -->

Use `scripts/inspect-claude-standalone.sh` from this skill once for each standalone root. It reports `absent`, `source-mirror`, `verified`, `legacy-unledgered`, `ledger-invalid`, `partial`, `provenance-conflict`, or `non-owned` without writing anything. Only verified and legacy-unledgered roots count as update-compatible installations; the other non-absent states are diagnostic context with an explicit finding.

## GitHub Profile

Before any `gh` command, resolve the host from `JIG_GITHUB_HOST`, local `jig.githubHost`, then `github.com`, and resolve the profile from `JIG_GITHUB_PROFILE`, then local `jig.githubProfile`. If a profile is configured, read its credential with `gh auth token --hostname <host> --user <profile>` without printing it and run every `gh` command with that credential through `GH_TOKEN` (`github.com` or `*.ghe.com`) or `GH_ENTERPRISE_TOKEN` (other hosts). Verify `gh api user --jq .login` matches the profile. Do not use `gh auth switch`; fall back to the globally active account only when neither the environment nor local config selects a profile.

## Checks

1. **Complete installation inventory**: inspect all twelve rows in the shared contract, regardless of which agent invoked the skill.
   - Use `claude plugin list --json` as the primary plugin inventory. Use project, local, and user settings as fallback and to prove those exact scopes; an unscoped text match proves only that the plugin exists. Report host-managed version data without comparing it with file payload tags. If the CLI and every settings source are unavailable, mark only that plugin inventory as skipped.
   - Run the standalone inspector for both project and user roots. `non-owned` means an ordinary user skill root and is not a jig defect. `source-mirror` means the jig repository's development copy and is not an installed payload. Report `legacy-unledgered`, `ledger-invalid`, `partial`, and `provenance-conflict` distinctly; the latter three belong to `jig-update` but must remain untouched by doctor.
   - Detect the Codex plugin from the Codex configuration, not from this repository: `codex plugin list --json` when the CLI is available, otherwise `[plugins."jig@jig"]` in `${CODEX_HOME:-~/.codex}/config.toml`. It installs user-global, so there is one row and it is unrelated to which directory is current. Report `enabled = false` as installed but disabled.
   - Inspect `agy plugin list --json` for the official native plugin and report its enabled state. Report a same-name plugin without matching manifest identity separately.
   - Detect Codex legacy files and Antigravity project/global independently from each rules file's own jig managed block. File existence alone is not installation evidence. Read the version and `skills=` from that same block; a stamp without `skills=` means the full default set.
   - Skill roots are target- and scope-specific: project Antigravity and Codex legacy files use `./.agents/skills`, global Codex legacy files use `~/.agents/skills`, and global Antigravity uses `~/.gemini/config/skills`. Shared project files do not merge the two rules-file instances.
2. **Version and selection, per instance**: resolve the latest release tag once (`gh api repos/0x0w1/jig/releases/latest --jq .tag_name`) and report each detected instance independently.
   - Claude Code plugin: host-managed version and plugin-managed selection.
   - Claude Code standalone: ledger `version` and exact `<manifest skill>=<directory>` mappings. A verified legacy root has unknown version and selection until its first successful `jig-update`; do not claim it is current.
   - Codex plugin: host-managed, like the Claude Code plugin. It reports no jig version; never guess one and never compare it with a file payload tag.
   - Codex legacy files and Antigravity: that instance's rules-file stamp and `skills=` selection. Never reuse the first stamp found for another target or scope.
3. **Drift and provenance, per instance**:
   - Plugins are updated by their host; verify enabled state but do not compare plugin files.
   - For each versioned file installation, read that version's `dist/files.tsv`. A missing catalog means the release shipped `SKILL.md` only. Compare every selected payload path and report missing and mismatched files separately. `main`, `custom`, and unknown versions cannot prove fixed-payload drift.
   - Antigravity payload path: `dist/antigravity/.agents/skills/jig-<skill>/<path>`. Codex legacy files were installed from the retired `dist/codex/` tree, whose content was identical, so compare them against the Antigravity path for any release that no longer ships `dist/codex/`. Resolve the installed root from the inventory row rather than assuming project scope.
   - Standalone unprefixed mappings such as `github-sync=github-sync` compare with the plugin payload. Prefixed mappings such as `github-sync=jig-github-sync` compare with the prefixed Antigravity payload. Before comparing content, require the ledger mapping, skill directory, `SKILL.md`, and exact `.jig-provenance` to agree; use the inspector status as the finding category.
   - A payload mismatch is drift. A missing selected file is a partial installation. A file the payload does not list is a leftover. Report leftovers without deleting them; only `jig-update` may remove one, with confirmation.
4. **Pending migrations, per versioned instance**: for each installed version behind latest, read every newer release note (`gh release view <tag> --repo 0x0w1/jig`), then merge and de-duplicate the needed items while retaining the affected target/scope list.
   - Count **line-anchored markers only** (`^<!-- jig:start migration-auto -->$` and `^<!-- jig:start migration-manual -->$`); notes often name these markers in prose, and a substring search would count those mentions as blocks.
   - Report the counts and quote the manual items in full; those need a human decision and are what makes a release `major`.
   - Do not evaluate whether an item was already applied and never run one. `jig-update` owns execution.
   - Skip this check when an instance has no installed version or is already latest.

Checks 5–10 diagnose repository state, not global installation state. Run them only when the current directory is a Git worktree and at least one project-scoped jig instance belongs to that repository. A user/global-only inventory must not turn whichever directory happens to be current into the diagnostic target; report repository checks as not applicable instead.
5. **Branch protection** (optional feature — absence is not automatically a defect): `gh api repos/<owner>/<repo>/branches/<branch>/protection` for `main` and `develop`. jig guarantees exactly two things, so those are the only two this check judges: `allow_force_pushes.enabled == false` and `allow_deletions.enabled == false`. Required pull-request reviews, required status checks, push restrictions, and admin enforcement are the repository's own; they are reported as present and **never as drift**. Classify the response with `scripts/classify-protection.sh` from the `github-sync` skill of the same installation rather than comparing fields by eye.

   Preserve the HTTP result and body separately. Generic `404`, authentication/rate-limit errors, malformed responses, and incomplete flags are unreadable, not evidence that protection is absent.

   Read the answer before judging it:

   | Response | Meaning | Report as |
   |---|---|---|
   | `200`, classifier says `satisfied` | Protected, whether by jig's baseline or a stronger policy | OK; name any extra protections as the repository's own |
   | `200`, classifier says `needs-tightening` | A jig guarantee is missing | Finding → `github-sync`, naming only the missing guarantee |
   | `200`, classifier says `unreadable` | The response could not be judged | Report as skipped, not as a defect |
   | `403` | The plan does not include protection for this repository (a private repository on the free plan), or the profile has no admin permission | Not available — informational, **never a defect** |
   | Verified `404` / `Branch not protected`, and `git config --local --get jig.branchProtection` is `skipped` | The user declined it on this checkout | Skipped by choice — informational |
   | Verified `404` / `Branch not protected`, no recorded choice | Available but never set up | Finding → `github-sync` offers it |

   Distinguish `403` from `404`. Branch protection on a private repository requires a paid plan, so most personal projects answer `403`, and reporting that as "unprotected" turns a plan limit into a permanent red mark.

   When protection is absent for any reason, check whether a ruleset covers the branches instead: `gh api repos/<owner>/<repo>/rulesets`. A `403` here means the same plan limit — report the check as skipped. jig never creates or edits rulesets; a repository governed by one is reported as protected by a ruleset and left alone.

   Whenever the branches are not protected server-side, say in the report that the local `pre-push` guard is the only barrier left.
6. **Branch state**: after `git fetch origin --prune`, run `git rev-list --left-right --count origin/main...origin/develop`. If `main` is ahead of `develop` (left count > 0), the next release cannot fast-forward; report it.
7. **Legacy leftovers** (report existence only):
   - `.github/drafter-config.yaml`, `.github/workflows/drafter.yaml`, `.github/PULL_REQUEST_TEMPLATE.md`
   - labels `patch`, `minor`, `major`, `enhancement`, `fix`, `chore` (`gh label list`)
   - leftover backups: `find . -name "*.bak" -not -path "./.git/*"`
8. **Local pre-push guard**: inspect `.git/hooks/pre-push` and the `github-sync/assets/pre-push` source shipped in the same installation.
   - When `core.hooksPath` is configured, report that jig refuses to install into the user-managed hook directory. Do not inspect or change that directory as jig-owned.
   - Missing file, or line 2 not matching `# jig:pre-push v<N>`: the guard is not installed (an unmarked file is the user's own hook — never report it as drift).
   - When the shipped source is available, a marked file that differs from it is outdated or locally modified; `github-sync` restores the exact managed source. When unavailable in a legacy payload, fall back to the marker version and required guard expressions.
   - A marked file that matches the source but is not executable is broken.
   - `.git/hooks/pre-push.jig-user-backup` is an intentional backup only while the jig hook is installed; `github-sync` restores it during uninstall.
   - Fix owner is `github-sync`; report, never modify.
   - **Native push hook** (second guard layer, project scope): run `scripts/manage-native-hooks.sh status` from the `github-sync` skill of the same installation. It is read-only and prints one line per host — `installed | not installed | entry drift | user entry | guard missing | guard drift | leftover | host not detected | invalid json | symlink | jq missing`. Everything except `installed`, `user entry`, and `host not detected` goes to `github-sync`, which re-runs the manager. `guard missing` and `guard drift` describe the clone-local guard copy at `<git common dir>/jig/guard-push.sh`, which `github-sync` restores from the payload it ships; `leftover` is an entry whose host is no longer installed. Codex is detected from the Codex configuration, so a plugin-installed Codex counts even though this repository holds no Codex stamp. Codex runs a hook only after the user trusted it in `/hooks`, and that state is not visible from outside: report `installed (trust: confirm in /hooks)` and never claim the Codex hook is active. Claude Code's copy ships inside the plugin and has no repository state to check.
9. **GitHub profile**: report whether the profile came from `JIG_GITHUB_PROFILE`, local `jig.githubProfile`, or the globally active fallback. When a profile is configured, verify its stored credential and `gh api user` identity without printing the token. A missing credential, identity mismatch, or missing local profile for a multi-account host is a `jig-setup` finding.

10. **Version rubric**: resolve the path from `JIG_VERSION_RUBRIC`, then local `jig.versionRubric`, then `.jig/versioning.md`.
   - Report the source. A path from the environment variable is session-only; say so.
   - Report the kind from the file's `> Basis:` line (`> 기준:` in a legacy rubric): adopted default or project-specific.
   - Check the two required sections. Accept either spelling: `## Decision Order` or `## 판정 순서`, and `## Grade Definitions` or `## 등급 정의`. A missing one is a contract break: `github-release` stops on it.
   - Report which spelling the file uses. Korean titles are legacy but valid, so report them as legacy, never as drift or as a defect. A file that mixes the two spellings is a contract break, because one required section is then missing under both names.
   - Check that the file is committed (`git ls-files --error-unmatch <path>`). An untracked or uncommitted rubric does not reach clones or CI, so releases grade differently for different people.
   - A missing file is information, not a defect. Fix owner is `version-rubric`.
   - Never compare the rubric with any payload: it is user-owned content, never drift.

11. **README profile**: resolve the path from `JIG_README_PROFILE`, then local `jig.readmeProfile`, then `.jig/readme.md`.
   - Report the source. A path from the environment variable is session-only; say so.
   - Report which of the four sections are present: `## Languages`, `## Sections`, `## Detail Docs`, `## Conventions`. A profile that omits one is not broken — the omitted section falls back to the skill's generic defaults — so report the gap as a fallback, never as a contract break.
   - Check that the file is committed. An uncommitted profile applies on one machine and nowhere else.
   - A missing file is the normal state for a repository that never settled one. Fix owner is `readme`, and only when the user wants a profile.
   - Never compare the profile with any payload, and never judge its prose. It is user-owned content, never drift.

## Safety Rules

- Read-only: do not modify files, settings, branches, or labels.
- Do not run the installer or any `claude plugin` command that changes state; recommend `jig-update` instead. The only shipped scripts this skill runs are its own inspector and `manage-native-hooks.sh status`, both read-only.
- Report the exact command for each recommended fix, but do not execute it.
- Never report a skill the user wrote as a jig problem. A standalone `non-owned` root is informational, not an installation or defect; jig owns only ledger/provenance-verified standalone mappings, the `jig` plugin, and `jig-` prefixed directories tied to a managed block.
- Never report the contents of `.jig/` as drift or as a jig defect. That directory is owned by the project.
- Preserve unrelated user changes.

## Procedure

1. Run the complete installation inventory first. Invoke the standalone inspector for both roots, inspect all plugin sources, and read all four Codex/Antigravity rules files. Record absent and non-owned rows separately from detected instances.
2. Resolve available tools and repository context: `command -v claude`, `gh auth status`, and, only for project-scoped instances, `git rev-parse --is-inside-work-tree` plus `gh repo view`. If a tool is unavailable, run checks that do not need it and list the skipped checks.
3. Run checks 2–4 independently for every detected instance. Run checks 5–11 once for the current repository only when the repository-state applicability rule is satisfied.
4. Compose the report. For every finding, name the fix owner:
   - version behind, drifted or partial files, invalid standalone ledger/provenance, a disabled or partial plugin at an already detected scope, or pending `migration-auto` items → `jig-update`
   - pending `migration-manual` items → `jig-update`, but only after the user decides each item
   - protection mismatch, or protection available but never set up → `github-sync` (deletions only with explicit confirmation)
   - protection unavailable on this plan, or skipped by choice → no action; do not recommend a fix for something the repository cannot have or the user declined
   - local guard (the `pre-push` hook or a native hook entry) missing, outdated, modified, or left behind → `github-sync`
   - GitHub profile missing, ambiguous, or invalid → `jig-setup`
   - version rubric missing, contract-broken, or uncommitted → `version-rubric`
   - README profile uncommitted → `readme`. A profile that is simply absent needs no fix; name it only if the user asks for one
   - branch state divergence → stop releases and reconcile manually; never force-push.

## Final Report

Write the report in the language the repository already uses for its own documents, defaulting to English.

```md
## jig Diagnostic Report

### Installation inventory
| Target | Scope | Model | Status | Version | Selection |
|---|---|---|---|---|---|
| Claude Code | project | plugin | enabled | host-managed | plugin-managed |
| Claude Code | user | standalone | verified | <ledger version> | <skill=directory mappings> |
| Codex | user | plugin | enabled | host-managed | plugin-managed |
| Antigravity plugin | user | `agy plugin list --json` lists `jig` and its reported plugin directory has a root `plugin.json` with `name: jig` and `repository: https://github.com/0x0w1/jig` |
| Antigravity files | project | managed files | current | <stamp> | <skills> |

### Drift and provenance
- <target>/<scope>: clean | missing files | drifted files | legacy-unledgered | ledger-invalid | partial | provenance-conflict

### Pending migrations
- <affected target/scopes>: auto N | manual N (items quoted in full) | none

### Branch protection (optional)
- main: OK | missing guarantee, item by item | not available (plan or permission) | skipped by choice | protected by a ruleset | unreadable
- develop: same
- Repository's own protections beyond jig's two guarantees: none | <list, reported as present, never as drift>
- When not protected: the local pre-push guard is the only barrier

### Branch state
- OK | main is N commits ahead (fast-forward release not possible)

### Legacy leftovers
- None | list of what was found

### Local guard
- pre-push: OK vN | not installed | source drift | not executable | user's own hook | blocked by core.hooksPath
- user-hook backup: none | held for uninstall restoration | orphaned
- native hook, codex: installed (trust: confirm in /hooks) | not installed | entry drift | user entry | guard missing | guard drift | leftover | host not detected | invalid json | symlink | jq missing
- native hook, antigravity: same states, without the trust note
- native hook, Claude Code: shipped in the plugin, nothing to check here

### GitHub profile
- <source>: <profile>@<host> → OK | credential missing | identity mismatch | globally active fallback

### Version rubric
- <path> (source: environment variable | local config | convention) · adopted default | project-specific · titles English | Korean (legacy) · required sections OK | missing · committed | uncommitted | file absent

### README profile
- <path> (source: environment variable | local config | convention) · sections present: <list> | falling back for: <list> · committed | uncommitted | file absent (generic defaults apply)

### Recommended actions
- <fix owner>: <command or skill>
```
