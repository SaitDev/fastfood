#!/bin/sh
set -eu

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  printf 'Run this script from inside the Git repository you want to configure.\n' >&2
  exit 1
fi

git config --local --replace-all user.name SaitDev
git config --local --replace-all user.email SaitDev@users.noreply.github.com
