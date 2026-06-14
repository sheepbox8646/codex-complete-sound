#!/usr/bin/env bash
set -euo pipefail

# This template is copied and filled by install.sh.
INSTALL_DIR="${CODEX_COMPLETE_SOUND_HOME:-$HOME/.codex/complete-sound}"
ORIGINAL_NOTIFY_SCRIPT="$INSTALL_DIR/original-notify.sh"
SOUND_PATH="$INSTALL_DIR/current-sound.mp3"

if [ -x "$ORIGINAL_NOTIFY_SCRIPT" ]; then
  "$ORIGINAL_NOTIFY_SCRIPT" "$@" || true
fi

if [ -f "$SOUND_PATH" ]; then
  /usr/bin/afplay "$SOUND_PATH" >/dev/null 2>&1 || true
fi
