#!/bin/bash
# Undo defaults.sh: restore the values saved before its first run.
exec "$(dirname "$0")/defaults.sh" --revert
