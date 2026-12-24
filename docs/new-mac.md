# New Mac

Goal: replacing or resetting a Mac costs little. Everything is either in this repo or in a service you sign in to.

## 1. Where everything lives

| What | Where | Restore |
| --- | --- | --- |
| Apps and Mac config | this repo | the steps in section 3 |
| Project code | your Git remotes | `git clone` |
| Passwords and secrets | Proton Pass | `scripts/setup-proton-pass.sh`, then log in |
| Firefox bookmarks, passwords | Firefox Sync | `scripts/setup-firefox.sh restore`, then `login` |
| SSH keys | one per Mac, never copied | `scripts/setup-ssh.sh --generate`, then authorize and `--publish` (README) |
| Firefox profile list and icons | `~/.config/mac-setup/firefox-profiles` and your PNGs | **not in the repo**: back them up (e.g. iCloud) |
| Documents, photos, anything else | Time Machine or iCloud | **not covered by this repo** |

## 2. Setting up a new Mac

The repo is public: no keys needed to clone it.

```bash
git clone https://github.com/oswaldonts/mac-setup.git ~/projects/mac-setup && cd ~/projects/mac-setup
scripts/setup-brew.sh          # Homebrew + Brewfile (apps and formulae)
scripts/setup-dotfiles.sh      # Ghostty, herdr, zsh keybinding, Claude Code settings
scripts/setup-ssh.sh <name> --generate   # then authorize the key and --publish (see README)
scripts/setup-proton-pass.sh   # log in to Proton Pass
scripts/setup-firefox.sh restore
```

`git` comes with the Xcode command line tools; macOS offers to install them the first time you run it.

## 3. Trying things without touching the Mac

Use a throwaway Tart VM: [docs/tart.md](tart.md). Tart is in the `Brewfile` (tap `openai/tools`); if Homebrew calls the tap untrusted: `brew trust openai/tools`.
The VM reaches your servers through the host's network, so Tailscale stays on the host.

## 4. Keeping it clean

- Make the Mac match the `Brewfile`: `brew bundle cleanup` lists what is not in it, `--force` uninstalls it.
- Uninstall an app with its leftovers: `brew uninstall --zap --cask <app>`.
- Dotfiles live in the repo (`dotfiles/`), linked into `~/.config`. Some apps (Claude Code's `~/.claude`) create their own folders anyway.
- To test a new formula or setup safely, do it in a Tart VM first.

The Nix experiment (flake, `nix-darwin`, `home-manager`, `scripts/vm.sh`) is kept in the `nix-experiment` branch, not in `main`.
