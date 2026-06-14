#!/usr/bin/env bash
set -euo pipefail

PROJECT_NAME="Codex Complete Sound"
DEFAULT_SOUND_URL="https://directory.audio/media/fc_local_media/audio_preview/complete-notification.mp3"
DEFAULT_SOUND_PAGE="https://directory.audio/sound-effects/interface-ui/20276-notification-complete"
INSTALL_DIR="${CODEX_COMPLETE_SOUND_HOME:-$HOME/.codex/complete-sound}"
CODEX_CONFIG="${CODEX_CONFIG:-$HOME/.codex/config.toml}"
WRAPPER_PATH="$INSTALL_DIR/codex-notify-wrapper.sh"
ORIGINAL_NOTIFY_SCRIPT="$INSTALL_DIR/original-notify.sh"
SOUND_PATH="$INSTALL_DIR/current-sound.mp3"
STATE_PATH="$INSTALL_DIR/state.env"
DRY_RUN=0
SOUND_FILE=""
SOUND_URL="$DEFAULT_SOUND_URL"

usage() {
  cat <<'USAGE'
Install Codex Complete Sound.

Usage:
  bash install.sh [--dry-run] [--sound-file /path/to/sound.mp3]
  bash install.sh [--dry-run] [--sound-url https://example.com/sound.mp3]

Options:
  --dry-run             Show planned changes without writing files.
  --sound-file PATH     Use a local audio file instead of the default sound.
  --sound-url URL       Download an audio file from a URL.
  -h, --help            Show this help.
USAGE
}

log() {
  printf '%s\n' "$*"
}

fail() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --sound-file)
      [ "$#" -ge 2 ] || fail "--sound-file requires a path"
      SOUND_FILE="$2"
      SOUND_URL=""
      shift 2
      ;;
    --sound-url)
      [ "$#" -ge 2 ] || fail "--sound-url requires a URL"
      SOUND_URL="$2"
      SOUND_FILE=""
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      fail "Unknown argument: $1"
      ;;
  esac
done

[ "$(uname -s)" = "Darwin" ] || fail "$PROJECT_NAME currently supports macOS only."
require_command python3
require_command /usr/bin/afplay
require_command curl
require_command cp
require_command chmod

[ -f "$CODEX_CONFIG" ] || fail "Codex config not found: $CODEX_CONFIG"
if [ -n "$SOUND_FILE" ] && [ ! -f "$SOUND_FILE" ]; then
  fail "Sound file not found: $SOUND_FILE"
fi

log "$PROJECT_NAME installer"
log "Codex config: $CODEX_CONFIG"
log "Install dir:  $INSTALL_DIR"
if [ -n "$SOUND_FILE" ]; then
  log "Sound file:   $SOUND_FILE"
else
  log "Sound URL:    $SOUND_URL"
fi

if [ "$DRY_RUN" -eq 1 ]; then
  log ""
  log "Dry run only. Planned changes:"
  log "- Create or update $INSTALL_DIR"
  log "- Store the completion sound at $SOUND_PATH"
  log "- Install notify wrapper at $WRAPPER_PATH"
  log "- Preserve the current Codex notify command in $ORIGINAL_NOTIFY_SCRIPT"
  log "- Update top-level notify in $CODEX_CONFIG to call the wrapper"
  exit 0
fi

mkdir -p "$INSTALL_DIR"
CONFIG_BACKUP="$INSTALL_DIR/config.toml.backup.$(date -u +%Y%m%dT%H%M%SZ)"
cp "$CODEX_CONFIG" "$CONFIG_BACKUP"

python3 - "$CODEX_CONFIG" "$WRAPPER_PATH" "$ORIGINAL_NOTIFY_SCRIPT" "$STATE_PATH" <<'PY'
import ast
import os
import shlex
import sys
from pathlib import Path

config_path = Path(sys.argv[1])
wrapper_path = Path(sys.argv[2])
original_script_path = Path(sys.argv[3])
state_path = Path(sys.argv[4])

lines = config_path.read_text(encoding="utf-8").splitlines(keepends=True)
notify_index = None
notify_value = None
for index, line in enumerate(lines):
    stripped = line.strip()
    if stripped.startswith("notify") and "=" in stripped:
        key, value = stripped.split("=", 1)
        if key.strip() == "notify":
            notify_index = index
            notify_value = value.strip()
            break

wrapper_notify = f'notify = [{wrapper_path.as_posix()!r}]'.replace("'", '"') + "\n"

original_command = []
if notify_value:
    if wrapper_path.as_posix() in notify_value:
        if original_script_path.exists():
            original_command = []
        else:
            raise SystemExit("Codex notify already points at this wrapper, but the original notify backup is missing.")
    else:
        try:
            parsed = ast.literal_eval(notify_value)
        except Exception as exc:
            raise SystemExit(f"Could not parse existing notify value: {exc}")
        if not isinstance(parsed, list) or not all(isinstance(item, str) for item in parsed):
            raise SystemExit("Existing notify must be a single-line array of strings.")
        original_command = parsed

if original_command and not original_script_path.exists():
    script = "#!/usr/bin/env bash\nset -euo pipefail\n"
    script += "exec " + " ".join(shlex.quote(part) for part in original_command) + ' "$@"\n'
    original_script_path.write_text(script, encoding="utf-8")
    original_script_path.chmod(0o755)

if notify_index is None:
    lines.insert(0, wrapper_notify)
else:
    lines[notify_index] = wrapper_notify
config_path.write_text("".join(lines), encoding="utf-8")

state_path.write_text("", encoding="utf-8")
PY

cat > "$STATE_PATH" <<EOF
CODEX_CONFIG=$(printf '%q' "$CODEX_CONFIG")
LAST_CONFIG_BACKUP=$(printf '%q' "$CONFIG_BACKUP")
DEFAULT_SOUND_PAGE=$(printf '%q' "$DEFAULT_SOUND_PAGE")
EOF

if [ -n "$SOUND_FILE" ]; then
  cp "$SOUND_FILE" "$SOUND_PATH"
else
  curl -fsSL "$SOUND_URL" -o "$SOUND_PATH"
fi

cat > "$WRAPPER_PATH" <<EOF
#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR=$(printf '%q' "$INSTALL_DIR")
ORIGINAL_NOTIFY_SCRIPT="\$INSTALL_DIR/original-notify.sh"
SOUND_PATH="\$INSTALL_DIR/current-sound.mp3"

if [ -x "\$ORIGINAL_NOTIFY_SCRIPT" ]; then
  "\$ORIGINAL_NOTIFY_SCRIPT" "\$@" || true
fi

if [ -f "\$SOUND_PATH" ]; then
  /usr/bin/afplay "\$SOUND_PATH" >/dev/null 2>&1 || true
fi
EOF
chmod +x "$WRAPPER_PATH"

log ""
log "Installed $PROJECT_NAME."
log "Config backup: $CONFIG_BACKUP"
log "Default sound source: $DEFAULT_SOUND_PAGE"
log ""
log "Test playback:"
log "  /usr/bin/afplay $(printf '%q' "$SOUND_PATH")"
log ""
log "Test wrapper:"
log "  $(printf '%q' "$WRAPPER_PATH")"
