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
# The last group holds the rules that the checks apply.
protected='^(\.github/|tool/|(.*/)?(\.claude/|\.mcp\.json$|(CLAUDE|AGENTS)(\.local)?\.md$))'
protected+='|^lib/data/(backup|db)/'
protected+='|^(android|ios)/|^pubspec\.(yaml|lock)$'
protected+='|(^|/)analysis_options\.yaml$|^test/architecture_test\.dart$'

status=0
hold() { echo "HOLD $1" >&2; status=1; }

field() { jq -r "$1" <<<"$view"; }
# GitHub reports UNKNOWN for a few seconds while it computes the merge state.
for _ in 1 2 3 4 5; do
  view=$(gh pr view "$pr" --json state,isDraft,baseRefName,headRefOid,isCrossRepository,mergeStateStatus,statusCheckRollup)
  [ "$(field .mergeStateStatus)" = UNKNOWN ] || break
  sleep 2
done
head=$(field .headRefOid)

[ "$(field .state)" = OPEN ] || hold "The pull request is not open."
[ "$(field .isDraft)" = false ] || hold "The pull request is a draft."
[ "$(field .baseRefName)" = main ] || hold "The base is not main. Merge its base first."
[ "$(field .isCrossRepository)" = false ] || hold "It comes from a fork. The user merges it."
[ "$(field '[.statusCheckRollup[] | select(.__typename == "CheckRun" and .name == "test")] | max_by(.startedAt) | .conclusion')" = SUCCESS ] ||
  hold "The latest test check has not passed on $head."
# tool/record_review.sh writes this file. The first line is the verdict.
review=$(git rev-parse --path-format=absolute --git-common-dir)/yakada-reviews/$head
[ "$(sed -n 1p "$review" 2>/dev/null)" = pass ] ||
  hold "No passing review of $head on this machine. Follow the review-pr skill."
[ "$(field .mergeStateStatus)" = CLEAN ] ||
  hold "GitHub reports $(field .mergeStateStatus). Look for a conflict, an open comment thread, or a missing check. Run this again after UNKNOWN."
# Then the merge result equals the tested and reviewed commit, even if main itself is broken.
[ "$(gh api "repos/{owner}/{repo}/compare/main...$head" --jq .behind_by)" = 0 ] ||
  hold "The branch lacks commits from main. Merge main into it, then test and review it again."

files=$(gh api --paginate "repos/{owner}/{repo}/pulls/$pr/files" --jq '.[] | .filename, (.previous_filename // empty)')
[ -n "$files" ] || hold "Could not read the changed files."
if guarded=$(grep -iE "$protected" <<<"$files"); then
  hold "The user merges changes to protected files:"
  sort -u <<<"$guarded" | sed 's/^/  /' >&2
fi

[ "$status" -eq 0 ] || exit 1
echo "PASS $head meets every merge rule."
[ -z "$option" ] || exit 0
gh pr merge "$pr" --merge --match-head-commit "$head"
gh pr view "$pr" --json state,mergedAt --jq '"\(.state) \(.mergedAt)"'
