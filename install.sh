#!/usr/bin/env bash
# Thinker installer — downloads the compiled release for your platform:
#
#   curl -fsSL https://raw.githubusercontent.com/DogukanGun/thinker-releases/main/install.sh | bash
#
# What it does:
#   1. Detects your platform and downloads the latest compiled release
#   2. Installs the binary to ~/.thinker/bin and seeds the workdir (~/.thinker)
#   3. Drops a `thinker` launcher into ~/.local/bin so the CLI works anywhere
#
# Re-running updates an existing install (your config and outputs are kept).
# `install.sh --uninstall` removes everything.
#
# Overrides (env vars or flags):
#   THINKER_HOME   install/work directory   (default: ~/.thinker;  flag: --dir PATH)
#   --ref vX.Y.Z   install a specific release (default: latest)
#
# Windows: use install.ps1 instead.
set -euo pipefail

RELEASES_REPO="DogukanGun/thinker-releases"
THINKER_HOME="${THINKER_HOME:-$HOME/.thinker}"
BIN_DIR="${THINKER_BIN_DIR:-$HOME/.local/bin}"
LAUNCHER="$BIN_DIR/thinker"
REF=""
UNINSTALL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --dir)       THINKER_HOME="$2"; shift 2 ;;
    --ref)       REF="$2"; shift 2 ;;
    --uninstall) UNINSTALL=1; shift ;;
    --help|-h)   grep '^#' "$0" | head -20 | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)"; exit 1 ;;
  esac
done

say()  { printf '\033[1;36m[thinker]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[thinker]\033[0m %s\n' "$*" >&2; exit 1; }

if [ "$UNINSTALL" = 1 ]; then
  say "Removing launcher $LAUNCHER"
  rm -f "$LAUNCHER"
  if [ -d "$THINKER_HOME" ]; then
    say "Removing $THINKER_HOME"
    say "(your outputs/ and thinker_config.json live there — Ctrl+C now to keep them)"
    sleep 3
    rm -rf "$THINKER_HOME"
  fi
  say "Uninstalled."
  exit 0
fi

# ── 1. Platform detection ────────────────────────────────────────────────────
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)          TARGET=darwin-arm64 ;;
  Darwin-x86_64)         TARGET=darwin-x86_64 ;;
  Linux-x86_64|Linux-amd64) TARGET=linux-x86_64 ;;
  MINGW*|MSYS*|CYGWIN*)  fail "On Windows, use install.ps1 instead." ;;
  *) fail "Unsupported platform: $(uname -s)-$(uname -m)" ;;
esac
command -v curl >/dev/null 2>&1 || fail "curl is required."
say "Platform: $TARGET"

# ── 2. Resolve release ───────────────────────────────────────────────────────
API="https://api.github.com/repos/$RELEASES_REPO/releases"
if [ -n "$REF" ]; then
  RELEASE_JSON="$(curl -fsSL "$API/tags/$REF")" || fail "Release $REF not found."
else
  RELEASE_JSON="$(curl -fsSL "$API/latest")" || fail "No releases published yet."
fi
TAG="$(printf '%s' "$RELEASE_JSON" | grep -m1 '"tag_name"' | sed 's/.*: *"\([^"]*\)".*/\1/')"
ASSET_URL="$(printf '%s' "$RELEASE_JSON" \
  | grep '"browser_download_url"' \
  | grep -- "-$TARGET.tar.gz" \
  | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')"
[ -n "$ASSET_URL" ] || fail "No artifact for $TARGET in release $TAG."
say "Installing Thinker $TAG"

# ── 3. Download + extract (atomic swap) ──────────────────────────────────────
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
say "Downloading $(basename "$ASSET_URL")"
curl -fL --progress-bar "$ASSET_URL" -o "$TMP/artifact.tar.gz"
mkdir -p "$TMP/extract"
tar -xzf "$TMP/artifact.tar.gz" -C "$TMP/extract"

mkdir -p "$THINKER_HOME"
rm -rf "$THINKER_HOME/bin.new"
mv "$TMP/extract/bin" "$THINKER_HOME/bin.new"
rm -rf "$THINKER_HOME/bin"
mv "$THINKER_HOME/bin.new" "$THINKER_HOME/bin"

# macOS: binaries are not yet notarized; clear quarantine defensively.
if [ "$(uname -s)" = "Darwin" ]; then
  xattr -dr com.apple.quarantine "$THINKER_HOME/bin" 2>/dev/null || true
fi

# ── 4. Seed the workdir ──────────────────────────────────────────────────────
# blog_web is the user's own deployable blog frontend; refresh its source on
# update but never clobber the user's generated config.
if [ -d "$TMP/extract/blog_web" ]; then
  if [ -f "$THINKER_HOME/blog_web/src/config.json" ]; then
    cp "$THINKER_HOME/blog_web/src/config.json" "$TMP/blog_config.json"
  fi
  rm -rf "$THINKER_HOME/blog_web"
  mv "$TMP/extract/blog_web" "$THINKER_HOME/blog_web"
  if [ -f "$TMP/blog_config.json" ]; then
    mv "$TMP/blog_config.json" "$THINKER_HOME/blog_web/src/config.json"
  fi
fi
[ -f "$TMP/extract/docker-compose.yml" ] && cp "$TMP/extract/docker-compose.yml" "$THINKER_HOME/"
mkdir -p "$THINKER_HOME/outputs" "$THINKER_HOME/logs"

# ── 5. Launcher ──────────────────────────────────────────────────────────────
mkdir -p "$BIN_DIR"
cat > "$LAUNCHER" <<EOF
#!/usr/bin/env bash
# Thinker launcher — installed by thinker-releases/install.sh
cd "$THINKER_HOME" || exit 1
exec "$THINKER_HOME/bin/thinker" "\$@"
EOF
chmod +x "$LAUNCHER"
say "Launcher installed: $LAUNCHER"

# ── 6. Checks + next steps ───────────────────────────────────────────────────
if ! command -v claude >/dev/null 2>&1; then
  say "NOTE: the 'claude' CLI was not found on PATH. Thinker drives Claude Code —"
  say "      install it first: https://claude.com/claude-code (then run 'claude login')"
fi
if ! command -v node >/dev/null 2>&1; then
  say "NOTE: Node.js not found — only needed if you use blog deployment to Vercel."
fi

case ":$PATH:" in
  *":$BIN_DIR:"*) : ;;
  *)
    SHELL_RC="~/.zshrc"
    case "${SHELL:-}" in */bash) SHELL_RC="~/.bashrc" ;; esac
    echo ""
    say "Add $BIN_DIR to your PATH first:"
    echo ""
    echo "    echo 'export PATH=\"$BIN_DIR:\$PATH\"' >> $SHELL_RC && source $SHELL_RC"
    ;;
esac

echo ""
say "Installed Thinker $TAG to $THINKER_HOME"
say "Get started:"
echo ""
echo "    thinker            # first run opens the setup wizard, then an interactive menu"
echo "    thinker --help     # all flags (modes: research / topic / trading)"
echo ""
