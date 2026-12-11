# jig

<p align="center">
  <img src="resources/readme/jig-logo.png" width="160" alt="jig project logo: two cyan cerulean guides align varied inputs toward one amber result">
</p>

<p align="center">
  <a href="https://github.com/0x0w1/jig/releases/latest"><img src="https://img.shields.io/github/v/release/0x0w1/jig?style=flat-square&amp;color=009BBF" alt="Latest release"></a>
  <a href="https://github.com/0x0w1/jig/blob/main/LICENSE"><img src="https://img.shields.io/github/license/0x0w1/jig?style=flat-square&amp;color=F2B134" alt="MIT License"></a>
  <a href="#quick-start"><img src="https://img.shields.io/badge/agents-Claude_Code%20%7C%20Codex%20%7C%20Antigravity-009BBF?style=flat-square" alt="Supported agents: Claude Code, Codex, and Antigravity"></a>
</p>

**same cut, every project** — a jig holds the work so every cut lands the same. This one holds your repository procedures so every project and every AI agent CLI runs them the same way.

[한국어](README.ko.md)

[Quick Start](#quick-start) · [Skills](#skills) · [Docs](#documentation) · [Updating](#updating) · [License](#license)

## What This Is

Using AI agents (Claude Code, Codex, Antigravity CLI) across side projects means re-explaining branch rules, commit rules, and release procedures to every project and every agent. jig installs one procedure source into any agent environment, then keeps every installation current and diagnosable. What a rules file can only ask for, jig grades, enforces, and versions.

- The release grade is decided once instead of re-argued at every release
- A force push fails at the command and `main` moves only two ways, so nothing rests on remembering the rule
- One command shows which repositories fell behind, and brings them all forward together

Supported: **Claude Code** (recommended), **Codex**, **Antigravity CLI**

## Quick Start

![jig quick start: install into one CLI, run jig-setup for profile, rubric, branch convergence and a check, verify with jig-doctor, then work through develop-task-flow and github-release](resources/readme/quick-start.svg)

You need a git repository, plus `curl` or `wget` for Antigravity. A `gh` login is required to converge GitHub settings, but not to install the skills.

### 1. Install — pick the one CLI you use

**Claude Code** — run inside a session. The plugin host manages install, update, and removal.

```text
/plugin marketplace add 0x0w1/jig
/plugin install jig@jig
```

**Codex** — run in a terminal. It installs the same plugin, user-global.

```bash
codex plugin marketplace add 0x0w1/jig
codex plugin add jig@jig
```

**Antigravity CLI** — run the file installer from the repository root.

```bash
curl -fsSL https://raw.githubusercontent.com/0x0w1/jig/main/install.sh \
  | sh -s -- --target antigravity --scope project
```

Options, install layout, skill namespacing, and removal: [installation guide](docs/en/installation.md).

### 2. Bind the repository

Run `jig-setup` in an agent session: `/jig:jig-setup` on Claude Code, `jig:jig-setup` on Codex, `jig-setup` on Antigravity.

One run settles four things.

1. Selects and verifies the GitHub profile this repository uses (the globally active account is left alone)
2. Settles the version grading rubric and records it in `.jig/versioning.md`
3. Converges the `main` and `develop` branches through `github-sync`, and asks before setting up branch protection — optional, since GitHub allows it on public repositories and on private ones only with a paid plan
4. Checks the installation with `jig-doctor`

`github-sync` installs the tracked pre-push guard source through its shipped manager instead of asking the agent to rewrite hook code. For Codex and Antigravity file installs, it also adds a repository `PreToolUse` entry in `.codex/hooks.json` or `.agents/hooks.json`. In Codex, review the project hook in `/hooks` before trusting it. Before uninstalling jig from a project, run `github-sync` cleanup so the clone-local jig hooks are removed and any backed-up user hook is restored.

### 3. Verify

Run `/jig:jig-doctor` (`jig:jig-doctor` on Codex, `jig-doctor` on Antigravity) for a read-only inventory of every detected Claude Code, Codex, and Antigravity installation across project and user scopes, including each version, selection, drift, and standalone provenance state. Project-scoped reports also cover branch protection, the GitHub profile, and the rubric file. Anything that needs fixing is reported along with the skill that fixes it.

From there, call a skill by name or just say what you want; the agent picks it.

## Skills

Unlike a plain collection of skills, jig converges *repository state* — the branch model, branch protection, release discipline — and not only session procedures, then manages the install afterwards with `jig-update` and `jig-doctor`. One procedure source (`skills/`) is rendered into each CLI's native format: one plugin for Claude Code and Codex, and `jig-` prefixed skills for Antigravity. Antigravity can also install them as a [user-global plugin](docs/en/installation.md#native-plugin).

| Skill | Role |
|---|---|
| `develop-task-flow` | Branch, work, grade, squash merge into `develop` |
| `hotfix-flow` | Fix a released defect ahead of `develop` work |
| `github-release` | Fast-forward `develop` to `main`, tag, publish notes |
| `github-sync` | Branches, optional protection, local `pre-push` guard |
| `jig-setup` | Bind the repository to a GitHub CLI profile |
| `jig-update` | Update an installation to the latest release |
| `jig-doctor` | Read-only health check of the installation |
| `repo-hygiene` | Audit and clear branch, tag, and file debris |
| `conformance-audit` | Check the history against the procedure; CI-gateable |
| `readme` | Draft a README, or fix its drift against the code |
| `version-rubric` | Settle `patch`/`minor`/`major` in `.jig/versioning.md` |
| `rubric-scan` | Classify the project type, recommend a rubric |

The `readme` skill does not impose one README shape on every repository. It records that repository's language, section order, detail-doc boundaries, and writing conventions in `.jig/readme.md`, then follows that profile when drafting or checking the README. When no profile exists, it proposes one and writes it only after approval; see the [README skill guide](docs/en/skills/readme.md) for the full workflow.

For repositories that adopt it, jig has a **single merge flow, solo-cli**: an authorized landing squash-merges a work branch into `develop` locally and pushes directly, without a pull request. Execution follows the current request and explicitly approved repository policy; local-only limits take priority. Installing jig alone does not authorize a merge or push. See [execution scope](docs/en/skills/develop-task-flow.md#how-far-a-run-goes).

`main` moves only two ways: the release fast-forward `develop:main`, and `hotfix/<slug>:main` when a released defect has to ship ahead of the `develop` queue. Both guard layers — the git `pre-push` hook and the `PreToolUse` hook on each CLI — allow those two and refuse everything else.

Skill bodies and the rubric catalog are written in English. What a skill **produces** — reports, commit bodies, release notes, a README — follows the language that repository already uses.

## Documentation

English guides live under `docs/en/`; matching Korean guides live under `docs/ko/`. The rubric catalog remains English-only because it ships as skill payload.

- [Documentation home](docs/en/index.md): all English guides and the skill documentation entry point.
- [Skill guides](docs/en/skills/index.md): detailed workflows, safety boundaries, and diagrams for every `SKILL.md`.
- [Installation guide](docs/en/installation.md): what lands where for each CLI, installer options, skill namespacing, and removal.
- [Version rubric](docs/en/version-rubric.md): how an installed project grades `patch`/`minor`/`major` on its own terms, plus the `.jig/versioning.md` file contract.
- [Rubric catalog by project type](skills/version-rubric/rubrics/INDEX.md): 17 rubric drafts and the detection signal table `rubric-scan` uses. In English.
- [Versioning policy](docs/en/versioning.md): commentary on how jig itself grades releases. The normative source is `.jig/versioning.md`. Compatible skill improvements are `minor`; `major` requires a contract break or manual intervention.
- [GitHub repository settings](docs/en/github-repository-settings.md): what the installer applies, and how optional branch protection is decided.

## Updating

Run the `jig-update` skill. It inventories jig across Claude Code, Codex, and Antigravity in the current project and user scopes, then updates every detected installation together regardless of which agent invoked it. Claude Code inventory includes both plugin scopes and existing standalone copies under `.claude/skills` or `~/.claude/skills`. It preserves each target's selected skill set, summarizes the releases in between, and converges repository settings with `github-sync`.

```text
/jig:jig-update
```

To do it by hand instead, use what each CLI provides. On Claude Code the plugin host owns the update:

```text
/plugin marketplace update jig
/reload-plugins
```

On Codex the plugin host owns it too:

```bash
codex plugin marketplace upgrade jig
codex plugin add jig@jig
```

On Antigravity, run the install command again. The installer is idempotent and backs up changed files as `.bak`.

Existing Claude Code standalone jig skills are updated only through `jig-update`: it verifies per-skill jig provenance before touching `.claude/skills`, rejects payload paths or symlinks that escape an owned skill directory, preserves the directories already installed, and records their version and selection in `.jig-installation`. It downloads the complete payload before applying it, backs up changed files as `.bak`, and rolls the installation back if any apply step fails.

## License

This project is licensed under the terms of the MIT license.
