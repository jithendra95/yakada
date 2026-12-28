#!/bin/bash
# Prints line coverage per layer as a Markdown table.
# Run `tool/check.sh --coverage` first. Files that no test loads do not count.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "| Layer | Lines | Covered |"
echo "|---|---|---|"
awk -F'[:,]' '
  /^SF:/ { file = $2; split(file, part, "/"); skip = file ~ /\.g\.dart$/ }
  /^DA:/ && !skip {
    line = file ":" $2
    if (!(line in layer)) { layer[line] = part[2]; total[part[2]]++; all++ }
    if ($3 > 0 && !(line in hit)) { hit[line] = 1; covered[part[2]]++; allCovered++ }
  }
  END {
    for (name in total)
      printf "| `%s` | %d | %.0f%% |\n", name, total[name], 100 * covered[name] / total[name] | "sort"
    close("sort")
    printf "| Total | %d | %.0f%% |\n", all, 100 * allCovered / all
  }
' coverage/core.info coverage/ui.info
