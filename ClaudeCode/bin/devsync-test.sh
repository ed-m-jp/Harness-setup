#!/usr/bin/env bash
# Isolated devsync transfer regression; fake partial failures and real local rsync, no network or real dev box.
set -euo pipefail
# The installed rsync is already a devsync prerequisite. Retain its path
# before substituting fixture commands.
real_rsync=$(command -v rsync)
script="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/devsync"
root=$(mktemp -d)
trap 'rm -r -- "$root"' EXIT
mkdir -p "$root/bin" "$root/config" "$root/runtime"
git init -q "$root/repo"
printf '{}\n' > "$root/repo/composer.json"
printf '{}\n' > "$root/repo/composer.lock"
printf '{}\n' > "$root/repo/package.json"
git -C "$root/repo" add composer.json composer.lock package.json
git -C "$root/repo" -c user.name=test -c user.email=test@example.invalid commit -qm fixture
printf 'HOST=fixture.invalid\nDEST=code/fixture\n' > "$root/config/repo.conf"
cat > "$root/bin/rsync" <<'SH'
#!/usr/bin/env bash
for arg in "$@"; do
  if [[ "$arg" == -n ]]; then
    if [[ ! -f "$FAKE_MANIFESTS_SYNCED" ]]; then
      printf '>f+++++++++ composer.lock\n>f+++++++++ package.json\n'
    fi
    exit 0
  fi
done
# Manifests arrived even if another file failed. The next preview omits them.
touch "$FAKE_MANIFESTS_SYNCED"
exit "$FAKE_RSYNC_EXIT"
SH
cat > "$root/bin/ssh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_SSH_LOG"
exit "${FAKE_SSH_EXIT:-0}"
SH
chmod +x "$root/bin/rsync" "$root/bin/ssh"
export PATH="$root/bin:$PATH" DEVSYNC_CONF_DIR="$root/config" XDG_RUNTIME_DIR="$root/runtime" FAKE_SSH_LOG="$root/ssh.log" FAKE_MANIFESTS_SYNCED="$root/manifests-synced"
unset DEVBOX_HOST DEVBOX_PORT DEVBOX_KEY FAKE_SSH_EXIT
cd "$root/repo"
run() {
  actual=0
  output=$(bash "$script" "$@" 2>&1) || actual=$?
}
check_installs() {
  [[ $(grep -c 'composer install' "$FAKE_SSH_LOG") == 1 ]]
  [[ $(grep -c 'npm install' "$FAKE_SSH_LOG") == 1 ]]
  [[ "$output" == *"Ran composer install"*"Ran npm install"*"Synced "* ]]
}
for code in 23 24; do
  rm -f -- "$FAKE_MANIFESTS_SYNCED"
  export FAKE_RSYNC_EXIT="$code"
  : > "$FAKE_SSH_LOG"
  run
  [[ "$actual" == "$code" && ! -s "$FAKE_SSH_LOG" && -f "$FAKE_MANIFESTS_SYNCED" ]]
  [[ "$output" == *"transfer was partial"* && "$output" == *"--reconcile-dependencies composer"* && "$output" == *"--reconcile-dependencies npm:."* && "$output" != *"Synced "* ]]
  export FAKE_RSYNC_EXIT=0
  run -n --reconcile-dependencies composer --reconcile-dependencies npm:.
  [[ "$actual" == 0 && ! -s "$FAKE_SSH_LOG" && "$output" == *"send 0"* && "$output" == *"--reconcile-dependencies composer"* && "$output" == *"--reconcile-dependencies npm:."* ]]
  run --reconcile-dependencies composer --reconcile-dependencies npm:.
  [[ "$actual" == 0 && "$output" == *"send 0"* ]]
  check_installs
  printf 'PASS: partial transfer %s then successful recovery with unchanged manifests\n' "$code"
done
rm -f -- "$FAKE_MANIFESTS_SYNCED"
: > "$FAKE_SSH_LOG"
run
[[ "$actual" == 0 ]]
check_installs
printf 'PASS: ordinary changed manifests trigger installs\n'
rm -f -- "$FAKE_MANIFESTS_SYNCED"
: > "$FAKE_SSH_LOG"
run --reconcile-dependencies composer --reconcile-dependencies npm:. --reconcile-dependencies npm:.
[[ "$actual" == 0 ]]
check_installs
printf 'PASS: explicit and detected installs deduplicate\n'
: > "$FAKE_SSH_LOG"
run
[[ "$actual" == 0 && ! -s "$FAKE_SSH_LOG" ]]
printf 'PASS: clean ordinary sync does not reinstall\n'
run --reconcile-dependencies npm:unconfigured
[[ "$actual" != 0 && ! -s "$FAKE_SSH_LOG" && "$output" == *"not in NPM_DIRS"* ]]
run --reconcile-dependencies unknown
[[ "$actual" != 0 && ! -s "$FAKE_SSH_LOG" && "$output" == *"Unsupported dependency recovery target"* ]]
printf 'PASS: unknown recovery targets rejected\n'
export FAKE_SSH_EXIT=19
run --reconcile-dependencies composer --reconcile-dependencies npm:.
[[ "$actual" == 19 && "$output" != *"Synced "* && "$output" == *"--reconcile-dependencies composer"* && "$output" == *"--reconcile-dependencies npm:."* ]]
printf 'PASS: failed dependency installation is not a successful deployment\n'

# Use the real filter engine for the policy exclusion. Redirect only the
# exact fixture remote endpoint to a temporary local directory; no SSH.
unset FAKE_SSH_EXIT
export REAL_RSYNC="$real_rsync" LOCAL_DEST="$root/destination"
mkdir -p .claude "$LOCAL_DEST/.claude"
printf 'tracked guidance\n' > .claude/rules.md
git add .claude/rules.md
git -c user.name=test -c user.email=test@example.invalid commit -qm 'tracked configuration directory'
printf 'local policy\n' > .claude/qa-browser.local.json
if git check-ignore -q .claude/qa-browser.local.json; then
  echo 'Fixture must use an unignored local policy' >&2
  exit 1
fi
cp composer.json composer.lock package.json "$LOCAL_DEST/"
printf 'obsolete\n' > "$LOCAL_DEST/.claude/obsolete.txt"
cat > "$root/bin/rsync" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
args=("$@")
[[ $# -ge 2 && "${args[$#-2]}" == ./ && "${args[$#-1]}" == fixture.invalid:code/fixture/ ]] || exit 99
args[$#-1]="$LOCAL_DEST/"
exec "$REAL_RSYNC" "${args[@]}"
SH
: > "$FAKE_SSH_LOG"
run -n
[[ "$actual" == 0 && "$output" == *"+ .claude/rules.md"* && "$output" == *"- .claude/obsolete.txt"* ]]
[[ "$output" != *qa-browser.local.json* ]]
run
[[ "$actual" == 0 && ! -s "$FAKE_SSH_LOG" ]]
[[ ! -e "$LOCAL_DEST/.claude/qa-browser.local.json" && ! -e "$LOCAL_DEST/.claude/obsolete.txt" ]]
cmp .claude/rules.md "$LOCAL_DEST/.claude/rules.md"
printf 'PASS: local QA policy is not uploaded; ordinary transfer/deletion still works\n'

printf 'destination-owned policy\n' > "$LOCAL_DEST/.claude/qa-browser.local.json"
run -n
[[ "$actual" == 0 && "$output" != *qa-browser.local.json* ]]
run
[[ "$actual" == 0 && $(cat "$LOCAL_DEST/.claude/qa-browser.local.json") == 'destination-owned policy' ]]
printf 'PASS: destination QA policy is not overwritten\n'

rm -- .claude/qa-browser.local.json
run -n
[[ "$actual" == 0 && "$output" != *qa-browser.local.json* ]]
run
[[ "$actual" == 0 && ! -s "$FAKE_SSH_LOG" && $(cat "$LOCAL_DEST/.claude/qa-browser.local.json") == 'destination-owned policy' ]]
printf 'PASS: destination-only QA policy is not deleted\n'
