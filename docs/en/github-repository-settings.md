# GitHub Repository Settings

[한국어](../ko/github-repository-settings.md)

This document describes what `install.sh` (for Antigravity CLI) does on GitHub. Claude Code and Codex install as plugins and never go through the installer, so profile selection and convergence happen afterwards through `/jig:jig-setup` and `jig:jig-setup`.

Installing jig skills in project scope needs no GitHub profile. Installing without one only skips the GitHub repository settings sync; the installed `jig-setup` sets `JIG_GITHUB_PROFILE` or the local `jig.githubProfile` later. A profile's credential is passed per command through the environment and never changes the globally active account.

## Repository Rules

- Ordinary work starts from the current `origin/develop` on a `feature/*`, `fix/*`, or `chore/*` branch, and is finished by merging into `develop` locally with `git merge --squash` and pushing. No pull requests.
- Squash commit subjects on `develop` use a conventional prefix (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`, `ci:`).
- A release runs only when the user asks for one. It promotes `develop` to `main` with `git push origin develop:main` (fast-forward only), then creates the `vX.Y.Z` tag and the GitHub release from the CLI. No release PR, no `release/*` branch, no release-drafter.
- If a release request contains code, configuration, documentation, generated `dist`, or installer changes not yet merged into `develop`, the release stops and the ordinary work flow is completed first.

## What install.sh Applies

`install.sh --target antigravity --scope project` installs the agent skill and rules files first. It attempts the GitHub work below only when a profile was already provided.

- Selecting the GitHub CLI account:
  - The profile resolves in order: `--github-profile` → `JIG_GITHUB_PROFILE` → local `jig.githubProfile`.
  - `--github-account` and `JIG_GITHUB_ACCOUNT` remain supported aliases.
  - If the given account is unknown to `gh`, it runs `gh auth login`.
  - It reads the credential with `gh auth token --user <profile>` and passes it to each `gh` command only. The token is never printed or written to a file.
  - A GitHub Enterprise host is set with `--github-host` or `JIG_GITHUB_HOST`.
- Local git user:
  - With `--configure-git-user` it prompts for `user.name` and `user.email` and stores them in `git config --local`.
  - With `--git-user-name` and `--git-user-email`, or `JIG_GIT_USER_NAME` and `JIG_GIT_USER_EMAIL`, it stores them non-interactively.
- Repository context:
  - `gh repo view --json visibility,viewerPermission` reports repository visibility and the current account's permission.
- Ensuring `develop`:
  - If `develop` does not exist on GitHub, it is created from the current commit of `main`.
  - An existing `develop` is left untouched.
- Branch protection:
  - `install.sh` never applies branch protection itself.
  - The `GUIDE` output points at the remaining manual step.

## Branch Protection Is Optional

**Branch protection is an optional feature.** GitHub gives it to public repositories on every plan, but a **private repository needs a paid plan** (Pro, Team, or Enterprise). On a private repository on the free plan, both the protection API and the rulesets API answer `403`. Most personal projects land there, and that is the boundary of the plan, not a defect.

So `github-sync` never applies it silently.

1. It reads `private` and `permissions.admin` from `gh api repos/<owner>/<repo>`.
2. If the repository cannot have protection, it logs one line and moves on. Not a failure.
3. Classify each branch. A satisfied policy needs no write or question; ask only for an unapproved change. A protected branch does not authorize changing the other branch. Preserve a recorded `skipped` choice; record already-satisfied `enabled` only when both branches satisfy the baseline and no skipped choice exists.
4. The answer is recorded in `git config --local jig.branchProtection` as `enabled` or `skipped`, and the next sync does not ask again. The value lives in `.git/config`, so it does not reach clones; a collaborator answers separately on their own machine.

`jig-doctor` reads the same way. A `403` means a plan or permission limit and is not a defect; a `404` with `skipped` recorded means the user declined. Neither produces a recommended action, and neither does a policy stronger than jig's baseline: `jig-doctor` reports required reviews and required checks as the repository's own, never as drift.

**Without protection, the local `pre-push` guard is the only barrier.** Both skills say so in their report.

jig never creates or edits rulesets. A repository already governed by one is left alone and reported as protected.

### What Gets Applied

jig guarantees **two things** on `main` and `develop`: force pushes are blocked and the branch cannot be deleted. It requires neither pull-request reviews nor status checks.

**Not requiring them is not the same as removing them.** A repository that already requires two approvals and a green CI run keeps requiring them after a sync. Those settings belong to the repository, not to jig.

So `github-sync` reads the branch's current protection first and classifies it:

```bash
sh scripts/classify-protection.sh --file <response.json>
sh scripts/plan-protection.sh < <response.json>
```

| `verdict` | What the sync does |
|---|---|
| `absent` | offers the two guarantees; there is no existing policy to preserve |
| `satisfied` | nothing. Both guarantees already hold, whether by jig's baseline or a stronger policy |
| `needs-tightening` | plans a lossless update, or blocks unsupported data |
| `unreadable` | changes nothing and reports it |

The helpers run locally with `jq` on a saved API response; preserve HTTP status separately. Generic 404s, auth/rate-limit errors, and incomplete flags are unreadable, not absent. Only a verified `Branch not protected` response permits a new-policy plan.

The planner emits `none`, `update` with a PUT-compatible `body`, or `blocked` without a body. It preserves supported reviews, check app bindings, actor restrictions, and flags while changing only force pushes/deletion. GET objects cannot be sent unchanged to PUT. Unknown/incomplete fields and signature protection requiring another endpoint block updates. Planning does not authorize sending: reuse an approved `enabled` choice, preserve `skipped`, re-read before sending, and verify all preserved controls afterward. Concurrent administrator writes remain a limitation. See the [GitHub update API](https://docs.github.com/en/rest/branches/branch-protection#update-branch-protection) for the request contract.

Only after verified absence and approval, a new policy uses these required baseline fields:

```bash
gh api -X PUT "repos/<owner>/<repo>/branches/main/protection" --input - <<'EOF'
{
  "required_status_checks": null,
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
```

For a branch that already has a policy, the same call carries that policy's own `required_status_checks`, `required_pull_request_reviews`, `restrictions`, and `enforce_admins` values back into the body, changing only `allow_force_pushes` or `allow_deletions`. `develop` is handled the same way at `branches/develop/protection`.

## When It Stops

An install that names a GitHub profile stops when that profile's `gh auth login` or credential verification cannot be completed. An install that names no profile never stops for this.

## When It Is Skipped

The installer skips the GitHub repository settings work and continues installing files when:

- `--scope global` is used
- `--dry-run` is used
- no GitHub profile has been settled yet
- `gh` is not installed
- `git` is not installed
- the current directory is not a git repository
- `gh repo view` cannot resolve the current repository
- the authenticated user cannot create branches

## Safety Boundaries

`install.sh` does not:

- create or delete labels
- delete branches by hand
- move or overwrite an existing branch
- create releases or tags
- force push
- change the default branch
- change repository visibility or ownership

## Legacy Cleanup

Older jig versions installed a release-drafter PR flow. If any of the following is left behind it is no longer used, and the `github-sync` skill can confirm and clean it up.

- `.github/drafter-config.yaml`
- `.github/workflows/drafter.yaml`
- `.github/PULL_REQUEST_TEMPLATE.md`
- labels: `patch`, `minor`, `major`, `enhancement`, `fix`, `chore`
- the repository General setting `Automatically delete head branches` (no effect without pull requests)

## Verifying

To see the planned work without changing files or GitHub settings, use dry-run mode.

```bash
sh install.sh --target antigravity --scope project --dry-run
```

That validates the skill install plan without a profile. After installing, running `jig-setup` selects the profile, ensures `develop`, and settles branch protection. To wire up GitHub during the install, pass a profile:

```bash
sh install.sh --target antigravity --scope project --github-profile your-account
```

## The Local pre-push Guard

Separately from server-side protection, `github-sync` installs a local guard at `.git/hooks/pre-push`. The tracked source is shipped as `github-sync/assets/pre-push`, and `github-sync/scripts/manage-pre-push.sh` installs or refreshes it deterministically. It exists only in that clone, so a fresh clone needs `github-sync` run again.

- blocks force pushes (non-fast-forward) to `main` and `develop`
- blocks remote deletion of `main` and `develop`
- blocks direct pushes to `main` other than the `develop:main` fast-forward release

A git hook can be bypassed with `--no-verify`; that is its limit. jig skills forbid the bypass, and a second layer enforces it: a `PreToolUse` hook that inspects the push command before it runs and refuses an offending one — `--no-verify` included. On Claude Code that hook ships inside the `jig` plugin. For repository-scoped enforcement, on Codex and Antigravity `github-sync` installs it natively — one entry in `.codex/hooks.json` or `.agents/hooks.json` that runs a clone-local copy of the shipped `github-sync/assets/guard-push.sh` at `<git common dir>/jig/guard-push.sh` — through `github-sync/scripts/manage-native-hooks.sh`, which adds, refreshes, or removes only its own entry and preserves the user's. The clone-local copy is why the entry works the same whether jig arrived as a plugin or as skill files. Codex runs a project hook only after the user reviews it once in `/hooks`; the sync report says so. Server-side branch protection is the last line when the repository can have it; when it cannot, these guards are the only ones. `jig-doctor` diagnoses both layers, and `github-sync` installs or refreshes them.

Before uninstalling `github-sync` or jig from a project, run the skill's guard cleanup. The native hook manager removes only its own entry and deletes the file only when nothing else was in it; the pre-push manager removes only a jig-marked hook. When the user explicitly allowed an existing hook to be replaced, uninstall restores its `.jig-user-backup`. Plugin or global-scope removal cannot enumerate clone-local `.git` directories, so cleanup must run once in each affected checkout.

Recent Codex versions can also discover the bundled plugin hook. If both entries appear in `/hooks`, review and trust the project hook.
