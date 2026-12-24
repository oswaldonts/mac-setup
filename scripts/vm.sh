#!/usr/bin/env bash
# Disposable macOS VM (Tart) configured from this repo's flake. Apple Silicon only.
#
#   vm.sh up [name]      create the VM, boot it, install Nix, apply the flake (.#mac). Default name: mac-vm
#   vm.sh switch [name]  copy the repo again and re-apply the flake (after editing it)
#   vm.sh update [name]  nix flake update inside the VM, apply it, and bring the new flake.lock back to the repo
#   vm.sh ssh [name]     open a shell in the VM
#   vm.sh down [name]    stop and DELETE the VM
#
# The VM user is admin (password admin: the Cirrus Labs image default, only reachable from this Mac).
# We install your public key on first boot; later commands use it.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="ghcr.io/cirruslabs/macos-tahoe-vanilla:latest"
PUBKEY="${VM_PUBKEY:-$HOME/.ssh/id_ed25519.pub}"
NIXBIN=/nix/var/nix/profiles/default/bin
SSH_OPTS=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)

info() { echo "==> $*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

cmd="${1:-}"; NAME="${2:-mac-vm}"
command -v tart >/dev/null || die "tart not found (see docs/tart.md)"

vm_state() { tart list 2>/dev/null | awk -v n="$NAME" '$1 == "local" && $2 == n { print $NF }'; }
vm_ip() { tart ip --wait 0 "$NAME" 2>/dev/null; }
vm() { ssh "${SSH_OPTS[@]}" -o BatchMode=yes "admin@$(vm_ip)" "$@"; }

wait_for_ssh() {
  local ip
  for _ in $(seq 1 60); do
    ip="$(vm_ip || true)"
    if [[ -n "$ip" ]] && nc -z -w 2 "$ip" 22 2>/dev/null; then return 0; fi
    sleep 5
  done
  die "the VM did not answer on SSH in 5 minutes (log: /tmp/tart-$NAME.log)"
}

# Appends our public key to the VM using the default password (expect ships with macOS).
authorize_key() {
  [[ -f "$PUBKEY" ]] || die "no public key at $PUBKEY (set VM_PUBKEY)"
  KEY="$(cat "$PUBKEY")" IP="$(vm_ip)" expect -c '
    set timeout 60
    spawn ssh -o PubkeyAuthentication=no -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR admin@$env(IP) "mkdir -p ~/.ssh && chmod 700 ~/.ssh && echo \"$env(KEY)\" >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
    expect {
      -re "assword: *$" { sleep 1; send "admin\r"; exp_continue }
      eof
    }
    catch wait r
    exit [lindex $r 3]
  ' >/dev/null || die "could not install the SSH key (is the password still admin?)"
  vm true || die "key installed but key login failed"
}

copy_repo() {
  info "copying the repo"
  tar czf - -C "$REPO" --exclude .git --exclude .DS_Store . | vm 'rm -rf ~/mac-setup && mkdir -p ~/mac-setup && tar xz -C ~/mac-setup'
}

apply_flake() {
  info "applying the flake (.#mac)"
  vm "export PATH=$NIXBIN:\$PATH; cd ~/mac-setup &&
    if command -v darwin-rebuild >/dev/null || [ -x /run/current-system/sw/bin/darwin-rebuild ]; then
      sudo -n env PATH=\$PATH:/run/current-system/sw/bin darwin-rebuild switch --impure --flake path:.#mac
    else
      sudo -n env PATH=\$PATH nix run github:nix-darwin/nix-darwin/master#darwin-rebuild -- switch --impure --flake path:.#mac
    fi"
}

case "$cmd" in
  up)
    if tart list --quiet 2>/dev/null | grep -qx "$NAME"; then
      info "VM $NAME already exists"
    else
      info "cloning $IMAGE as $NAME (the first time downloads ~28 GB)"
      tart clone "$IMAGE" "$NAME"
    fi
    if [[ "$(vm_state)" != running ]]; then
      info "booting $NAME (headless; log: /tmp/tart-$NAME.log)"
      nohup tart run --no-graphics "$NAME" >"/tmp/tart-$NAME.log" 2>&1 &
    fi
    wait_for_ssh
    vm true 2>/dev/null || { info "installing your SSH key"; authorize_key; }
    if ! vm "test -x $NIXBIN/nix"; then
      info "installing Nix"
      # Detach the installer's output: the Nix daemons it starts would otherwise keep the SSH channel open forever.
      vm "curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm >/tmp/nix-install.log 2>&1 </dev/null"
    fi
    copy_repo
    apply_flake
    info "ready: scripts/vm.sh ssh $NAME   (delete it with: scripts/vm.sh down $NAME)"
    ;;
  switch)
    copy_repo
    apply_flake
    ;;
  update)
    [[ "$(vm_state)" == running ]] || die "VM $NAME is not running (scripts/vm.sh up $NAME)"
    copy_repo
    info "updating flake.lock"
    vm "export PATH=$NIXBIN:\$PATH; cd ~/mac-setup && nix flake update"
    apply_flake
    # Only after the new versions built and applied do we overwrite the lock in the repo.
    vm 'cat ~/mac-setup/flake.lock' > "$REPO/flake.lock.new"
    mv "$REPO/flake.lock.new" "$REPO/flake.lock"
    info "flake.lock updated in the repo; review with git diff and commit it"
    ;;
  ssh)
    exec ssh "${SSH_OPTS[@]}" "admin@$(vm_ip)"
    ;;
  down)
    tart stop "$NAME" 2>/dev/null || true
    tart delete "$NAME"
    info "deleted $NAME"
    ;;
  *)
    sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
