#!/bin/bash
set -euo pipefail
project_dir=$(cd "$(dirname "$0")/.." && pwd -P)
exec /usr/bin/python3 -B "$project_dir/scripts/build.py" "$@"
