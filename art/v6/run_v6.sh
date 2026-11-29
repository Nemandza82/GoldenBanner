#!/usr/bin/env bash
# Runs only the v6 part of tools/art/export_units.sh (optionally only lines matching a pattern): bash art/v6/run_v6.sh [grep-pattern]
set -e
cd "$(dirname "$0")/../.."
S="python tools/art/slice_sheet.py"
sed -n '/BEGIN v6/,$p' tools/art/export_units.sh | grep -E "${1:-.}" > "${TMPDIR:-/tmp}/v6_part.sh" || true
source "${TMPDIR:-/tmp}/v6_part.sh"
