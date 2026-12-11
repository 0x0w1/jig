# jig Doctor

<!-- jig:skill-source-digest 3f16d65a3e3a57b122264761eb9e702e5c9eb035 -->

[한국어](../../ko/skills/jig-doctor.md) · [Skill index](index.md)

## Overview

`jig-doctor` is the read-only health check for every detected Claude Code, Codex, and Antigravity installation across project and user scopes. It inventories first, evaluates every instance independently, then diagnoses repository state only when a project-scoped installation belongs to the current Git worktree.

## When to use

Use it after setup or update, when versions or skill selections look inconsistent, before a release, or when protection, the local guard, profile, rubric, README profile, migration, or legacy state is uncertain. It never repairs findings; each finding names the owning skill.

## Invocation

- Claude Code: `/jig:jig-doctor`
- Codex: `jig:jig-doctor`
- Antigravity: `jig-doctor`

## Inventory model

The inventory covers twelve independent rows: Claude Code plugin project/local/user/managed, Claude standalone project/user, the user-global Codex plugin, Codex legacy files project/global, the user-global Antigravity plugin, and Antigravity files project/global. A rules file counts only when it contains the jig managed block, and the Codex plugin counts on Codex's own configuration rather than on anything in the repository. The native Antigravity plugin requires a matching official manifest in the directory reported by `agy plugin list --json`. A standalone root counts only when ledger/provenance or the conservative legacy identity proves ownership.

Standalone states include `verified`, `legacy-unledgered`, `ledger-invalid`, `partial`, `provenance-conflict`, `non-owned`, `source-mirror`, and `absent`. A user-authored `non-owned` root is not a jig defect.

## Workflow

```mermaid
flowchart TD
    Inventory[Inventory all twelve target/scope rows] --> Instances{Detected jig instances?}
    Instances -- No --> ReportAbsent[Report absent and skipped evidence]
    Instances -- Yes --> PerInstance[Check version, selection, drift, provenance, migrations per instance]
    PerInstance --> Project{Project-scoped instance belongs to current worktree?}
    Project -- No --> Report[Compose read-only report]
    Project -- Yes --> Repo[Check protection, branch state, legacy files, guard, profile, rubric, README profile]
    Repo --> Classify[Classify each finding]
    Classify --> Delegate[Name jig-update, github-sync, jig-setup, version-rubric, or readme]
    Delegate --> Report
```

Plugin payloads are host-managed and are not compared with file payload tags. Codex now installs the same plugin the Claude Code host does; a `.agents/skills/jig-*` Codex installation is legacy and is reported with its migration to the plugin. Versioned file installations are compared against the matching release's `dist/files.tsv`; missing files, drift, and leftovers are reported separately.

## Reads and external checks

The skill reads plugin settings, standalone ledgers/provenance, managed blocks and version stamps, release metadata, payload catalogs, Git branch relations, protection/rulesets, `.git/hooks/pre-push`, the native hook entries in `.codex/hooks.json` and `.agents/hooks.json`, local Git config, `.jig/versioning.md`, legacy release files, labels, and `.bak` leftovers. It may call `agy plugin list --json`, `gh`, `git`, the shipped standalone inspector, and `manage-native-hooks.sh status` from `github-sync`, all read-only.

## Safety and failure behavior

- Never modify files, settings, branches, labels, plugins, or installations.
- Never treat `.jig/` project content or an ordinary user skill as payload drift.
- If a tool is unavailable, run independent checks and mark only dependent checks skipped.
- Repository checks do not run for user/global-only installations in an unrelated directory.
- Protection `403` or a recorded skip is informational; it is not automatically a defect. Neither is a policy stronger than jig's two guarantees: required reviews, required checks, and push restrictions are reported as the repository's own and never as drift.

Only a verified `Branch not protected` response establishes absence. Generic 404s, authentication/rate-limit errors, and incomplete flags are reported as unreadable; the doctor changes nothing.

## Outputs and fix ownership

The report covers inventory, per-instance version/selection/drift/provenance, pending migrations, optional protection, branch divergence, legacy leftovers, local guard, profile, rubric, README profile, and recommended actions. Payload/version/provenance findings belong to `jig-update`; protection/guard to `github-sync`; profile to `jig-setup`; rubric to `version-rubric`; README profile to `readme`.

The local guard line covers both layers. The `pre-push` hook is judged by its ownership marker and a byte comparison with the shipped source. The native hook entry is judged per host by the `github-sync` status helper — `installed`, `not installed`, `entry drift`, `user entry`, `guard missing`, `guard drift`, `leftover`, `host not detected`, `invalid json`, `symlink`, `jq missing`. `guard missing` and `guard drift` describe the clone-local guard copy the entry runs; `github-sync` restores it. Codex trusts a hook only after the user reviews it in `/hooks`, which is invisible from outside, so an installed Codex entry is reported with that reminder and never as active.

Both project-owned files under `.jig/` are read the same way: resolve the path, report the source, name which sections are present, and check that the file is committed — an uncommitted one applies on one machine and nowhere else. Neither is compared against any payload, and an absent file is a normal state rather than a defect. A missing rubric still matters because `github-release` stops without one; a missing README profile only means the `readme` skill falls back to its generic defaults. Branch divergence requires manual reconciliation and never a force push.

## Related skills

- [`jig-update`](jig-update.md) repairs supported installation findings.
- [`github-sync`](github-sync.md) fixes branch protection and the local guard.
- [`jig-setup`](jig-setup.md) repairs profile or incomplete setup.
- [`version-rubric`](version-rubric.md) owns rubric creation and repair.
- [`readme`](readme.md) owns the README profile this skill reports.

## Source

- [`skills/jig-doctor/SKILL.md`](../../../skills/jig-doctor/SKILL.md)
- [`inspect-claude-standalone.sh`](../../../skills/jig-doctor/scripts/inspect-claude-standalone.sh)
