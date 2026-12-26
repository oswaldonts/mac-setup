#!/usr/bin/env bash
# Summary: Install and sign in to Tailscale
# Sets up Tailscale with the open-source `tailscale` formula (CLI + tailscaled service).
# Idempotent. Needs sudo (the daemon runs as root).
#
#   mac-setup tailscale [device-name]
#       Interactive login: `tailscale up` prints a URL; open it in any browser, on any device.
#   TS_AUTHKEY=tskey-... mac-setup tailscale [device-name]
#       Unattended login (VM, no browser). The key is never stored by this script.
set -euo pipefail

NAME="${1:-}"
die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }
[[ -z "$NAME" || "$NAME" =~ ^[a-z0-9-]+$ ]] || die "device name: lowercase letters, digits and - only"

command -v brew >/dev/null 2>&1 || eval "$(/opt/homebrew/bin/brew shellenv)" || die "Homebrew not found; run mac-setup brew"

# The GUI app (cask) and the formula conflict; never remove it automatically.
if brew list --cask tailscale-app >/dev/null 2>&1; then
  die "the Tailscale app (cask) is installed and conflicts with the formula.
       Switch deliberately: brew uninstall --cask tailscale-app   (this drops its current login)"
fi

brew list --formula tailscale >/dev/null 2>&1 || { info "Installing the tailscale formula"; brew install tailscale; }
TS="$(brew --prefix)/bin/tailscale"

info "Starting the tailscaled service at boot (asks for sudo)"
sudo brew services start tailscale >/dev/null
for _ in $(seq 1 20); do "$TS" status >/dev/null 2>&1 && break; sleep 1; done

if ip="$("$TS" ip -4 2>/dev/null)" && [[ -n "$ip" ]]; then
  info "Already connected. Tailscale IP: $ip"
  exit 0
fi

args=(up)
[[ -n "$NAME" ]] && args+=(--hostname="$NAME")
if [[ -n "${TS_AUTHKEY:-}" ]]; then
  args+=(--authkey="$TS_AUTHKEY"); info "Logging in with the auth key"
else
  echo "A login URL will appear: open it in any browser and sign in. Ctrl+C to cancel."
fi
sudo "$TS" "${args[@]}"

info "Connected. Tailscale IP: $("$TS" ip -4)"
cat <<MSG

Notes:
  - If this Mac replaced an old one, delete the stale machine in the Tailscale admin console.
  - Check reachability: tailscale status
  - Stop/start the daemon: sudo brew services stop|start tailscale
MSG
