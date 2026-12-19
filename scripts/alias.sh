#!/usr/bin/env bash
# Manage shell aliases stored in shell/aliases.zsh (versioned in this repo).
#
#   alias.sh install              Make ~/.zshrc load the aliases (once per Mac).
#   alias.sh add <name> <command> Save a new alias.
#   alias.sh list                 Show saved aliases.
#   alias.sh rm <name>            Remove an alias.
#
# After "install", the shell function `ali` runs this script and reloads the aliases
# in your current shell: ali add gs 'git status -sb'
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILE="$REPO/shell/aliases.zsh"
MARK='# --- aliases ---'

die() { echo "ERROR: $*" >&2; exit 1; }
[[ -f "$FILE" ]] || die "missing $FILE"

valid_name() { [[ "$1" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]]; }
exists() { grep -q "^alias $1=" "$FILE"; }

case "${1:-}" in
  install)
    LINE="source \"$FILE\""
    if grep -qsF "$LINE" "$HOME/.zshrc"; then
      echo "Already installed in ~/.zshrc"
    else
      printf '\n# mac-setup aliases\n%s\n' "$LINE" >> "$HOME/.zshrc"
      echo "Added to ~/.zshrc. Run: source ~/.zshrc"
    fi ;;
  add)
    name="${2:-}"; shift 2 || die "usage: $0 add <name> <command>"
    cmd="$*"
    valid_name "$name" || die "invalid name '$name' (letters, digits, - and _)"
    [[ -n "$cmd" ]] || die "usage: $0 add <name> <command>"
    exists "$name" && die "alias '$name' already exists (use: $0 rm $name first)"
    if command -v "$name" >/dev/null 2>&1; then
      echo "WARN: '$name' is also a real command ($(command -v "$name")); the alias will shadow it" >&2
    fi
    sq="'"; bq="'\\''"      # ' -> '\''
    esc="${cmd//$sq/$bq}"
    printf "alias %s='%s'\n" "$name" "$esc" >> "$FILE"
    echo "Saved: $name -> $cmd"
    cat <<MSG

Next:
  $name             use it
  ali list           see all aliases
  ali rm $name       remove it
MSG
    [[ -n "${ALI_WRAPPED:-}" ]] || printf '\nLoad it in this shell: source %s\n' "$FILE" ;;
  list)
    grep '^alias ' "$FILE" || echo "(no aliases yet)" ;;
  rm)
    name="${2:-}"; valid_name "$name" || die "usage: $0 rm <name>"
    exists "$name" || die "alias '$name' not found"
    grep -v "^alias $name=" "$FILE" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"
    echo "Removed: $name" ;;
  *)
    die "usage: $0 install | add <name> <command> | list | rm <name>" ;;
esac
