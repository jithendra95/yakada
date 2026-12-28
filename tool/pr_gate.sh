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
before=$status status=0
# A push publishes every commit, so look at each one and not only at the final files.
log() { git -c core.quotePath=false log --cc "$@" "$fork..HEAD"; }
unwanted='\.(jks|keystore|p12|pfx|pem|key|apk|aab|ipa|db(-wal|-shm)?|sqlite3?|csv|zip|log)$'
unwanted+='|(^|/)(\.env(\..*)?|key\.properties|settings\.local\.json|(yakada|my[-_]?workout)-[^/]*\.json)$'
if found=$(log --format= --name-only --diff-filter=d | grep -iE "$unwanted" | grep -vE '^test/.*\.csv$|\.env\.example$'); then
  fail "Private files, exports, or build results: $(sort -u <<<"$found" | tr '\n' ' ')"
fi
large=$(git rev-list --objects "$fork..HEAD" | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' |
  awk '$1 == "blob" && $2 > 1000000 { print $3 }')
[ -z "$large" ] || fail "Files over 1 MB: $large"
added=$(log --format=%B --no-patch; log --format= -p | grep -aE '^ ?\+' || true)
holds() { grep -qE -e "$1" <<<"$added"; }
if holds 'BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9_]{30}|AKIA[A-Z0-9]{16}|AIza[A-Za-z0-9_-]{30}|xox[abprs]-[A-Za-z0-9]|sk-ant-[A-Za-z0-9]|(store|key)Password=[A-Za-z0-9]{6}'; then
  fail "A commit contains a key, a token, or a password."
fi
# Version 0.4.0 and earlier marked a backup with my_workout.
if holds '"app": *"(yakada|my_workout)"'; then fail "A commit contains a workout backup."; fi
# Home folders of any machine: plain, escaped in JSON, on Windows, and with dashes as in Claude folder names.
# A letter before the slash means a path in the project, such as features/home/.
paths=$(grep -oE '(^|[^A-Za-z0-9._-])(\\?/(Users|home)\\?/|[A-Za-z]:\\+Users\\+|-Users-)[A-Za-z0-9][A-Za-z0-9._-]*' <<<"$added" |
  grep -vE '(Users|home)[^A-Za-z]+(Shared|runner)$' || true)
if [ -n "$paths" ] || grep -qF -e "$HOME" -e "${HOME//\//-}" <<<"$added"; then
  fail "A commit contains the path of a home folder."
fi
if grep -qiE '[a-z0-9._%+-]+@(gmail|googlemail|outlook|hotmail|live|icloud|me|yahoo|proton|protonmail)\.[a-z]' <<<"$added"; then
  fail "A commit contains a personal email address."
fi
people=$(log --format='%ae%n%ce' --no-patch)
if [ -n "$people" ] && grep -qvE '@users\.noreply\.github\.com$|@github\.com$|^noreply@' <<<"$people"; then
  fail "The author or committer of a commit has an email address that is not a noreply address."
fi
if [ "$status" -ne 0 ]; then
  echo "A later commit does not remove content from history. Rewrite the commit if you have not pushed it." >&2
  echo "If you have pushed it, tell the user what is public, and continue on a new branch." >&2
fi
status=$((status | before))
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
