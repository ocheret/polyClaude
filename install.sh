#!/usr/bin/env bash
# Symlink polyClaude into a bin directory on your PATH (default: ~/.local/bin).
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)/polyClaude"
DEST_DIR="${1:-$HOME/.local/bin}"
mkdir -p "$DEST_DIR"
chmod +x "$SRC"
ln -sfn "$SRC" "$DEST_DIR/polyClaude"
echo "Installed: $DEST_DIR/polyClaude -> $SRC"
case ":$PATH:" in *":$DEST_DIR:"*) ;; *) echo "Note: $DEST_DIR is not on your PATH; add it in ~/.zshrc.";; esac
