#!/usr/bin/env bash
# Summary: SSH keys and servers
# Per-machine SSH key management. Idempotent. Never moves private keys.
#
#   mac-setup ssh <name> --generate
#       This Mac: links the shared config, asks for your servers (alias, IP,
#       user, port; saved in ~/.ssh/config.local, never committed) and creates
#       id_ed25519_<name>. Does not touch any server.
#   mac-setup ssh --add-server
#       Adds more servers to ~/.ssh/config.local.
#   mac-setup ssh <name> --publish
#       This Mac: copies the public key to every server (needs some way in, or
#       use --add-pubkey from another Mac). Re-run any time to verify.
#   mac-setup ssh --add-pubkey <file.pub | "ssh-ed25519 AAAA...">
#       From a Mac that already has access: registers another Mac's public key
#       on every server.
set -euo pipefail

PROG="${MAC_SETUP_PROG:-mac-setup ssh}"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SSH_DIR="$HOME/.ssh"
CONFIG="$SSH_DIR/config"
LOCAL="$SSH_DIR/config.local"
REPO_CONFIG="$REPO/ssh/config"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

[[ -f "$REPO_CONFIG" ]] || die "missing $REPO_CONFIG"

# Server aliases = every non-wildcard "Host" in ~/.ssh/config and ~/.ssh/config.local.
all_aliases() {
  local f
  for f in "$CONFIG" "$LOCAL"; do
    [[ -f "$f" ]] && awk '$1=="Host"{for(i=2;i<=NF;i++) if($i !~ /[*?!]/) print $i}' "$f"
  done | sort -u
}

# One alias per distinct user@hostname:port.
list_targets() {
  local seen="" h user host port key
  for h in $(all_aliases); do
    user=$(ssh -F "$CONFIG" -G "$h" | awk '$1=="user"{print $2}')
    host=$(ssh -F "$CONFIG" -G "$h" | awk '$1=="hostname"{print $2}')
    port=$(ssh -F "$CONFIG" -G "$h" | awk '$1=="port"{print $2}')
    if [[ "$host" == "$h" ]]; then
      echo "WARN: '$h' has no HostName, skipping" >&2; continue
    fi
    key="$user@$host:$port"
    case " $seen " in *" $key "*) continue ;; esac
    seen="$seen $key"
    echo "$h"
  done
}

# Runs a command with a hard time limit (macOS has no `timeout`).
# ssh's ConnectTimeout does not cover a stalled handshake, so we enforce it here.
run_t() {  # $1=seconds, rest=command
  local t="$1" p w rc; shift
  "$@" & p=$!
  ( sleep "$t"; pkill -P "$p" 2>/dev/null; kill "$p" 2>/dev/null ) & w=$!
  wait "$p" 2>/dev/null; rc=$?
  kill "$w" 2>/dev/null; wait "$w" 2>/dev/null || true
  [[ $rc -ge 128 ]] && echo "timed out after ${t}s (no answer from the server)" >&2
  return $rc
}

# Appends a public key line to the server's authorized_keys, without duplicates.
push_pubkey() {  # $1=alias  $2=public key line
  local h="$1" line="$2"
  ssh -n -F "$CONFIG" -o ConnectTimeout=10 "$h" \
    "umask 077; mkdir -p ~/.ssh; touch ~/.ssh/authorized_keys; \
     grep -qxF '$line' ~/.ssh/authorized_keys || echo '$line' >> ~/.ssh/authorized_keys"
}

# Links ~/.ssh/config to the repo one, never overwriting a different file.
install_config() {
  mkdir -p "$SSH_DIR"; chmod 700 "$SSH_DIR"
  if [[ -L "$CONFIG" && "$(readlink "$CONFIG")" == "$REPO_CONFIG" ]]; then
    info "config: already linked to the repo"
  elif [[ ! -e "$CONFIG" ]]; then
    ln -s "$REPO_CONFIG" "$CONFIG"
    info "config: linked ~/.ssh/config -> $REPO_CONFIG"
  else
    MANUAL+=("~/.ssh/config already exists and is not the repo's; left untouched. To switch: mv ~/.ssh/config ~/.ssh/config.bak && ln -s $REPO_CONFIG ~/.ssh/config")
    return 1
  fi
}

# Interactively adds servers to ~/.ssh/config.local.
add_servers() {
  [[ -r /dev/tty ]] || die "needs a terminal to ask for server details"
  touch "$LOCAL"; chmod 600 "$LOCAL"
  local a hn us pt more
  while true; do
    echo "--- New server"
    read -r -p "    Alias (the name you will type, e.g. prod): " a </dev/tty
    [[ "$a" =~ ^[A-Za-z0-9_-]+$ ]] || die "alias: letters, digits, - and _ only"
    if all_aliases | grep -qx "$a"; then die "alias '$a' already exists"; fi
    read -r -p "    HostName / IP: " hn </dev/tty
    read -r -p "    User: " us </dev/tty
    read -r -p "    Port [22]: " pt </dev/tty
    pt="${pt:-22}"
    [[ -n "$hn" && -n "$us" && "$hn$us" != *[[:space:]]* && "$pt" =~ ^[0-9]+$ ]] \
      || die "HostName and User are required, without spaces; Port must be a number"
    printf 'Host %s\n    HostName %s\n    User %s\n    Port %s\n\n' "$a" "$hn" "$us" "$pt" >> "$LOCAL"
    read -r -p "Add another server? [y/N] " more </dev/tty
    [[ "$more" =~ ^[Yy]$ ]] || break
  done
  info "servers saved in $LOCAL"
}

# Records which key this Mac uses (so the shared config stays machine-agnostic).
set_identity() {  # $1=key path
  touch "$LOCAL"; chmod 600 "$LOCAL"
  if grep -qF "IdentityFile $1" "$LOCAL"; then return 0; fi
  if grep -q '^# identity$' "$LOCAL"; then
    MANUAL+=("$LOCAL already has an '# identity' block for another key; edit it to: IdentityFile $1")
    return 0
  fi
  printf '# identity\nHost *\n    IdentityFile %s\n\n' "$1" >> "$LOCAL"
  info "identity: $1 saved in $LOCAL"
}

MANUAL=(); OK=(); FAIL=()

# ---- Mode: register another Mac's key ---------------------------------------
if [[ "${1:-}" == "--add-pubkey" ]]; then
  [[ -n "${2:-}" ]] || die "usage: $PROG --add-pubkey <file.pub | \"ssh-ed25519 AAAA...\">"
  if [[ -f "$2" ]]; then line="$(head -n1 "$2")"; else line="$2"; fi
  [[ "$line" == ssh-ed25519\ * ]] || die "that does not look like an ssh-ed25519 public key"
  [[ "$line" != *"'"* ]] || die "the key contains a single quote"
  [[ -f "$CONFIG" ]] || die "no ~/.ssh/config on this Mac; run $PROG <name> first"
  for h in $(list_targets); do
    info "$h"
    if push_pubkey "$h" "$line"; then OK+=("$h"); else FAIL+=("$h"); fi
  done
  echo; echo "Registered on: ${OK[*]:-none}"
  [[ ${#FAIL[@]} -eq 0 ]] || { echo "FAILED on: ${FAIL[*]}"; exit 1; }
  exit 0
fi

# ---- Mode: add servers ------------------------------------------------------
if [[ "${1:-}" == "--add-server" ]]; then add_servers; exit 0; fi

# ---- Modes: --generate / --publish ------------------------------------------
NAME="${1:-}"; MODE="${2:-}"
[[ "$NAME" =~ ^[a-z0-9]+$ && ( "$MODE" == "--generate" || "$MODE" == "--publish" ) ]] \
  || die "usage: $PROG <name> --generate | --publish   (name: lowercase/digits, e.g. macmini)
       $PROG --add-server
       $PROG --add-pubkey <file.pub | \"ssh-ed25519 AAAA...\">"
KEY="$SSH_DIR/id_ed25519_$NAME"

if [[ "$MODE" == "--generate" ]]; then
  install_config || true
  if [[ -L "$CONFIG" && "$(readlink "$CONFIG")" == "$REPO_CONFIG" ]]; then
    if [[ -z "$(all_aliases)" ]]; then add_servers; else info "servers: already defined ($(all_aliases | tr '\n' ' '))"; fi
    set_identity "~/.ssh/id_ed25519_$NAME"
  fi

  if [[ -f "$KEY" ]]; then
    info "key: $KEY already exists, left untouched"
  else
    info "key: generating $KEY (you will be asked for a passphrase; set one)"
    ssh-keygen -t ed25519 -a 100 -C "$NAME@$(scutil --get LocalHostName 2>/dev/null || hostname -s)" -f "$KEY"
  fi
  [[ -f "$KEY.pub" ]] || ssh-keygen -y -f "$KEY" > "$KEY.pub"

  # Agent + Keychain (the config already sets UseKeychain/AddKeysToAgent)
  info "agent: adding key to ssh-agent and Keychain"
  ssh-add --apple-use-keychain "$KEY" 2>/dev/null || MANUAL+=("ssh-add --apple-use-keychain $KEY")

  echo; echo "================ SUMMARY ================"
  echo "Public key file: $KEY.pub"
  head -n1 "$KEY.pub"
  echo
  echo "Next, authorize it on the servers, either:"
  echo "  - from another Mac that has access: mac-setup ssh --add-pubkey \"<line above>\""
  echo "  - or here, if you can already reach them: mac-setup ssh $NAME --publish"
  for m in "${MANUAL[@]:-}"; do [[ -n "$m" ]] && echo "MANUAL: $m"; done
  exit 0
fi

# --publish
[[ -f "$KEY.pub" ]] || die "no $KEY.pub; run: $PROG $NAME --generate"
[[ -L "$CONFIG" && "$(readlink "$CONFIG")" == "$REPO_CONFIG" && -f "$LOCAL" ]] \
  || die "shared config not installed; run: $PROG $NAME --generate"
PUB="$(head -n1 "$KEY.pub")"
info "registering the public key on each server"
for h in $(list_targets); do
  echo "--- $h"
  if run_t 20 ssh -n -F "$CONFIG" -o BatchMode=yes -o ConnectTimeout=10 -o IdentitiesOnly=yes -i "$KEY" "$h" true 2>/dev/null; then
    echo "already authorized"; OK+=("$h"); continue
  fi
  echo "not authorized yet; trying to copy the key (timeout 10s; may ask for a password)..."
  if out="$(run_t 60 push_pubkey "$h" "$PUB" 2>&1)" \
     && run_t 20 ssh -n -F "$CONFIG" -o BatchMode=yes -o IdentitiesOnly=yes -i "$KEY" "$h" true 2>/dev/null; then
    OK+=("$h")
  else
    echo "failed: $(printf '%s' "$out" | tail -n1)"
    FAIL+=("$h")
  fi
done

echo; echo "================ SUMMARY ================"
echo "Authorized on: ${OK[*]:-none}"
if [[ ${#FAIL[@]} -gt 0 ]]; then
  echo "No access to:  ${FAIL[*]}"
  cat <<MSG

This Mac cannot reach those servers yet. From a Mac that already has access, run:

  mac-setup ssh --add-pubkey "$PUB"

then re-run here to verify: mac-setup ssh $NAME --publish
MSG
  exit 1
fi
