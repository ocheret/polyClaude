# polyClaude

A single bash script (`polyClaude`) that launches Claude Code with one of several saved
logins. `install.sh` symlinks it into `~/.local/bin`; `README.md` is the user-facing doc.

## Core mechanism

- Each profile is an isolated Claude Code config dir, passed via `CLAUDE_CONFIG_DIR`.
- Claude Code keys its macOS Keychain login entry on the config dir path, so moving or
  renaming a config dir logs that profile out. That's why config dirs live in
  `configs/<nick>.<epoch>/` and stay apart from `profiles/<nick>/`. The path is stored as
  `CONFIG_DIR` in `profile.conf`. `rename` moves only `profiles/<nick>`; never move a config dir.
- The built-in profile (`BUILTIN=1`, created once on first run, guarded by `.initialized`)
  is the user's original `~/.claude`: launch it with `CLAUDE_CONFIG_DIR` *unset*.
  `remove` on it only unregisters it and never touches `~/.claude`.
- `login` profiles unset `ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN` at launch so an inherited
  key can't override the account. `apikey` profiles export `ANTHROPIC_API_KEY` from the Keychain
  (service `polyclaude`, account = nickname).
- Launch ends in `exec claude "$@"`. Every arg after the nickname passes straight through.

## Constraints when editing

- **Must run on macOS's stock bash 3.2**: no associative arrays, `mapfile`, `${var,,}`,
  `declare -n`, or `|&`. Uses `set -euo pipefail`.
- Dependencies are only what macOS ships (`security`, `sed`, optional `jq`), plus optional `fzf`.
  The script must keep working when `jq` or `fzf` is missing.
- Never pass API keys as command-line arguments (they show in `ps`). `key_save` pipes the
  command into `security -i` on stdin instead. Keys are validated as `[A-Za-z0-9_-]` so
  that quoting stays safe.
- Interactive prompts read from `/dev/tty` (via `ask`), and menus/info go to stderr, so
  stdout carries only return values from `$(pick_menu)` etc. Keep it that way.
- Nicknames: `[A-Za-z0-9._-]`, no leading `.`/`-`, not in `$RESERVED`. Add any new subcommand
  name to `RESERVED` as well as the `main` case.
- Create the profile only after all prompts succeed (e.g. collect the API key first),
  so a failed `add` leaves nothing behind.

## Testing

There is no test suite. Test in a sandbox; never against the real `~/.config/polyclaude`:

```sh
export POLYCLAUDE_HOME=$SCRATCH/home            # isolated profile store
export POLYCLAUDE_CLAUDE_BIN=$SCRATCH/fake-claude  # script that echoes args + CLAUDE_CONFIG_DIR,
export NO_COLOR=1                               #   POLYCLAUDE_PROFILE, and whether ANTHROPIC_API_KEY is set
```

- Interactive flows (menu, `add`, `remove`, key prompts) need a real pty: drive them with
  a small Python `pty.fork()` script. Send `\r` for Enter (fzf runs in raw mode), and kill
  the child on timeout. macOS has no `timeout` command, and piping into `script` races the prompts.
- fzf is installed at `/opt/homebrew/bin/fzf`, which may not be on the agent shell's PATH.
  Set `POLYCLAUDE_NO_FZF=1` to test the numbered menu.
- API-key tests write real Keychain items: use throwaway nicknames and confirm they're
  gone afterwards (`security find-generic-password -s polyclaude -a <nick>`).
- To check that isolation really works with Claude Code:
  `CLAUDE_CONFIG_DIR=<fresh dir> claude auth status` should report `"loggedIn": false`.
- Always run `bash -n polyClaude` after edits.
