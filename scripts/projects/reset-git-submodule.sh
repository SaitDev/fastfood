#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || -z $1 ]]; then
  printf 'Usage: %s <submodule-path>\n' "${0##*/}" >&2
  exit 2
fi

submodule_path=${1#./}
submodule_path=${submodule_path%/}

# Require an exact gitlink so a directory cannot select several submodules.
if ! IFS= read -r -d '' entry < <(git ls-files --stage -z -- ":(literal)$submodule_path") ||
  [[ $entry != '160000 '*" 0"$'\t'"$submodule_path" ]]; then
  printf 'No submodule at path: %s\n' "$1" >&2
  exit 1
fi

GIT_LITERAL_PATHSPECS=1 git submodule update --checkout --force -- "$submodule_path"
