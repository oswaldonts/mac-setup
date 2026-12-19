#!/usr/bin/env bash
# Installs Homebrew (if missing) and everything in the Brewfile. Idempotent.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: macOS only." >&2; exit 1
fi

# 1. Homebrew
if ! command -v brew >/dev/null 2>&1 && [[ ! -x /opt/homebrew/bin/brew ]]; then
  echo "==> Installing Homebrew (it will ask for your macOS password)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
  echo "==> Homebrew already installed"
fi

# 2. Put brew on PATH now and in future shells
eval "$(/opt/homebrew/bin/brew shellenv)"
if ! grep -qs 'brew shellenv' "$HOME/.zprofile"; then
  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
  echo "==> Added brew shellenv to ~/.zprofile"
fi

# 3. Brewfile (never uninstalls anything that is not listed)
echo "==> brew bundle"
brew bundle --file="$REPO/Brewfile"

cat <<'MSG'

Done. Manual steps left:
  - Sign in to Tailscale (needed to reach the "dev" server):
      /Applications/Tailscale.app/Contents/MacOS/Tailscale up
    (prints a login URL; open it in a browser)
  - Then run: scripts/setup-ssh.sh macmini
MSG
