#!/usr/bin/env bash
# Creates a WireGuard tunnel config for Proton VPN from wireguard/proton.conf.template.
# Asks for each value (defaults in brackets); the private key is read silently and only
# written to the generated file (mode 600, outside the repo). Nothing is connected here.
#
#   setup-wireguard.sh <name>      e.g. proton-us   ->  $(brew --prefix)/etc/wireguard/proton-us.conf
#
# Where to get the values: Proton VPN web > Downloads > WireGuard configuration, pick a server,
# create it and open the .conf (do not commit it). PrivateKey, [Peer] PublicKey and Endpoint
# are in that file. Address/DNS are normally the defaults.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$REPO/wireguard/proton.conf.template"
NAME="${1:-}"
die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }
[[ "$NAME" =~ ^[a-z0-9-]{1,15}$ ]] || die "usage: $0 <name>   (lowercase letters, digits and -, max 15; e.g. proton-us)"
[[ -f "$TEMPLATE" ]] || die "missing $TEMPLATE"

command -v brew >/dev/null 2>&1 || eval "$(/opt/homebrew/bin/brew shellenv)" || die "Homebrew not found; run scripts/setup-brew.sh"
brew list --formula wireguard-tools >/dev/null 2>&1 || { info "Installing wireguard-tools"; brew install wireguard-tools; }

DIR="${WG_DIR:-$(brew --prefix)/etc/wireguard}"
OUT="$DIR/$NAME.conf"
[[ ! -e "$OUT" ]] || die "$OUT already exists; delete it first if you want to recreate it"

KEY_RE='^[A-Za-z0-9+/]{43}=$'

# ask VAR "prompt" "default" "regex" [secret]
ask() {
  local var="$1" prompt="$2" def="$3" re="$4" secret="${5:-}" val
  while true; do
    if [[ -n "$secret" ]]; then
      read -r -s -p "$prompt: " val; echo
    else
      read -r -p "$prompt${def:+ [$def]}: " val
    fi
    val="${val:-$def}"
    if [[ "$val" =~ $re ]]; then printf -v "$var" '%s' "$val"; return; fi
    echo "  invalid value, try again" >&2
  done
}

echo "Proton VPN WireGuard values (see the header of this script for where to find them)."
ask PRIVATE_KEY "Interface PrivateKey (hidden)" "" "$KEY_RE" secret
ask ADDRESS   "Interface Address" "10.2.0.2/32" '^[0-9.]+/[0-9]+$'
ask DNS       "Interface DNS" "10.2.0.1" '^[0-9.]+$'
ask PEER_PUBLIC_KEY "Peer PublicKey" "" "$KEY_RE"
ask ENDPOINT  "Peer Endpoint (ip:port)" "" '^[A-Za-z0-9.-]+:[0-9]{1,5}$'
ask ALLOWED_IPS "Peer AllowedIPs" "0.0.0.0/0, ::/0" '^[0-9a-fA-F:./, ]+$'
ask KEEPALIVE "PersistentKeepalive" "25" '^[0-9]{1,3}$'

mkdir -p "$DIR"
umask 077
# awk (not sed) so values with / + & are inserted literally
awk -v pk="$PRIVATE_KEY" -v addr="$ADDRESS" -v dns="$DNS" \
    -v pub="$PEER_PUBLIC_KEY" -v ips="$ALLOWED_IPS" -v ep="$ENDPOINT" -v ka="$KEEPALIVE" '
  /^#/ { next }
  { gsub(/@PRIVATE_KEY@/, "\001"); gsub(/@ADDRESS@/, addr); gsub(/@DNS@/, dns)
    gsub(/@PEER_PUBLIC_KEY@/, "\002"); gsub(/@ALLOWED_IPS@/, ips); gsub(/@ENDPOINT@/, ep);
    gsub(/@KEEPALIVE@/, ka)
    i = index($0, "\001"); if (i) $0 = substr($0, 1, i-1) pk substr($0, i+1)
    i = index($0, "\002"); if (i) $0 = substr($0, 1, i-1) pub substr($0, i+1)
    print }' "$TEMPLATE" > "$OUT"
chmod 600 "$OUT"

info "Wrote $OUT (mode 600)"
cat <<MSG

Use it:
  sudo wg-quick up   $OUT
  sudo wg-quick down $OUT
  sudo wg show                  # check the handshake

Notes:
  - Full tunnel (AllowedIPs 0.0.0.0/0): all traffic goes through Proton while it is up.
  - Tailscale stays separate; if routes clash, bring one of them down.
  - Never commit the generated file or the .conf downloaded from Proton.
MSG
