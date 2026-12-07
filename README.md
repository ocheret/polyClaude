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
  Any `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` in your shell is cleared at launch so it
  can't silently override the account.
- **api-key**: an Anthropic API key kept in the macOS Keychain (service `polyclaude`,
  account = nickname) and exported as `ANTHROPIC_API_KEY` only for that session.

## Storage

```
~/.config/polyclaude/            (override with POLYCLAUDE_HOME)
  profiles/<nick>/profile.conf   AUTH, DESCRIPTION, BUILTIN, CONFIG_DIR, CREATED
  configs/<nick>.<id>/           the profile's CLAUDE_CONFIG_DIR
  last                           last-used profile
```

Launched sessions have `POLYCLAUDE_PROFILE=<nick>` set, which is handy for a status line.

### Environment

| Variable | Purpose |
|---|---|
| `POLYCLAUDE_HOME` | Where profiles are stored |
| `POLYCLAUDE_NO_FZF=1` | Use the numbered menu even if fzf is installed |
| `POLYCLAUDE_CLAUDE_BIN` | Path to the `claude` binary |
| `NO_COLOR=1` | Disable colors |
