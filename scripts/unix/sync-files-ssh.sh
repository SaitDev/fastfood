#!/usr/bin/env bash
set -euo pipefail

# Run from the Git working tree. SSH_REMOTE_DIR can be absolute or relative.
: "${SSH_HOST:?Set SSH_HOST to an SSH config alias}"
destination="$SSH_HOST:${SSH_REMOTE_DIR:-deployment/sftp-server}"
destination="${destination%/}/"
if [[ -z ${SSH_REMOTE_DIR:-} ]]; then
  printf 'Warning: SSH_REMOTE_DIR is unset or empty. Using %s\n' "$destination" >&2
fi

git rev-parse --show-prefix >/dev/null

git ls-files -co --exclude-standard --deduplicate -z |
  rsync -avz \
    --protect-args \
    --from0 \
    --files-from=- \
    --ignore-missing-args \
    -- ./ "$destination"
