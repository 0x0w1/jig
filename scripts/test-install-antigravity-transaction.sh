#!/usr/bin/env sh
set -eu

repo=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/project" "$fixture/payload" "$fixture/bin"
cp -R "$repo/dist" "$fixture/payload"
export REPO_RAW_URL="file://$fixture/payload"
cd "$fixture/project"

install() {
  sh "$repo/install.sh" --target antigravity --skills jig-update,version-rubric "$@"
}

snapshot() {
  find . -type f -exec cksum {} \; | LC_ALL=C sort
}

expect_failure_without_changes() {
  if install "$@" > "$fixture/output" 2>&1; then
    echo 'expected Antigravity install to fail' >&2
    exit 1
  fi
  snapshot > "$fixture/after"
  diff "$fixture/before" "$fixture/after"
}

install --version v0.24.0 > "$fixture/output"
printf '%s\n' 'user text' >> GEMINI.md
printf '%s\n' 'older backup' > .agents/skills/jig-update/SKILL.md.bak
snapshot > "$fixture/before"

mv "$fixture/payload/dist/files.tsv" "$fixture/catalog"
expect_failure_without_changes --version v0.25.0
grep -F 'Could not download the payload catalog' "$fixture/output"
cp "$fixture/catalog" "$fixture/payload/dist/files.tsv"

printf 'version-rubric\t../outside\n' >> "$fixture/payload/dist/files.tsv"
expect_failure_without_changes --version v0.25.0
grep -F 'Invalid payload catalog entries' "$fixture/output"
cp "$fixture/catalog" "$fixture/payload/dist/files.tsv"

deliverable="$fixture/payload/dist/antigravity/.agents/skills"
printf '\n%s\n' 'updated skill' >> "$deliverable/jig-update/SKILL.md"
mv "$deliverable/jig-version-rubric/rubrics/INDEX.md" "$fixture/index"
expect_failure_without_changes --version v0.25.0
mv "$fixture/index" "$deliverable/jig-version-rubric/rubrics/INDEX.md"
printf '\n%s\n' 'updated rubric' >> "$deliverable/jig-version-rubric/SKILL.md"

# Fail a destination write after jig-update and its backup were already changed.
cat > "$fixture/bin/cp" <<'MOCK'
#!/usr/bin/env sh
case "$1:$2" in
  */*.new:./.agents/skills/jig-version-rubric/SKILL.md) exit 77 ;;
esac
exec /bin/cp "$@"
MOCK
chmod +x "$fixture/bin/cp"
(
  export PATH="$fixture/bin:$PATH"
  expect_failure_without_changes --version v0.25.0
)
grep -F 'Restoring files' "$fixture/output"

install --version v0.25.0 > "$fixture/output"
grep -F 'updated skill' .agents/skills/jig-update/SKILL.md
grep -F 'user text' GEMINI.md
grep -F 'jig:version v0.25.0 skills=jig-update,version-rubric' GEMINI.md
test -f .agents/skills/jig-version-rubric/rubrics/INDEX.md
snapshot > "$fixture/before"
install --version v0.25.0 > "$fixture/output"
grep -F 'No file changes' "$fixture/output"
snapshot > "$fixture/after"
diff "$fixture/before" "$fixture/after"

printf '%s\n' 'Antigravity installer transaction tests ok'
