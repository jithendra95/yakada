#!/bin/bash
# Merges a pull request only if every merge rule holds. It is the only way an agent merges.
#   tool/merge_pr.sh <number>            checks, then merges
#   tool/merge_pr.sh <number> --check    checks only
set -euo pipefail
pr="${1:-}" option="${2:-}"
if ! [[ "$pr" =~ ^[0-9]+$ ]] || ! [[ "$option" =~ ^(--check)?$ ]]; then
  echo "Usage: tool/merge_pr.sh <number> [--check]" >&2
  exit 2
fi

# Always apply the rules that are on main, so a branch cannot loosen its own gate.
if [ -z "${YAKADA_RULES_FROM_MAIN:-}" ]; then
  git fetch --quiet origin main
  rules=$(git show FETCH_HEAD:tool/merge_pr.sh 2>/dev/null) ||
    { echo "HOLD tool/merge_pr.sh is not on main yet. The user merges this one." >&2; exit 1; }
  YAKADA_RULES_FROM_MAIN=1 exec bash -c "$rules" tool/merge_pr.sh "$@"
fi

# The user merges changes to these files. Agents take their orders from the first group,
# a mistake in the second loses workouts, and CI does not compile the third.
protected='^(\.claude/|\.github/|tool/|(.*/)?(CLAUDE|AGENTS)(\.local)?\.md$)'
protected+='|^lib/data/(backup/|db/(tables|database)(\.g)?\.dart$)'
protected+='|^(android|ios)/|^pubspec\.(yaml|lock)$'

status=0
hold() { echo "HOLD $1" >&2; status=1; }

view=$(gh pr view "$pr" --json state,isDraft,baseRefName,headRefOid,isCrossRepository,mergeStateStatus,statusCheckRollup)
field() { jq -r "$1" <<<"$view"; }
head=$(field .headRefOid)

[ "$(field .state)" = OPEN ] || hold "The pull request is not open."
[ "$(field .isDraft)" = false ] || hold "The pull request is a draft."
[ "$(field .baseRefName)" = main ] || hold "The base is not main. Merge its base first."
[ "$(field .isCrossRepository)" = false ] || hold "It comes from a fork. The user merges it."
[ "$(field '[.statusCheckRollup[] | select(.__typename == "CheckRun" and .name == "test")] | length > 0 and all(.conclusion == "SUCCESS")')" = true ] ||
  hold "The test check has not passed on $head."
[ "$(field '[.statusCheckRollup[] | select(.__typename == "StatusContext" and .context == "review")] | length > 0 and all(.state == "SUCCESS")')" = true ] ||
  hold "No passing review of $head. Follow the review-pr skill."
[ "$(field .mergeStateStatus)" = CLEAN ] ||
  hold "GitHub reports $(field .mergeStateStatus): a conflict, an open comment thread, or a missing check."

files=$(gh api --paginate "repos/{owner}/{repo}/pulls/$pr/files" --jq '.[] | .filename, (.previous_filename // empty)')
[ -n "$files" ] || hold "Could not read the changed files."
if guarded=$(grep -E "$protected" <<<"$files"); then
  hold "The user merges changes to protected files:"
  sort -u <<<"$guarded" | sed 's/^/  /' >&2
fi

main=$(gh run list --workflow checks.yml --branch main --event push --limit 1 --json conclusion --jq '.[0].conclusion')
[ "$main" = success ] || hold "The checks on main are not green (${main:-running}). Wait for them or fix main first."

[ "$status" -eq 0 ] || exit 1
echo "PASS $head meets every merge rule."
[ -z "$option" ] || exit 0
gh pr merge "$pr" --merge --match-head-commit "$head"
gh pr view "$pr" --json state,mergedAt --jq '"\(.state) \(.mergedAt)"'
