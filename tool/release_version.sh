#!/bin/bash
# Checks a release version and prints its name and Android version code.
# The code rises with the version, so each release installs over the last one.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1#v}"
number='(0|[1-9][0-9]{0,2})'
if ! [[ "$version" =~ ^$number\.$number\.$number$ ]]; then
  echo "Use a version such as 1.2.0. Got: $1" >&2
  exit 1
fi
code() { local IFS=.; set -- $1; echo $(($1 * 1000000 + $2 * 1000 + $3)); }
latest=$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' | sed 's/^v//' | sort -V | tail -1)
if [ -n "$latest" ] && [ "$(code "$version")" -le "$(code "$latest")" ]; then
  echo "Version $version must be higher than the latest release, $latest." >&2
  exit 1
fi
if [ "$(code "$version")" -eq 0 ]; then echo "Version 0.0.0 is not valid." >&2; exit 1; fi
echo "name=$version"
echo "code=$(code "$version")"
