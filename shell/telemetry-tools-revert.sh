#!/bin/bash
# Undo telemetry-tools.sh: restore the values saved before its first run.
exec "$(dirname "$0")/telemetry-tools.sh" --revert
