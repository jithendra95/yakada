#!/bin/bash
# Publishes a review of a pull request: a comment, and the `review` status that main requires.
#   tool/post_review.sh <number> <reviewed commit> pass|fail <comment file>
# The status belongs to one commit, so a new push needs a new review.
set -euo pipefail
if [ $# -ne 4 ]; then sed -n '2,4p' "$0" >&2; exit 2; fi
pr=$1 commit=$2 verdict=$3 comment=$4
case "$verdict" in
  pass) state=success summary="Reviewed. No open findings." ;;
  fail) state=failure summary="The review found problems. See the comment." ;;
  *) echo "The verdict is pass or fail. Got: $verdict" >&2; exit 2 ;;
esac
[ -s "$comment" ] || { echo "The comment file $comment is empty or missing." >&2; exit 1; }
head=$(gh pr view "$pr" --json headRefOid --jq .headRefOid)
if [ "$head" != "$commit" ]; then
  echo "The review covers $commit, but the pull request is at $head. Review it again." >&2
  exit 1
fi
url=$({ printf '**Review: %s** for %s\n\n' "$verdict" "$commit"; cat "$comment"; } |
  gh pr comment "$pr" --body-file -)
gh api --silent "repos/{owner}/{repo}/statuses/$commit" -f state="$state" -f context=review \
  -f description="$summary" -f target_url="$url"
echo "Posted $verdict for $commit: $url"
