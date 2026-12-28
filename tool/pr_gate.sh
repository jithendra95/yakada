#!/bin/bash
# Checks that a branch is ready for a pull request, then runs tool/check.sh.
#   --base <branch>  compares with another branch than main
#   --quick          skips tool/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."
base=main quick=''
while [ $# -gt 0 ]; do
  case "$1" in
    --base) base="${2:?--base needs a branch}"; shift 2 ;;
    --quick) quick=1; shift ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

status=0
fail() { echo "FAIL $1" >&2; status=1; }

branch=$(git branch --show-current)
git fetch --quiet origin "$base"
target=$(git rev-parse FETCH_HEAD)
if ! fork=$(git merge-base "$target" HEAD); then
  echo "FAIL This branch shares no history with origin/$base." >&2
  exit 1
fi
changed=$(git diff --name-only "$fork" HEAD)
touches() { grep -qE "$1" <<<"$changed"; }
number() { git show "$1:$2" 2>/dev/null | grep -oE "$3" | grep -oE '[0-9]+' | head -1 || true; }
# Fails unless the number that pattern $2 finds in file $1 is higher than on the base.
raised() {
  local old new
  old=$(number "$target" "$1" "$2") new=$(number HEAD "$1" "$2")
  if [ -z "$old" ] || [ -z "$new" ]; then fail "$1: found no version to compare."
  elif [ "$new" -le "$old" ]; then fail "$1: raise the version. It is $new, and $base has $old."; fi
}

if [ -z "$branch" ] || [ "$branch" = main ] || [ "$branch" = "$base" ]; then
  fail "Create a topic branch first."
fi
[ -n "$changed" ] || fail "No commits on top of origin/$base."
[ -z "$(git status --porcelain)" ] || fail "Commit or remove the changes that git status lists."
if ! git merge-tree --write-tree "$target" HEAD >/dev/null 2>&1; then
  fail "The branch conflicts with origin/$base. Merge the base into it."
fi
# A schema change alters both files. A new comment or a drift update alters only one.
if touches '^lib/data/db/tables\.dart$' && touches '^lib/data/db/database\.g\.dart$'; then
  raised lib/data/db/database.dart 'schemaVersion => [0-9]+'
fi
if touches '^assets/data/exercises\.json$'; then
  raised assets/data/exercises.json '"version": *[0-9]+'
fi
if touches '^(lib|assets|android|ios)/' && ! touches '^CHANGELOG\.md$'; then
  echo "NOTE CHANGELOG.md has no change. Add a line if users notice this change."
fi

[ "$status" -eq 0 ] || exit 1
echo "PASS branch: $branch is ready to compare with origin/$base"
[ -n "$quick" ] || exec tool/check.sh
