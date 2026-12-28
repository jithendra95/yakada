#!/bin/bash
# Installs a pre-commit hook that checks the format and runs the analyzer.
# Tests stay in tool/check.sh. Skip the hook once with `git commit --no-verify`.
set -euo pipefail
cd "$(dirname "$0")/.."
hook="$(git rev-parse --git-path hooks)/pre-commit"
if [ -e "$hook" ] && ! grep -q "tool/check.sh --fast" "$hook"; then
  echo "Kept the existing hook $hook. Add this line to it: tool/check.sh --fast" >&2
  exit 1
fi
mkdir -p "$(dirname "$hook")"
cat >"$hook" <<'HOOK'
#!/bin/bash
# Installed by tool/install_hooks.sh.
exec tool/check.sh --fast
HOOK
chmod +x "$hook"
echo "Installed $hook"
