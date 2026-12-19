#!/usr/bin/env bash
# Logs in to Proton Pass CLI. Idempotent: does nothing if a session already exists.
# The login itself is interactive (browser, your account, 2FA); this script never sees credentials.
set -euo pipefail

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

command -v pass-cli >/dev/null 2>&1 || die "pass-cli not found. Run scripts/setup-brew.sh first."

if pass-cli info >/dev/null 2>&1; then
  info "Already logged in."
else
  info "Logging in (a browser window opens; finish the login there)"
  pass-cli login
  pass-cli info >/dev/null 2>&1 || die "login did not complete; run it again"
  info "Logged in."
fi

cat <<'MSG'

Next:
  pass-cli vault list            see your vaults
  pass-cli item list "<vault>"   see items
Guide: docs/proton-pass-cli.md
MSG
