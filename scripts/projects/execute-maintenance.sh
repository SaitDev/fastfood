#!/usr/bin/env bash
# Choose "Run in Terminal" when opening this file from Mint's file manager.
# sudo may request your password.
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec bash "$script_dir/app-maintenance.sh" --apply
