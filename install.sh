#!/bin/sh
# Hashline OpenCode Plugin — smart auto-detecting install
#
# Detects OpenCode config, project root, and Python automatically.
# Works from anywhere: local file, curl pipe, or direct download.
#
# Usage:
#   curl -fsSL https://opencode.ai/plugins/hashline/install.sh | sh
#   ./install.sh
#   ./install.sh /path/to/project

set -e

REPO_BASE="https://raw.githubusercontent.com/xxxn3m3s1sxxx/hashline-opencode/main"

# --- Detect OpenCode config dir ---
if [ -n "$XDG_CONFIG_HOME" ]; then
    OPCODE_DIR="$XDG_CONFIG_HOME/opencode"
elif [ -n "$HOME" ]; then
    OPCODE_DIR="$HOME/.config/opencode"
elif [ -n "$USERPROFILE" ]; then
    OPCODE_DIR="$USERPROFILE/.config/opencode"
else
    OPCODE_DIR="${HOME:-$HOME}/.config/opencode"
fi

# --- Detect project root (git worktree, or cwd) ---
if [ -n "$1" ]; then
    PROJECT="$1"
else
    PROJECT=$(git rev-parse --show-toplevel 2>/dev/null || echo ".")
fi

# --- Detect script source directory (for local install) ---
SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")"

echo ""
echo "  ╔══════════════════════════════════════╗"
echo "  ║  Hashline OpenCode Plugin Installer  ║"
echo "  ╚══════════════════════════════════════╝"
echo ""
echo "  OpenCode: $OPCODE_DIR"
echo "  Project:  $PROJECT"

# --- Helper: download or copy file ---
install_file() {
    local src="$1"
    local dest="$2"
    local name="$3"

    # Try local copy first
    if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/$src" ]; then
        cp "$SCRIPT_DIR/$src" "$dest"
        echo "  ✅ $name → $dest (local)"
        return 0
    fi

    # Try curl download
    if command -v curl >/dev/null 2>&1; then
        curl -fsSLo "$dest" "$REPO_BASE/$src" && {
            echo "  ✅ $name → $dest (downloaded)"
            return 0
        }
    fi

    echo "  ❌ Cannot install $name (not found locally and no curl)"
    return 1
}

# --- 1. Install plugin ---
PLUGIN_DIR="$OPCODE_DIR/plugins"
mkdir -p "$PLUGIN_DIR"
install_file "src/hashline.ts" "$PLUGIN_DIR/hashline.ts" "Plugin"

# --- 2. Install Python engine ---
ENGINE_DEST="$PROJECT/hashline.py"
if [ -f "$ENGINE_DEST" ]; then
    echo "  ⏭️  Engine → $ENGINE_DEST (already exists)"
else
    install_file "hashline.py" "$ENGINE_DEST" "Engine"
fi

# --- 3. Install test file (optional, for self-tests) ---
TEST_DEST="$PROJECT/test_hashline.py"
if [ ! -f "$TEST_DEST" ]; then
    install_file "test_hashline.py" "$TEST_DEST" "Tests" 2>/dev/null || true
fi

# --- 4. Verify ---
echo ""
PYTHON=""
for cmd in python3 python; do
    if command -v "$cmd" >/dev/null 2>&1; then
        PYTHON="$cmd"
        break
    fi
done

if [ -n "$PYTHON" ]; then
    V=$("$PYTHON" "$ENGINE_DEST" --version 2>/dev/null) && \
        echo "  ✅ $V — engine OK" || \
        echo "  ⚠️  Engine file exists but verify failed"
else
    echo "  ⚠️  Python not found in PATH"
fi

# --- Done ---
echo ""
echo "  🎉 Hashline plugin installed! Restart OpenCode to activate."
echo ""
echo "  Tools added:"
echo "    edit()             — auto-fallback to hashline on failure"
echo "    hashline_edit()    — explicit hash-anchored edit"
echo "    hashline_patch()   — raw hashline diff"
echo "    hashline_stats()   — show intervention rate"
echo ""
echo "  Test: python $ENGINE_DEST --version"
echo "        python test_hashline.py"
echo ""
