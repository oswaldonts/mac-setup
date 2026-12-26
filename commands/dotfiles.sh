#!/usr/bin/env bash
# Summary: Ghostty/herdr config, zsh helpers, Claude Code settings
# Installs the dotfiles in dotfiles/. Idempotent. Never overwrites a different file.
#
#   mac-setup dotfiles
#       - ~/.config/ghostty/config  -> symlink to dotfiles/ghostty/config
#       - ~/.config/herdr/config.toml -> symlink to dotfiles/herdr/config.toml
#       - ~/.zshrc                  -> adds one line that sources dotfiles/zsh/keybindings.zsh
#       - ~/.zshrc                  -> also sources dotfiles/zsh/mac-setup.zsh (the `mac-setup` command on PATH, and `vpn`)
#       - ~/.claude/settings.json   -> merges ONLY the keys in dotfiles/claude/settings.json (the rest of that file is left alone)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANUAL=()

info() { echo "==> $*"; }

# Links $2 to $1 unless $2 already exists and is something else.
link() {  # $1=file in repo  $2=target
  local src="$1" dst="$2"
  [[ -f "$src" ]] || { echo "ERROR: missing $src" >&2; exit 1; }
  mkdir -p "$(dirname "$dst")"
  if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    info "$dst: already linked"
  elif [[ ! -e "$dst" && ! -L "$dst" ]]; then
    ln -s "$src" "$dst"
    info "$dst: linked -> $src"
  else
    MANUAL+=("$dst already exists and is not the repo's; left untouched. To switch: mv $dst $dst.bak && ln -s $src $dst")
  fi
}

link "$REPO/dotfiles/ghostty/config" "$HOME/.config/ghostty/config"
link "$REPO/dotfiles/herdr/config.toml" "$HOME/.config/herdr/config.toml"

LINE="source \"$REPO/dotfiles/zsh/keybindings.zsh\""
if grep -qsF "$LINE" "$HOME/.zshrc"; then
  info "~/.zshrc: keybindings already loaded"
else
  printf '\n# mac-setup keybindings\n%s\n' "$LINE" >> "$HOME/.zshrc"
  info "~/.zshrc: added keybindings (run: source ~/.zshrc)"
fi

# Replaces the old vpn.zsh lines (this file used to be dotfiles/zsh/vpn.zsh).
if grep -qs 'dotfiles/zsh/vpn.zsh' "$HOME/.zshrc"; then
  sed -i '' -e '/# mac-setup vpn command/d' -e '/dotfiles\/zsh\/vpn.zsh/d' "$HOME/.zshrc"
fi
LINE="source \"$REPO/dotfiles/zsh/mac-setup.zsh\""
if grep -qsF "$LINE" "$HOME/.zshrc"; then
  info "~/.zshrc: mac-setup command already loaded"
else
  printf '\n# mac-setup command\n%s\n' "$LINE" >> "$HOME/.zshrc"
  info "~/.zshrc: added the mac-setup command (run: source ~/.zshrc)"
fi

# Claude Code settings: merge only our keys; the file also holds machine-specific things (hooks, theme...).
python3 - "$REPO/dotfiles/claude/settings.json" "$HOME/.claude/settings.json" <<'PY'
import json, os, sys
src, dst = sys.argv[1], sys.argv[2]
want = json.load(open(src))
have = json.load(open(dst)) if os.path.exists(dst) else {}
changed = [k for k, v in want.items() if have.get(k) != v]
if not changed:
    print("==> ~/.claude/settings.json: already has", ", ".join(want))
else:
    have.update({k: want[k] for k in changed})
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".tmp"
    json.dump(have, open(tmp, "w"), indent=2, ensure_ascii=False)
    open(tmp, "a").write("\n")
    os.replace(tmp, dst)
    print("==> ~/.claude/settings.json: set", ", ".join(changed))
PY

if ((${#MANUAL[@]})); then
  echo; echo "Needs your attention:"
  printf '  - %s\n' "${MANUAL[@]}"
fi
cat <<'MSG'

Next:
  Cmd+Shift+,   reload Ghostty's config
MSG
