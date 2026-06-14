#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="${CODEX_COMPLETE_SOUND_HOME:-$HOME/.codex/complete-sound}"
CODEX_CONFIG="${CODEX_CONFIG:-$HOME/.codex/config.toml}"
WRAPPER_PATH="$INSTALL_DIR/codex-notify-wrapper.sh"
ORIGINAL_NOTIFY_SCRIPT="$INSTALL_DIR/original-notify.sh"
DRY_RUN=0

usage() {
  cat <<'USAGE'
Uninstall Codex Complete Sound and restore the previous Codex notify command.

Usage:
  bash uninstall.sh [--dry-run]

Options:
  --dry-run   Show planned changes without writing files.
  -h, --help  Show this help.
USAGE
}

fail() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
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

[ -f "$CODEX_CONFIG" ] || fail "Codex config not found: $CODEX_CONFIG"
command -v python3 >/dev/null 2>&1 || fail "Required command not found: python3"

printf 'Codex config: %s\n' "$CODEX_CONFIG"
printf 'Install dir:  %s\n' "$INSTALL_DIR"

if [ "$DRY_RUN" -eq 1 ]; then
  printf '\nDry run only. Planned changes:\n'
  printf -- '- Restore top-level notify in %s from %s\n' "$CODEX_CONFIG" "$ORIGINAL_NOTIFY_SCRIPT"
  printf -- '- Leave downloaded sound files in %s\n' "$INSTALL_DIR"
  exit 0
fi

python3 - "$CODEX_CONFIG" "$WRAPPER_PATH" "$ORIGINAL_NOTIFY_SCRIPT" <<'PY'
import shlex
import sys
from pathlib import Path

config_path = Path(sys.argv[1])
wrapper_path = Path(sys.argv[2])
original_script_path = Path(sys.argv[3])

lines = config_path.read_text(encoding="utf-8").splitlines(keepends=True)
notify_index = None
for index, line in enumerate(lines):
    stripped = line.strip()
    if stripped.startswith("notify") and "=" in stripped:
        key, _ = stripped.split("=", 1)
        if key.strip() == "notify":
            notify_index = index
            break

if notify_index is None:
    raise SystemExit("No top-level notify entry found.")

if wrapper_path.as_posix() not in lines[notify_index]:
    raise SystemExit("Codex notify does not point at the Codex Complete Sound wrapper.")

if original_script_path.exists():
    script_lines = original_script_path.read_text(encoding="utf-8").splitlines()
    exec_line = next((line for line in script_lines if line.startswith("exec ")), "")
    if not exec_line:
        raise SystemExit("Original notify script is missing its exec line.")
    command = shlex.split(exec_line[5:].replace(' "$@"', ""))
    restored = "notify = [" + ", ".join(repr(part).replace("'", '"') for part in command) + "]\n"
    lines[notify_index] = restored
else:
    del lines[notify_index]

config_path.write_text("".join(lines), encoding="utf-8")
PY

printf '\nUninstalled Codex Complete Sound.\n'
printf 'Downloaded sounds were left in %s\n' "$INSTALL_DIR"
