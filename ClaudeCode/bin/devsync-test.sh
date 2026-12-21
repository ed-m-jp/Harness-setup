#!/usr/bin/env bash
# Isolated devsync transfer regression; fake rsync/ssh, no network or real dev box.
set -euo pipefail
script="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/devsync"
root=$(mktemp -d)
trap 'rm -f -- "$root"/ssh.log; rm -r -- "$root"' EXIT
mkdir -p "$root/bin" "$root/config" "$root/runtime"
git init -q "$root/repo"
printf '{}\n' > "$root/repo/composer.lock"
printf '{}\n' > "$root/repo/package.json"
git -C "$root/repo" add composer.lock package.json
git -C "$root/repo" -c user.name=test -c user.email=test@example.invalid commit -qm fixture
printf 'HOST=fixture.invalid\nDEST=code/fixture\n' > "$root/config/repo.conf"
cat > "$root/bin/rsync" <<'SH'
#!/usr/bin/env bash
for arg in "$@"; do
  if [[ "$arg" == -n ]]; then
    printf '>f+++++++++ composer.lock\n>f+++++++++ package.json\n'
    exit 0
  fi
done
exit "$FAKE_RSYNC_EXIT"
SH
cat > "$root/bin/ssh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_SSH_LOG"
SH
chmod +x "$root/bin/rsync" "$root/bin/ssh"
export PATH="$root/bin:$PATH" DEVSYNC_CONF_DIR="$root/config" XDG_RUNTIME_DIR="$root/runtime" FAKE_SSH_LOG="$root/ssh.log"
unset DEVBOX_HOST DEVBOX_PORT DEVBOX_KEY
cd "$root/repo"
for code in 23 24 0; do
  export FAKE_RSYNC_EXIT="$code"
  : > "$FAKE_SSH_LOG"
  actual=0
  output=$(bash "$script" 2>&1) || actual=$?
  if [[ "$actual" != "$code" ]]; then printf 'Expected %s, got %s: %s\n' "$code" "$actual" "$output"; exit 1; fi
  if [[ "$code" != 0 ]]; then
    [[ ! -s "$FAKE_SSH_LOG" && "$output" == *"transfer was partial"* && "$output" != *"Ran composer install"* && "$output" != *"Ran npm install"* ]]
  else
    grep -q 'composer install' "$FAKE_SSH_LOG"
    grep -q 'npm install' "$FAKE_SSH_LOG"
  fi
  printf 'PASS: transfer exit %s\n' "$code"
done
