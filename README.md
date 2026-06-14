# Codex Complete Sound

Play a short completion sound when a Codex turn finishes.

This is a small macOS helper. It does not install a Codex plugin. Instead, it wraps Codex's existing `notify` command in `~/.codex/config.toml`, preserves the original notification behavior, and then plays a completion sound with `afplay`.

## Quick install

Ask Codex to install it for you:

```text
Please install Codex Complete Sound for me:
1. Clone https://github.com/sheepbox8646/codex-complete-sound
2. Run the repository's install.sh script
3. Use the default Directory.audio Notification "Complete" sound
4. Preserve my existing Codex notify behavior and only add the completion sound after it
5. After installing, manually test the wrapper and afplay once

If I want to switch sounds, I will provide a local audio path or audio URL. Re-run install.sh with that sound source.
```

Or install it yourself:

```bash
git clone https://github.com/sheepbox8646/codex-complete-sound
cd codex-complete-sound
bash install.sh
```

## Change the sound

Use a local audio file:

```bash
bash install.sh --sound-file /path/to/sound.mp3
```

Use an audio URL:

```bash
bash install.sh --sound-url https://example.com/sound.mp3
```

The installer keeps using the same Codex notify wrapper and only changes the sound file.

## Uninstall

```bash
bash uninstall.sh
```

The uninstall script restores the previous Codex `notify` command. Downloaded sound files are left in `~/.codex/complete-sound/`.

## Default sound

The default sound is Directory.audio's `Notification "Complete"`:

- Source page: <https://directory.audio/sound-effects/interface-ui/20276-notification-complete>
- MP3 used by this installer: <https://directory.audio/media/fc_local_media/audio_preview/complete-notification.mp3>

The source page states that the sound is licensed under Creative Commons 0. The official download requires login; this installer uses the public preview MP3 exposed by the page.

## How it works

Codex supports a top-level `notify` setting in `~/.codex/config.toml`. This project replaces that setting with a wrapper script:

1. Save your current `notify` command as `~/.codex/complete-sound/original-notify.sh`.
2. Set `notify` to `~/.codex/complete-sound/codex-notify-wrapper.sh`.
3. When Codex calls the wrapper, run the original notify command first.
4. Play `~/.codex/complete-sound/current-sound.mp3` with `/usr/bin/afplay`.

The installer also saves a full config backup in `~/.codex/complete-sound/`.

## Requirements

- macOS
- Codex with `~/.codex/config.toml`
- `python3`
- `curl`
- `/usr/bin/afplay`

The installer expects Codex's `notify` value to be a single-line TOML array of strings, which is the normal Codex format:

```toml
notify = ["/path/to/command", "arg"]
```

## Dry run

Preview changes without writing files:

```bash
bash install.sh --dry-run
bash uninstall.sh --dry-run
```

## License

The project code is licensed under the MIT License.

The default sound is not owned by this project. See the Directory.audio source page for its CC0 license statement.
