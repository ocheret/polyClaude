# polyClaude

A terminal launcher for [Claude Code](https://claude.com/claude-code) that keeps several
Claude logins side by side: work, personal, and one per consulting client. Pick one from
a menu (or by nickname) and Claude Code starts signed in to that account.

## How it works

Every profile is a fully isolated Claude Code config directory, passed to `claude` with
`CLAUDE_CONFIG_DIR`. Claude Code stores each config directory's login as a separate macOS
Keychain entry, so logins never overwrite each other, and settings, history, projects,
MCP servers and plugins stay separate per profile.

Your original `~/.claude` setup is registered on first run as the built-in profile
`default`, which runs `claude` exactly as before (rename it with `polyClaude rename default personal`).

## Install

```sh
./install.sh            # symlinks ./polyClaude into ~/.local/bin
```

Requires only macOS's built-in bash, `security` and (optionally) `jq` / `fzf`.

## Usage

```sh
polyClaude                       # menu: pick a profile (fzf if installed), or add one
polyClaude acme                  # launch Claude Code as profile "acme"
polyClaude acme --continue       # extra args go straight to claude
polyClaude -                     # relaunch the last-used profile
polyClaude add acme              # add a profile (asks login vs API key, description)
polyClaude add acme --api-key -d "Acme Corp client"
polyClaude list                  # nickname, auth type, logged-in account, description
polyClaude show acme
polyClaude rename acme acme-corp # login survives; the config dir doesn't move
polyClaude key acme              # replace an api-key profile's key
polyClaude remove acme
```

After `add` for a login profile, polyClaude offers to launch Claude Code right away so you
can complete `/login` for that account.

### Auth types

- **login**: a claude.ai or Console account, signed in through Claude Code's normal login flow.
  Any `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` or `CLAUDE_CODE_OAUTH_TOKEN` in your shell
  is cleared at launch so it can't silently override the account.
- **api-key**: an Anthropic API key kept in the macOS Keychain (service `polyclaude`,
  account = nickname) and exported as `ANTHROPIC_API_KEY` only for that session
  (`ANTHROPIC_AUTH_TOKEN` and `CLAUDE_CODE_OAUTH_TOKEN` are cleared).

Other variables in your shell, such as `ANTHROPIC_BASE_URL` or `CLAUDE_CODE_USE_BEDROCK`, are
passed through unchanged and apply to every profile.

**Security note:** the Keychain items are created with the `security` tool, so any program
running as your user can read them with `security find-generic-password` without a prompt,
and a running session's `ANTHROPIC_API_KEY` is visible to your other processes. This keeps
keys out of files and shell history. It does not protect them from software you run yourself.

## Storage

```
~/.config/polyclaude/            (override with POLYCLAUDE_HOME)
  profiles/<nick>/profile.conf   AUTH, DESCRIPTION, BUILTIN, CONFIG_DIR, CREATED
  configs/<nick>.<id>/           the profile's CLAUDE_CONFIG_DIR
  last                           last-used profile
  polyclaude.log                 one line per run (command + args) and per launch (profile + dir)
```

Log lines carry a timestamp and the process ID, so a run and the profile it launched (and the
directory it was launched from) can be matched up:

```
2026-12-08T14:03:22-0500 [41873] run: polyClaude
2026-12-08T14:03:25-0500 [41873] profile: acme dir: /Users/me/src/acme-api
2026-12-08T15:10:02-0500 [42011] run: polyClaude work --continue
2026-12-08T15:10:02-0500 [42011] profile: work dir: /Users/me/notes
```

Arguments are logged as typed, so a prompt passed on the command line (e.g. `-p "..."`) ends
up in the log. The file is created with mode 600 and is never trimmed; delete it at any time.

Launched sessions have `POLYCLAUDE_PROFILE=<nick>` set, which is handy for a status line.

### Environment

| Variable | Purpose |
|---|---|
| `POLYCLAUDE_HOME` | Where profiles are stored |
| `POLYCLAUDE_NO_FZF=1` | Use the numbered menu even if fzf is installed |
| `POLYCLAUDE_CLAUDE_BIN` | Path to the `claude` binary |
| `NO_COLOR=1` | Disable colors |
