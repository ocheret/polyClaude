# Multiple Claude logins in Claude Desktop and the VS Code extension

Research notes from 2026-12-08. **Nothing here is implemented, and polyClaude is unchanged.**

The findings come from read-only inspection of the installed Claude.app (18.35363.2) and the
VS Code extension `anthropic.claude-code` (2.1.337) on macOS. Anything marked *untested* still
needs to be tried.

---

## 1. Claude Desktop

### What the app bundle shows

- **`CLAUDE_USER_DATA_DIR` will not work.** The code honours it only in dev/test builds. Signed
  release builds delete it from the environment and log:
  `"[user-data-dir] CLAUDE_USER_DATA_DIR is set and signed builds ignore it ... this launch uses the default data folder"`.
- The app takes Electron's single-instance lock (`app.requestSingleInstanceLock`). That lock is
  tied to the data folder, so a copy started with a **different data folder** is not blocked by
  the first copy.
- The app checks for Chromium's `--user-data-dir` switch: its reset-app-data code reads
  `app.commandLine.hasSwitch("user-data-dir")`. So the switch is expected and does something.
- The bundle mentions `CLAUDE_CONFIG_DIR` many times, probably for the built-in Code tab and the
  Claude Code agents it launches.

### Recipe (*untested*)

```sh
# One data folder per account. Never rename or move a folder once you have signed in with it.
open -n -a Claude --args --user-data-dir="$HOME/Library/Application Support/Claude-work"
open -n -a Claude --args --user-data-dir="$HOME/Library/Application Support/Claude-personal"
```

- `-n` makes macOS start a new copy instead of bringing the running one to the front.
- Each data folder keeps its own cookies and session, so each copy can be signed in to a
  different account.
- Plain `open -a Claude`, or clicking the Dock icon, still uses the default folder
  (`~/Library/Application Support/Claude`).
- For convenience, add a small `claude-desktop <nick>` script, or an Automator/Shortcuts app for
  each account, that runs the line above.

### Risks to check

1. **Sign-in callback.** If sign-in returns through a `claude://` link, macOS delivers it to
   the copy that is already running (or the one registered first), not the one that asked.
   Sign-in in the second copy could then fail or land in the wrong copy. Workaround to try: sign
   in to each data folder while it is the only copy running.
2. **Auto-update.** Two copies running while an update installs may misbehave.
3. **Code tab.** The Code tab inside the desktop app may still use `~/.claude`, the default
   Claude Code login, whichever account the desktop app is signed in to. Check whether the desktop
   app passes `CLAUDE_CONFIG_DIR` through when you launch it with that variable set.
4. **Shared settings.** Shared items such as the Keychain "Claude Safe Storage" key are only
   encryption keys, which should be fine. MCP config (`claude_desktop_config.json`) lives in each
   data folder, so every account needs its own copy.

### Known-good fallback

Use claude.ai in a **separate browser profile** for each account (Chrome/Edge/Firefox profiles),
or make a Safari **"Add to Dock"** web app for each account. Each web app has its own cookie
storage. You lose desktop-only features such as local MCP servers, the Code tab and
computer use.

---

## 2. VS Code Claude Code extension

### What the extension manifest shows

| Setting | Scope | Notes |
|---|---|---|
| `claudeCode.environmentVariables` | **machine** | Environment variables for the Claude process |
| `claudeCode.claudeProcessWrapper` | **machine** | "Start Claude Code through the program at this path. The program gets the path of the bundled Claude Code as its first argument, if there is one. Not used in the terminal." |
| `claudeCode.useTerminal` | – | When on, the wrapper is **not** used |

VS Code ignores **machine** scope settings in a project's `.vscode/settings.json`. They work
only in user settings, which belong to a VS Code profile. So you can't choose a login per
project in workspace settings.

### Option A (recommended): process wrapper + unmodified polyClaude

polyClaude's `launch()` (`polyClaude:345-375`) already does everything the extension needs:

- It sets or unsets `CLAUDE_CONFIG_DIR`. The built-in profile leaves it unset.
- It unsets inherited `ANTHROPIC_AUTH_TOKEN` / `CLAUDE_CODE_OAUTH_TOKEN`, and either loads
  `ANTHROPIC_API_KEY` from the Keychain or unsets it.
- It honours `POLYCLAUDE_CLAUDE_BIN`, so it can run the extension's bundled binary.
- It writes only to **stderr** and `~/.config/polyclaude/polyclaude.log`, so stdout stays clean
  for the extension's protocol.
- It ends in `exec`, so the extension's process handling stays intact.

The wrapper only has to choose a nickname for the project. Here it reads a `.polyclaude` marker
file, searching upward from the working directory:

```bash
#!/bin/bash
# ~/.local/bin/claude-vscode-wrapper   (chmod +x)
# The extension passes the path of its bundled claude as $1, if there is one.
if [ -x "$1" ]; then bin="$1"; shift; else bin=claude; fi

d="$PWD"; nick=""
while [ "$d" != "/" ]; do
  if [ -f "$d/.polyclaude" ]; then nick=$(head -n1 "$d/.polyclaude"); break; fi
  d=$(dirname "$d")
done

# No marker: behave exactly as if no wrapper were set (default ~/.claude login).
[ -n "$nick" ] || exec "$bin" "$@"

# Use an absolute path: a VS Code started from the Dock may not have ~/.local/bin on PATH.
POLYCLAUDE_CLAUDE_BIN="$bin" exec "$HOME/.local/bin/polyClaude" "$nick" "$@"
```

VS Code **user** settings (`settings.json`):

```json
"claudeCode.claudeProcessWrapper": "/Users/<you>/.local/bin/claude-vscode-wrapper"
```

For each project:

```sh
echo work > /path/to/project/.polyclaude
# and add `.polyclaude` to your global gitignore (git config --global core.excludesFile)
```

What you get:

- Windows open on different projects use different logins at the same time. Each window's
  extension starts its own Claude process.
- Each profile's config folder is the one the command line uses, so logging in once, in either
  `polyClaude <nick>` or VS Code, covers both. The Keychain login entry is keyed on the config
  folder path.

Open questions (*untested*):

- Does the extension start the wrapper with the **project folder** as its working directory?
  The marker lookup depends on it. If not, check whether the extension passes the project folder
  some other way (an env var or an argument) and adapt the lookup.
- With several root folders in one window, which folder is the working directory?
- polyClaude updates `~/.config/polyclaude/last` on every launch, so VS Code launches change the
  "last used" profile in the terminal picker. That's harmless but noticeable.
- If the nickname is invalid, polyClaude exits with an error on stderr. Check how the extension
  shows that error.
- `claudeCode.useTerminal: true` bypasses the wrapper.

Possible later polyClaude features, if this proves useful:

- Ship the wrapper as a subcommand, e.g. `polyClaude vscode-wrapper`, or detect the extension
  calling it.
- Add a `--no-last` flag, or an env var, so a launch doesn't update `last`.
- Make the per-project marker file a documented feature (`polyClaude pin <nick>` writes it).

Remember the repo rules: a new subcommand name must go into `RESERVED` and the `main` case, and
the script must stay compatible with bash 3.2.

### Option B: VS Code Profiles (no script)

1. Create a VS Code Profile for each Claude account (*Profiles: New Profile*).
2. In each profile's user settings:
   ```json
   "claudeCode.environmentVariables": [
     { "name": "CLAUDE_CONFIG_DIR", "value": "/Users/<you>/.config/polyclaude/configs/<nick>.<epoch>" }
   ]
   ```
   Take the path from `polyClaude info <nick>` (the `Config dir:` line). For the built-in
   profile, set nothing.
3. Open each project in its profile. VS Code remembers which profile a folder uses, and windows
   in different profiles can be open at the same time.

Drawbacks:

- Each profile has its own extensions and settings, unless you share them.
- An inherited `ANTHROPIC_API_KEY` isn't unset.
- An API-key profile would mean storing the key in plain text in `settings.json`. Don't do that.
  Use Option A for API-key profiles.

---

## 3. Verification checklist

**Desktop**
- [ ] Start copy B with `--user-data-dir` while copy A is running, and check that two copies run.
- [ ] Sign in to copy B with account B. Check that the sign-in completes in B, not A.
- [ ] Copy A still shows account A, and the separation survives restarting both copies.
- [ ] See which login the Code tab in each copy uses.

**VS Code (Option A)**
- [ ] Two windows with different `.polyclaude` nicknames each add an entry to
      `~/.config/polyclaude/polyclaude.log` (`profile: <nick>`).
- [ ] `/status` (or asking "which account are you using") shows a different account in each window.
- [ ] A project without `.polyclaude` uses the default `~/.claude` login.
- [ ] An API-key profile works, with the key loaded from the Keychain.
- [ ] Isolation check: `CLAUDE_CONFIG_DIR=<fresh dir> claude auth status` → `"loggedIn": false`.
