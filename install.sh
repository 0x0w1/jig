#!/usr/bin/env sh
set -eu

TARGET=""
SCOPE="project"
DRY_RUN=0
FORCE=0
GITHUB_ACCOUNT="${JIG_GITHUB_PROFILE:-${JIG_GITHUB_ACCOUNT:-}}"
GITHUB_HOST="${JIG_GITHUB_HOST:-}"
GITHUB_AUTH_TOKEN=""
GITHUB_PROFILE_SOURCE=""
if [ -n "${JIG_GITHUB_PROFILE:-}" ]; then
  GITHUB_PROFILE_SOURCE="JIG_GITHUB_PROFILE"
elif [ -n "${JIG_GITHUB_ACCOUNT:-}" ]; then
  GITHUB_PROFILE_SOURCE="JIG_GITHUB_ACCOUNT"
fi
CONFIGURE_GIT_USER="${JIG_CONFIGURE_GIT_USER:-0}"
GIT_USER_NAME="${JIG_GIT_USER_NAME:-}"
GIT_USER_EMAIL="${JIG_GIT_USER_EMAIL:-}"
REPO_RAW_URL_INPUT="${REPO_RAW_URL:-}"
REPO_RAW_URL=""
REPO_RAW_BASE="${JIG_REPO_RAW_BASE:-https://raw.githubusercontent.com/0x0w1/jig}"
JIG_RELEASES_API="${JIG_RELEASES_API:-https://api.github.com/repos/0x0w1/jig/releases/latest}"
REQUESTED_VERSION="${JIG_VERSION:-}"
JIG_VERSION_STAMP="main"
SKILLS_INPUT="${JIG_SKILLS:-}"
SELECTED_SKILLS=""
MANIFEST_TMP=""
FILES_TMP=""
INSTALL_STAGE=""
INSTALL_APPLYING=0
INSTALLED_FILES=""
VERIFIED_GITHUB_ACCOUNT=""
SYNCED_GIT_CONFIG=""
SYNCED_BRANCHES=""
VERIFIED_BRANCHES=""

print_help() {
  cat <<'EOF'
jig - repository procedures for AI agent CLIs: same cut, every project

This installer manages Antigravity file installations. Antigravity also supports the jig plugin.
Claude Code and Codex install the jig plugin from their own marketplaces instead.

  Claude Code:  /plugin marketplace add 0x0w1/jig
                /plugin install jig@jig

  Codex:        codex plugin marketplace add 0x0w1/jig
                codex plugin add jig@jig

Usage:
  sh install.sh --target <target> [--scope <scope>] [--github-profile <profile>] [--version vX.Y.Z] [--skills a,b,c] [--configure-git-user] [--dry-run] [--force]

Merge flow:
  Work branches squash-merge into develop locally and develop is pushed directly. No pull requests.

Skills:
  Default: every skill marked default in dist/manifest.tsv.
  Use --skills a,b,c (or JIG_SKILLS) to install a subset; names must exist in the manifest.

Targets:
  antigravity

  --target is required. antigravity is the only target; Claude Code and Codex use plugins.

Scopes:
  project
  global

Defaults:
  --scope project

Examples:
  wget -qO- https://raw.githubusercontent.com/0x0w1/jig/main/install.sh \
    | sh -s -- --target antigravity --scope project

  curl -fsSL https://raw.githubusercontent.com/0x0w1/jig/main/install.sh \
    | sh -s -- --target antigravity --scope project

Environment:
  JIG_GITHUB_PROFILE=your-account sh install.sh --target antigravity --scope project
  REPO_RAW_URL=https://raw.githubusercontent.com/my-org/jig/main JIG_GITHUB_PROFILE=your-account sh install.sh --target antigravity
  JIG_VERSION=v0.1.0 JIG_GITHUB_PROFILE=your-account sh install.sh --target antigravity --scope project
  JIG_SKILLS=github-release,develop-task-flow JIG_GITHUB_PROFILE=your-account sh install.sh --target antigravity --scope project
  JIG_GITHUB_HOST=github.example.com JIG_GITHUB_PROFILE=your-account sh install.sh --target antigravity --scope project
  JIG_GIT_USER_NAME="Your Name" JIG_GIT_USER_EMAIL=your@email.com sh install.sh --target antigravity --scope project --github-profile your-account

Version:
  By default the installer resolves the latest GitHub release tag and installs the payload
  pinned to that tag (raw.githubusercontent.com/0x0w1/jig/vX.Y.Z). If the release lookup
  fails, it falls back to the main branch.
  Use --version vX.Y.Z (or JIG_VERSION) to pin or roll back to a specific release.
  An explicit REPO_RAW_URL overrides version resolution entirely.
  The installed version and skill selection are stamped as
  <!-- jig:version vX.Y.Z skills=<a,b,c> --> inside the jig managed block of
  GEMINI.md; the jig-update and jig-doctor skills read this stamp.

GitHub profile:
  GitHub profile is optional during installation. Configure it afterward with the installed jig-setup skill.
  When provided, project scope resolves --github-profile, JIG_GITHUB_PROFILE, then local git config jig.githubProfile.
  --github-account and JIG_GITHUB_ACCOUNT remain supported aliases.
  Use --github-host <host> or JIG_GITHUB_HOST for GitHub Enterprise hosts.
  The installer logs in with gh when needed and uses that profile per command without changing the globally active account.

Local git user:
  Use --configure-git-user to prompt for local user.name and user.email.
  Use --git-user-name and --git-user-email, or JIG_GIT_USER_NAME and JIG_GIT_USER_EMAIL, to set them non-interactively.

Managed files:
  Use --force to replace an existing managed file entirely when it does not already contain jig markers.

Skill ownership:
  Antigravity file installations use skill directories with a jig- prefix
  (.agents/skills/jig-github-sync, ...) to stay clear of your own skill names.

Project scope also syncs GitHub repository settings when gh is available:
  profile: optional; selected by --github-profile, JIG_GITHUB_PROFILE, or local git config
  branches: develop creation from main when missing

Target-specific project installs:
  antigravity: GEMINI.md plus .agents/skills/jig-*
EOF
}

log() {
  printf 'jig [info] %s\n' "$*"
}

pass_task() {
  log "PASS: $*"
}

warn() {
  printf 'jig [warn] %s\n' "$*" >&2
}

error() {
  printf 'jig [error] %s\n' "$*" >&2
  exit 1
}

print_list() {
  list_title="$1"
  list_items="$2"

  [ -n "$list_items" ] || return 0
  printf '\njig [summary] %s\n' "$list_title"
  printf '%s\n' "$list_items" | sed '/^$/d; s/^/  - /'
}

need_downloader() {
  if command -v curl >/dev/null 2>&1; then
    return 0
  fi
  if command -v wget >/dev/null 2>&1; then
    return 0
  fi
  error "curl or wget is required."
}

prompt_tty() {
  prompt_message="$1"

  if [ ! -r /dev/tty ] || [ ! -w /dev/tty ]; then
    error "interactive input requires a terminal. Pass the required option values non-interactively instead."
  fi

  printf '%s' "$prompt_message" >/dev/tty
  IFS= read -r prompt_answer </dev/tty || error "failed to read interactive input."
  printf '%s\n' "$prompt_answer"
}

download_file() {
  download_url="$1"
  download_destination="$2"
  download_parent=$(dirname "$download_destination")
  mkdir -p "$download_parent"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$download_url" -o "$download_destination"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$download_destination" "$download_url"
  else
    error "download failed: curl or wget is not available."
  fi
}

is_valid_release_version() {
  printf '%s' "$1" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'
}

fetch_latest_release_tag() {
  if command -v gh >/dev/null 2>&1; then
    gh_latest_tag=$(gh api "$JIG_RELEASES_API" --jq .tag_name 2>/dev/null || true)
    if [ -n "$gh_latest_tag" ]; then
      printf '%s\n' "$gh_latest_tag"
      return 0
    fi
  fi

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$JIG_RELEASES_API" 2>/dev/null
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- "$JIG_RELEASES_API" 2>/dev/null
  fi | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

resolve_repo_raw_url() {
  if [ -n "$REPO_RAW_URL_INPUT" ]; then
    REPO_RAW_URL="$REPO_RAW_URL_INPUT"
    JIG_VERSION_STAMP="${REQUESTED_VERSION:-custom}"
    log "jig payload source (REPO_RAW_URL override): $REPO_RAW_URL"
    return 0
  fi

  if [ -n "$REQUESTED_VERSION" ]; then
    if ! is_valid_release_version "$REQUESTED_VERSION"; then
      error "--version must match vX.Y.Z: $REQUESTED_VERSION"
    fi
    REPO_RAW_URL="$REPO_RAW_BASE/$REQUESTED_VERSION"
    JIG_VERSION_STAMP="$REQUESTED_VERSION"
    log "jig payload source (pinned): $REPO_RAW_URL"
    return 0
  fi

  latest_release_tag=$(fetch_latest_release_tag || true)
  if is_valid_release_version "${latest_release_tag:-}"; then
    REPO_RAW_URL="$REPO_RAW_BASE/$latest_release_tag"
    JIG_VERSION_STAMP="$latest_release_tag"
    log "jig payload source (latest release): $REPO_RAW_URL"
    return 0
  fi

  REPO_RAW_URL="$REPO_RAW_BASE/main"
  JIG_VERSION_STAMP="main"
  warn "Latest release lookup failed; falling back to main branch payload."
  log "jig payload source (fallback): $REPO_RAW_URL"
}

stamp_jig_version() {
  stamp_target="$1"
  stamp_tmp=$(mktemp)
  stamp_skills=$(printf '%s' "$SELECTED_SKILLS" | tr ' ' ',' | sed 's/^,*//; s/,*$//; s/,,*/,/g')
  sed "s|<!-- jig:version dev -->|<!-- jig:version $JIG_VERSION_STAMP skills=$stamp_skills -->|" "$stamp_target" > "$stamp_tmp"
  mv "$stamp_tmp" "$stamp_target"
}

load_manifest() {
  INSTALL_STAGE=$(mktemp -d)
  MANIFEST_TMP="$INSTALL_STAGE/manifest.tsv"
  FILES_TMP="$INSTALL_STAGE/files.tsv"
  download_file "$REPO_RAW_URL/dist/manifest.tsv" "$MANIFEST_TMP"
  if ! download_file "$REPO_RAW_URL/dist/files.tsv" "$FILES_TMP"; then
    # Published releases before v0.9.0 only shipped SKILL.md.
    if printf '%s\n' "$JIG_VERSION_STAMP" | grep -Eq '^v0\.[0-8]\.[0-9]+$'; then
      FILES_TMP=""
      log "Legacy single-file payload: installing SKILL.md only."
    else
      error "Could not download the payload catalog. Retry before installing any files."
    fi
  fi
}

manifest_skill_files() {
  if [ -z "$FILES_TMP" ]; then
    printf 'SKILL.md\n'
    return 0
  fi
  awk -F '\t' -v name="$1" '
    !/^#/ && $1 == name {
      if (NF != 2 || seen[$2]++) invalid = 1
      count = split($2, parts, "/")
      if (!count) invalid = 1
      for (i = 1; i <= count; i++)
        if (parts[i] !~ /^[A-Za-z0-9._-]+$/ || parts[i] ~ /^(\.|\.\.)$/ || parts[i] ~ /\.bak$/)
          invalid = 1
      print $2
    }
    END { if (invalid || !seen["SKILL.md"]) exit 1 }
  ' "$FILES_TMP" || error "Invalid payload catalog entries for $1."
}

manifest_default_skills() {
  awk -F '\t' '
    !/^#/ && NF >= 3 && $3 == "yes" { printf "%s ", $1 }
  ' "$MANIFEST_TMP"
}

skill_selected() {
  for selected_skill in $SELECTED_SKILLS; do
    [ "$selected_skill" = "$1" ] && return 0
  done
  return 1
}

prefixed_skill_name() {
  case "$1" in
    jig-*) printf '%s' "$1" ;;
    *) printf 'jig-%s' "$1" ;;
  esac
}

manifest_all_skills() {
  awk -F '\t' '
    !/^#/ && NF >= 3 { printf "%s ", $1 }
  ' "$MANIFEST_TMP"
}

manifest_has_skill() {
  awk -F '\t' -v name="$1" '
    !/^#/ && $1 == name { found = 1 }
    END { exit found ? 0 : 1 }
  ' "$MANIFEST_TMP"
}

canonical_skill_name() {
  case "$1" in
    project-setup) printf '%s\n' 'jig-setup' ;;
    *) printf '%s\n' "$1" ;;
  esac
}

resolve_selected_skills() {
  if [ -z "$SKILLS_INPUT" ]; then
    SELECTED_SKILLS=$(manifest_default_skills)
  else
    SELECTED_SKILLS=""
    for requested_skill in $(printf '%s' "$SKILLS_INPUT" | tr ',' ' '); do
      canonical_skill=$(canonical_skill_name "$requested_skill")
      manifest_has_skill "$canonical_skill" || error "unknown skill: $requested_skill"
      if ! skill_selected "$canonical_skill"; then
        SELECTED_SKILLS="$SELECTED_SKILLS $canonical_skill"
      fi
    done
  fi
  [ -n "${SELECTED_SKILLS# }" ] || error "no skills selected."
  log "Selected skills:$(printf ' %s' $SELECTED_SKILLS)"
}

record_installed() {
  INSTALLED_FILES="${INSTALLED_FILES}
$1"
}

record_verified_github_account() {
  VERIFIED_GITHUB_ACCOUNT="${VERIFIED_GITHUB_ACCOUNT}
$1"
}

record_git_config() {
  SYNCED_GIT_CONFIG="${SYNCED_GIT_CONFIG}
$1"
}

record_branch() {
  SYNCED_BRANCHES="${SYNCED_BRANCHES}
$1"
}

record_verified_branch() {
  VERIFIED_BRANCHES="${VERIFIED_BRANCHES}
$1"
}

resolve_github_profile_config() {
  if [ "$SCOPE" = "project" ] && command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if [ -z "$GITHUB_ACCOUNT" ]; then
      GITHUB_ACCOUNT=$(git config --local --get jig.githubProfile 2>/dev/null || true)
      [ -z "$GITHUB_ACCOUNT" ] || GITHUB_PROFILE_SOURCE="local git config"
    fi
    if [ -z "$GITHUB_HOST" ]; then
      GITHUB_HOST=$(git config --local --get jig.githubHost 2>/dev/null || true)
    fi
  fi

  [ -n "$GITHUB_HOST" ] || GITHUB_HOST="github.com"
}

assert_install_path() (
  component="$1"
  while [ "$component" != "." ] && [ "$component" != "/" ]; do
    [ ! -L "$component" ] || error "Refusing symlink in installation path: $component"
    component=$(dirname "$component")
  done
  [ ! -e "$1" ] || [ -f "$1" ] || error "Installation path is not a file: $1"
)

plan_install_file() {
  plan_source="$1"
  plan_destination="$2"
  assert_install_path "$plan_destination"
  if [ -f "$plan_destination" ] && cmp -s "$plan_source" "$plan_destination"; then
    pass_task "unchanged file: $plan_destination"
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    log "[dry-run] Would install or update file: $plan_destination"
    return 0
  fi

  assert_install_path "$plan_destination.bak"
  plan_id=$(wc -l < "$INSTALL_STAGE/plan" | tr -d ' ')
  cp -p "$plan_source" "$INSTALL_STAGE/$plan_id.new"
  if [ -f "$plan_destination" ]; then
    cp -p "$plan_destination" "$INSTALL_STAGE/$plan_id.old"
    if [ -f "$plan_destination.bak" ]; then
      cp -p "$plan_destination.bak" "$INSTALL_STAGE/$plan_id.bak"
    fi
  fi
  printf '%s\n' "$plan_destination" >> "$INSTALL_STAGE/plan"
}

apply_install_files() {
  INSTALL_APPLYING=1
  apply_id=0
  while IFS= read -r apply_destination; do
    assert_install_path "$apply_destination"
    assert_install_path "$apply_destination.bak"
    mkdir -p "$(dirname "$apply_destination")"
    printf '%s\n' "$apply_destination" >> "$INSTALL_STAGE/applied"
    if [ -f "$INSTALL_STAGE/$apply_id.old" ]; then
      cp -p "$INSTALL_STAGE/$apply_id.old" "$apply_destination.bak"
    fi
    cp "$INSTALL_STAGE/$apply_id.new" "$apply_destination"
    record_installed "$apply_destination"
    apply_id=$((apply_id + 1))
  done < "$INSTALL_STAGE/plan"
  INSTALL_APPLYING=0
}

restore_install_file() {
  if [ -f "$1" ]; then
    cp -p "$1" "$2"
  else
    rm -f "$2"
  fi
}

cleanup_install() {
  install_status=$?
  trap - EXIT HUP INT TERM
  if [ "$INSTALL_APPLYING" -eq 1 ]; then
    warn "Restoring files after an incomplete installation."
    restore_id=0
    restore_failed=0
    while IFS= read -r restore_destination; do
      restore_install_file "$INSTALL_STAGE/$restore_id.old" "$restore_destination" || restore_failed=1
      if [ -f "$INSTALL_STAGE/$restore_id.old" ]; then
        restore_install_file "$INSTALL_STAGE/$restore_id.bak" "$restore_destination.bak" || restore_failed=1
      fi
      restore_id=$((restore_id + 1))
    done < "$INSTALL_STAGE/applied"
    if [ "$restore_failed" -eq 1 ]; then
      error "Rollback was incomplete. Recovery copies are in $INSTALL_STAGE."
    fi
  fi
  if [ -n "$INSTALL_STAGE" ]; then
    rm -rf "$INSTALL_STAGE"
  fi
  exit "$install_status"
}


filter_managed_block_skills() {
  filter_target="$1"

  for candidate_skill in $(manifest_all_skills); do
    skill_selected "$candidate_skill" && continue
    filter_tmp=$(mktemp)
    awk -v prefixed="$(prefixed_skill_name "$candidate_skill")" '
      $0 ~ ("^- `" prefixed "`") { next }
      { print }
    ' "$filter_target" > "$filter_tmp"
    mv "$filter_tmp" "$filter_target"
  done
}

extract_managed_block() {
  extract_source="$1"
  extract_block="$2"
  extract_start_marker="$3"
  extract_end_marker="$4"

  if grep -F "$extract_start_marker" "$extract_source" >/dev/null 2>&1 && grep -F "$extract_end_marker" "$extract_source" >/dev/null 2>&1; then
    awk -v start="$extract_start_marker" -v end="$extract_end_marker" '
      index($0, start) { printing = 1 }
      printing { print }
      index($0, end) { printing = 0 }
    ' "$extract_source" > "$extract_block"
  else
    cp "$extract_source" "$extract_block"
  fi
}

plan_managed_block() {
  managed_source_url="$1"
  managed_destination="$2"
  managed_start_marker="$3"
  managed_end_marker="$4"

  managed_source_tmp="$INSTALL_STAGE/GEMINI.source"
  managed_block_tmp="$INSTALL_STAGE/GEMINI.block"
  managed_new_tmp="$INSTALL_STAGE/GEMINI.new"
  assert_install_path "$managed_destination"
  download_file "$managed_source_url" "$managed_source_tmp"
  grep -Fqx "$managed_start_marker" "$managed_source_tmp" &&
    grep -Fqx "$managed_end_marker" "$managed_source_tmp" ||
    error "Downloaded rules file is missing its managed block."
  stamp_jig_version "$managed_source_tmp"
  filter_managed_block_skills "$managed_source_tmp"
  extract_managed_block "$managed_source_tmp" "$managed_block_tmp" "$managed_start_marker" "$managed_end_marker"

  if [ ! -f "$managed_destination" ]; then
    plan_install_file "$managed_source_tmp" "$managed_destination"
    return 0
  fi

  if grep -F "$managed_start_marker" "$managed_destination" >/dev/null 2>&1 && grep -F "$managed_end_marker" "$managed_destination" >/dev/null 2>&1; then
    awk -v start="$managed_start_marker" -v end="$managed_end_marker" -v block="$managed_block_tmp" '
      BEGIN {
        replacement = ""
        while ((getline line < block) > 0) {
          replacement = replacement line ORS
        }
        close(block)
      }
      index($0, start) {
        printf "%s", replacement
        inside = 1
        next
      }
      inside && index($0, end) {
        inside = 0
        next
      }
      !inside { print }
    ' "$managed_destination" > "$managed_new_tmp"
  elif [ "$FORCE" -eq 1 ]; then
    cp "$managed_source_tmp" "$managed_new_tmp"
  else
    cp "$managed_destination" "$managed_new_tmp"
    if [ -s "$managed_new_tmp" ]; then
      printf '\n' >> "$managed_new_tmp"
    fi
    cat "$managed_block_tmp" >> "$managed_new_tmp"
  fi
  plan_install_file "$managed_new_tmp" "$managed_destination"
}

sync_local_git_user_config() {
  if [ "$SCOPE" != "project" ]; then
    return 0
  fi

  if [ "$CONFIGURE_GIT_USER" != "1" ] && [ -z "$GIT_USER_NAME" ] && [ -z "$GIT_USER_EMAIL" ]; then
    return 0
  fi

  if ! command -v git >/dev/null 2>&1; then
    if [ "$DRY_RUN" -eq 1 ]; then
      log "[dry-run] Would require git to configure local user.name/user.email"
      return 0
    fi
    error "git is required to configure local user.name/user.email."
  fi

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if [ "$DRY_RUN" -eq 1 ]; then
      log "[dry-run] Would require a git repository to configure local user.name/user.email"
      return 0
    fi
    error "local git user config requires running inside a git repository."
  fi

  current_git_user_name=$(git config --local --get user.name 2>/dev/null || true)
  current_git_user_email=$(git config --local --get user.email 2>/dev/null || true)
  log "Current local git user.name: ${current_git_user_name:-unset}"
  log "Current local git user.email: ${current_git_user_email:-unset}"

  target_git_user_name="$GIT_USER_NAME"
  target_git_user_email="$GIT_USER_EMAIL"
  prompt_git_user_name=0
  prompt_git_user_email=0

  if [ -z "$target_git_user_name" ]; then
    if [ -n "$current_git_user_name" ]; then
      target_git_user_name="$current_git_user_name"
    else
      prompt_git_user_name=1
    fi
  fi

  if [ -z "$target_git_user_email" ]; then
    if [ -n "$current_git_user_email" ]; then
      target_git_user_email="$current_git_user_email"
    else
      prompt_git_user_email=1
    fi
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    if [ "$prompt_git_user_name" -eq 1 ]; then
      log "[dry-run] Would prompt for missing local git user.name"
    elif [ "$current_git_user_name" != "$target_git_user_name" ]; then
      log "[dry-run] Would set local git user.name: $target_git_user_name"
    fi

    if [ "$prompt_git_user_email" -eq 1 ]; then
      log "[dry-run] Would prompt for missing local git user.email"
    elif [ "$current_git_user_email" != "$target_git_user_email" ]; then
      log "[dry-run] Would set local git user.email: $target_git_user_email"
    fi

    if [ "$prompt_git_user_name" -eq 0 ] &&
      [ "$prompt_git_user_email" -eq 0 ] &&
      [ "$current_git_user_name" = "$target_git_user_name" ] &&
      [ "$current_git_user_email" = "$target_git_user_email" ]; then
      pass_task "local git user config already complete"
    fi
    return 0
  fi

  if [ "$prompt_git_user_name" -eq 1 ]; then
    target_git_user_name=$(prompt_tty "Local git user.name: ")
  fi

  if [ "$prompt_git_user_email" -eq 1 ]; then
    target_git_user_email=$(prompt_tty "Local git user.email: ")
  fi

  [ -n "$target_git_user_name" ] || error "local git user.name is required."
  [ -n "$target_git_user_email" ] || error "local git user.email is required."

  git_config_changed=0

  if [ "$current_git_user_name" = "$target_git_user_name" ]; then
    pass_task "local git user.name already set: $target_git_user_name"
  else
    git config --local user.name "$target_git_user_name"
    record_git_config "user.name=$target_git_user_name"
    git_config_changed=1
  fi

  if [ "$current_git_user_email" = "$target_git_user_email" ]; then
    pass_task "local git user.email already set: $target_git_user_email"
  else
    git config --local user.email "$target_git_user_email"
    record_git_config "user.email=$target_git_user_email"
    git_config_changed=1
  fi

  if [ "$git_config_changed" -eq 1 ]; then
    log "Local git user config updated"
  else
    pass_task "local git user config already complete"
  fi
}

gh_with_profile() {
  case "$GITHUB_HOST" in
    github.com|*.ghe.com)
      GH_TOKEN="$GITHUB_AUTH_TOKEN" GH_HOST="$GITHUB_HOST" gh "$@"
      ;;
    *)
      GH_ENTERPRISE_TOKEN="$GITHUB_AUTH_TOKEN" GH_HOST="$GITHUB_HOST" gh "$@"
      ;;
  esac
}

ensure_github_login() {
  if GITHUB_AUTH_TOKEN=$(gh auth token --hostname "$GITHUB_HOST" --user "$GITHUB_ACCOUNT" 2>/dev/null); then
    return 0
  fi

  warn "GitHub CLI account is not available yet: $GITHUB_ACCOUNT@$GITHUB_HOST"
  log "Starting GitHub CLI login for $GITHUB_HOST"
  if ! gh auth login --hostname "$GITHUB_HOST"; then
    error "GitHub CLI login failed for $GITHUB_HOST."
  fi

  if ! GITHUB_AUTH_TOKEN=$(gh auth token --hostname "$GITHUB_HOST" --user "$GITHUB_ACCOUNT" 2>/dev/null); then
    error "GitHub profile is unavailable after login: $GITHUB_ACCOUNT@$GITHUB_HOST"
  fi
}

select_github_account() {
  context_action="$1"

  if [ -n "$VERIFIED_GITHUB_ACCOUNT" ]; then
    return 0
  fi

  if [ -z "$GITHUB_ACCOUNT" ]; then
    error "GitHub profile is required for $context_action. Pass --github-profile <profile>, set JIG_GITHUB_PROFILE, or configure jig.githubProfile locally."
  fi

  ensure_github_login

  verified_account=$(gh_with_profile api user --jq .login 2>/dev/null || true)
  if [ "$verified_account" != "$GITHUB_ACCOUNT" ]; then
    error "GitHub profile verification failed: expected $GITHUB_ACCOUNT on $GITHUB_HOST, got ${verified_account:-unknown}."
  fi

  log "GitHub CLI profile selected without changing the global active account: $GITHUB_ACCOUNT@$GITHUB_HOST"
  record_verified_github_account "$GITHUB_ACCOUNT@$GITHUB_HOST"
}

project_github_context_ready() {
  context_action="$1"

  if ! command -v gh >/dev/null 2>&1; then
    warn "GitHub CLI check failed: gh is not installed. Skipping $context_action."
    return 1
  fi

  select_github_account "$context_action"
  log "GitHub CLI check passed"

  if ! command -v git >/dev/null 2>&1; then
    log "Git repository check passed: git is not installed, so $context_action was skipped."
    return 1
  fi

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    log "Git repository check passed: no .git repository found, so $context_action was skipped."
    return 1
  fi
  log "Git repository check passed"

  if ! gh_with_profile repo view >/dev/null 2>&1; then
    warn "GitHub repository check failed: current directory is not connected to a GitHub repository. Skipping $context_action."
    return 1
  fi
  log "GitHub repository check passed"

  return 0
}

github_repo_slug() {
  gh_with_profile repo view --json nameWithOwner --jq .nameWithOwner
}

github_repo_visibility() {
  repo_visibility=$(gh_with_profile repo view --json visibility --jq .visibility 2>/dev/null || true)
  if [ -n "$repo_visibility" ]; then
    printf '%s\n' "$repo_visibility"
  else
    printf 'unknown\n'
  fi
}

github_repo_viewer_permission() {
  repo_viewer_permission=$(gh_with_profile repo view --json viewerPermission --jq .viewerPermission 2>/dev/null || true)
  if [ -n "$repo_viewer_permission" ]; then
    printf '%s\n' "$repo_viewer_permission"
  else
    printf 'unknown\n'
  fi
}

github_branch_exists() {
  repo_slug="$1"
  branch_name="$2"
  gh_with_profile api "repos/$repo_slug/branches/$branch_name" >/dev/null 2>&1
}

github_branch_sha() {
  repo_slug="$1"
  branch_name="$2"
  gh_with_profile api "repos/$repo_slug/branches/$branch_name" --jq .commit.sha 2>/dev/null || true
}

ensure_github_branch() {
  repo_slug="$1"
  branch_name="$2"
  source_branch="$3"

  if github_branch_exists "$repo_slug" "$branch_name"; then
    pass_task "GitHub branch exists: $branch_name"
    record_verified_branch "$branch_name (exists)"
    return 0
  fi

  source_sha=$(github_branch_sha "$repo_slug" "$source_branch")
  if [ -z "$source_sha" ]; then
    warn "GitHub branch creation skipped: source branch $source_branch does not exist."
    return 0
  fi

  if gh_with_profile api -X POST "repos/$repo_slug/git/refs" -f ref="refs/heads/$branch_name" -f sha="$source_sha" >/dev/null 2>&1; then
    log "GitHub branch created: $branch_name from $source_branch"
    record_branch "$branch_name (created from $source_branch)"
  elif github_branch_exists "$repo_slug" "$branch_name"; then
    pass_task "GitHub branch exists: $branch_name"
    record_verified_branch "$branch_name (exists)"
    return 0
  else
    warn "GitHub branch creation failed: $branch_name from $source_branch. Check repository admin permission."
    return 0
  fi

  if github_branch_exists "$repo_slug" "$branch_name"; then
    record_verified_branch "$branch_name"
  else
    warn "GitHub branch verification failed: $branch_name"
  fi
}

sync_github_repository_settings() {
  if [ "$SCOPE" != "project" ]; then
    return 0
  fi

  if [ -z "$GITHUB_ACCOUNT" ]; then
    pass_task "GitHub profile is not configured; repository settings sync is deferred to jig-setup"
    return 0
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    log "[dry-run] Would use GitHub CLI account: $GITHUB_ACCOUNT@$GITHUB_HOST"
    log "[dry-run] Would inspect GitHub repository visibility and viewer permission"
    log "[dry-run] Would ensure GitHub branch exists: develop (created from main if missing)"
    return 0
  fi

  if ! project_github_context_ready "GitHub repository settings sync"; then
    return 0
  fi

  repo_slug=$(github_repo_slug)
  repo_visibility=$(github_repo_visibility)
  repo_viewer_permission=$(github_repo_viewer_permission)
  log "GitHub repository context: $repo_slug (visibility=$repo_visibility, permission=$repo_viewer_permission)"

  ensure_github_branch "$repo_slug" "develop" "main"
}

print_guide() {
  if [ "$SCOPE" != "project" ]; then
    return 0
  fi

  printf '\nGUIDE\n'
  printf '%s\n' '  Remaining manual steps:'
  if [ -z "$GITHUB_ACCOUNT" ]; then
    printf '%s\n' '    - Run the installed `jig-setup` skill to select this repository GitHub profile.'
    printf '%s\n' '    - Claude Code users run `/jig:jig-setup`; Codex and Antigravity users run `jig-setup`.'
    return 0
  fi
  printf '%s\n' '    - Optional: protect `main` and `develop` against force pushes and deletion; do not require pull requests.'
  printf '%s\n' '      GitHub allows this on public repositories, and on private ones only with a paid plan.'
  printf '%s\n' '    - Run the installed `jig-github-sync` skill: it checks whether this repository can have protection and asks before applying it.'
  printf '%s\n' '      Either way it installs the local pre-push guard, which is the barrier when protection is unavailable.'
}

install_antigravity() {
  if [ "$SCOPE" = "project" ]; then
    destination="./GEMINI.md"
    skill_base="./.agents/skills"
  else
    destination="$HOME/.gemini/GEMINI.md"
    skill_base="$HOME/.gemini/config/skills"
  fi
  : > "$INSTALL_STAGE/plan"
  : > "$INSTALL_STAGE/applied"
  for skill in $SELECTED_SKILLS; do
    prefixed=$(prefixed_skill_name "$skill")
    skill_files=$(manifest_skill_files "$skill")
    for skill_file in $skill_files; do
      download_file "$REPO_RAW_URL/dist/antigravity/.agents/skills/$prefixed/$skill_file" "$INSTALL_STAGE/payload"
      plan_install_file "$INSTALL_STAGE/payload" "$skill_base/$prefixed/$skill_file"
    done
  done
  plan_managed_block "$REPO_RAW_URL/dist/antigravity/GEMINI.md" "$destination" "<!-- jig:start github-release-setup -->" "<!-- jig:end github-release-setup -->"
  apply_install_files
}

install_target() {
  case "$1" in
    antigravity) install_antigravity ;;
    *) error "unsupported target: $1" ;;
  esac
}

main() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --target)
        shift
        [ "$#" -gt 0 ] || error "--target requires a value"
        TARGET="$1"
        ;;
      --scope)
        shift
        [ "$#" -gt 0 ] || error "--scope requires a value"
        SCOPE="$1"
        ;;
      --github-profile|--github-account|--git-account)
        github_account_option="$1"
        shift
        [ "$#" -gt 0 ] || error "$github_account_option requires a value"
        GITHUB_ACCOUNT="$1"
        GITHUB_PROFILE_SOURCE="$github_account_option"
        ;;
      --github-host)
        shift
        [ "$#" -gt 0 ] || error "--github-host requires a value"
        GITHUB_HOST="$1"
        ;;
      --version)
        shift
        [ "$#" -gt 0 ] || error "--version requires a value"
        REQUESTED_VERSION="$1"
        ;;
      --skills)
        shift
        [ "$#" -gt 0 ] || error "--skills requires a value"
        SKILLS_INPUT="$1"
        ;;
      --configure-git-user)
        CONFIGURE_GIT_USER=1
        ;;
      --git-user-name)
        shift
        [ "$#" -gt 0 ] || error "--git-user-name requires a value"
        GIT_USER_NAME="$1"
        CONFIGURE_GIT_USER=1
        ;;
      --git-user-email)
        shift
        [ "$#" -gt 0 ] || error "--git-user-email requires a value"
        GIT_USER_EMAIL="$1"
        CONFIGURE_GIT_USER=1
        ;;
      --dry-run)
        DRY_RUN=1
        ;;
      --force)
        FORCE=1
        ;;
      --help|-h)
        print_help
        exit 0
        ;;
      *)
        error "unknown option: $1"
        ;;
    esac
    shift
  done

  case "$TARGET" in
    antigravity) ;;
    "") error "--target is required. The only installer target is antigravity. Claude Code installs the jig plugin with: /plugin marketplace add 0x0w1/jig then /plugin install jig@jig. Codex installs it with: codex plugin marketplace add 0x0w1/jig then codex plugin add jig@jig." ;;
    codex) error "codex is no longer an installer target: Codex has a plugin system now. Install with: codex plugin marketplace add 0x0w1/jig then codex plugin add jig@jig. An existing .agents/skills/jig-* file installation keeps working until you remove it; jig-doctor reports the migration." ;;
    claude-code|all) error "unsupported target: $TARGET. The only installer target is antigravity. Claude Code installs the jig plugin with: /plugin marketplace add 0x0w1/jig then /plugin install jig@jig. Codex installs it with: codex plugin marketplace add 0x0w1/jig then codex plugin add jig@jig." ;;
    *) error "unsupported target: $TARGET" ;;
  esac

  case "$SCOPE" in
    project|global) ;;
    *) error "unsupported scope: $SCOPE" ;;
  esac

  resolve_github_profile_config

  if [ "$SCOPE" = "project" ] && [ -n "$GITHUB_ACCOUNT" ]; then
    log "GitHub profile source: ${GITHUB_PROFILE_SOURCE:-explicit input}"
  elif [ "$SCOPE" = "project" ]; then
    log "GitHub profile will be configured after installation with jig-setup"
  fi

  need_downloader
  resolve_repo_raw_url
  load_manifest
  resolve_selected_skills

  install_target "$TARGET"

  sync_local_git_user_config
  sync_github_repository_settings

  log "Installation complete"
  if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry run only; no files were modified."
  elif [ -n "$INSTALLED_FILES" ]; then
    print_list "Installed files" "$INSTALLED_FILES"
  else
    log "No file changes"
  fi

  [ "$DRY_RUN" -eq 1 ] || print_list "Verified GitHub account" "$VERIFIED_GITHUB_ACCOUNT"
  [ "$DRY_RUN" -eq 1 ] || print_list "Synced local git config" "$SYNCED_GIT_CONFIG"
  [ "$DRY_RUN" -eq 1 ] || print_list "Synced GitHub branches" "$SYNCED_BRANCHES"
  [ "$DRY_RUN" -eq 1 ] || print_list "Verified GitHub branches" "$VERIFIED_BRANCHES"
  print_guide
}

trap cleanup_install EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
main "$@"
