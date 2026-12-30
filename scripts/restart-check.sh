#!/bin/sh
# Exercise the packaged Python task store, never the user's history.
set -eu
: "${RESTART_CHECK_DIR:?use the workspace verification runner}"
root="$(cd "$(dirname "$0")/.." && pwd -P)"
python="$root/.venv/bin/python"
cd "$RESTART_CHECK_DIR"
exec "$python" -I -B "$root/scripts/check_task_restart.py" "$@"
