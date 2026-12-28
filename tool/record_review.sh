#!/bin/bash
# Records the review of a commit on this machine, where tool/merge_pr.sh looks for it.
#   tool/record_review.sh <reviewed commit> pass|fail <report file>
# Nothing goes to GitHub. The record belongs to one commit, so a new commit needs a new review.
set -euo pipefail
if [ $# -ne 3 ]; then sed -n '2,4p' "$0" >&2; exit 2; fi
verdict=$2 report=$3
[[ "$verdict" =~ ^(pass|fail)$ ]] || { echo "The verdict is pass or fail. Got: $verdict" >&2; exit 2; }
[ -f "$report" ] && [ -r "$report" ] && [ -s "$report" ] ||
  { echo "The report $report is empty, missing, or not a readable file." >&2; exit 1; }
# HEAD or a branch name could have moved to a commit that nobody reviewed.
[[ "$1" =~ ^[0-9a-f]{40}$ ]] || { echo "Give the full name of the reviewed commit. Got: $1" >&2; exit 1; }
commit=$(git rev-parse --quiet --verify "$1^{commit}") || { echo "Unknown commit: $1" >&2; exit 1; }
# All worktrees share this folder, and Git never commits or pushes it.
folder=$(git rev-parse --path-format=absolute --git-common-dir)/yakada-reviews
mkdir -p "$folder"
# The rename keeps a failed write from leaving a verdict.
{ printf '%s\n\n' "$verdict"; cat "$report"; } > "$folder/$commit.new"
mv -f "$folder/$commit.new" "$folder/$commit"
echo "Recorded $verdict for $commit: $folder/$commit"
