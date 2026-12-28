#!/bin/bash
# Records the review of a commit on this machine, where tool/merge_pr.sh looks for it.
#   tool/record_review.sh <reviewed commit> pass|fail <report file>
# Nothing goes to GitHub. The record belongs to one commit, so a new commit needs a new review.
set -euo pipefail
if [ $# -ne 3 ]; then sed -n '2,4p' "$0" >&2; exit 2; fi
verdict=$2 report=$3
[[ "$verdict" =~ ^(pass|fail)$ ]] || { echo "The verdict is pass or fail. Got: $verdict" >&2; exit 2; }
[ -s "$report" ] || { echo "The report file $report is empty or missing." >&2; exit 1; }
commit=$(git rev-parse --quiet --verify "$1^{commit}") || { echo "Unknown commit: $1" >&2; exit 1; }
# All worktrees share this folder, and Git never commits or pushes it.
folder=$(git rev-parse --path-format=absolute --git-common-dir)/yakada-reviews
mkdir -p "$folder"
{ printf '%s\n\n' "$verdict"; cat "$report"; } > "$folder/$commit"
echo "Recorded $verdict for $commit: $folder/$commit"
