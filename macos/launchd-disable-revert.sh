#!/bin/bash
# Undo launchd-disable.sh: enable every service from launchd-disable.list again, then reboot.
exec "$(dirname "$0")/launchd-disable.sh" --revert "$@"
