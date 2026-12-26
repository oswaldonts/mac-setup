#!/usr/bin/env bash
# Summary: Proton VPN over WireGuard (template, up, down, status)
# Proton VPN over WireGuard.
#
#   mac-setup vpn template <name>   Create a tunnel config from wireguard/proton.conf.template.
#                                   Asks for each value (defaults in brackets); the private key is read
#                                   silently and only written to $(brew --prefix)/etc/wireguard/<name>.conf
#                                   (mode 600, outside the repo). Nothing is connected here.
#                                   <name> is yours to choose, e.g. proton-us.
#   mac-setup vpn up [name]         Connect. The name is only needed if you have several configs.
#   mac-setup vpn down [name]       Disconnect.
#   mac-setup vpn status            Show the tunnel state (sudo wg show).
#
# Where to get the values for `template`: Proton VPN web > Downloads > WireGuard configuration, pick a
# server, create it and open the .conf (do not commit it). PrivateKey, [Peer] PublicKey and Endpoint are
# in that file. Address/DNS are normally the defaults.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WG_DIR="${WG_DIR:-/opt/homebrew/etc/wireguard}"
die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

connect() {
  local action="$1" name="${2:-}" confs=() f
  if [[ -z "$name" ]]; then
    for f in "$WG_DIR"/*.conf; do [[ -e "$f" ]] && confs+=("$(basename "${f%.conf}")"); done
    (( ${#confs[@]} == 1 )) || die "pick one: ${confs[*]:-none found in $WG_DIR (create one: mac-setup vpn template <name>)}"
    name="${confs[0]}"
  fi
  exec sudo wg-quick "$action" "$name"
}

case "${1:-}" in
  template) shift; exec "$REPO/lib/vpn-template.sh" "$@" ;;
  up|down)  connect "$@" ;;
  status)   exec sudo wg show ;;
  *)        die "usage: mac-setup vpn template <name> | up|down [name] | status   (see: mac-setup vpn --help)" ;;
esac
