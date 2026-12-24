# New Mac

Goal: replacing or resetting a Mac costs nothing. Everything is either in this repo or in a service you sign in to.

## 1. The split

| | Host Mac | Disposable VM (Tart) |
| --- | --- | --- |
| Managed with | Homebrew (`Brewfile`) + scripts | Nix (`flake.nix`, `nix/`) |
| Holds | Apps (casks), VPN (Tailscale, WireGuard), Ghostty and herdr config, SSH keys, Firefox profiles | Command-line tools (herdr, Claude Code, Codex, `pass-cli`); used as a headless server (`--no-graphics`) |
| Lifetime | Years | Minutes: `scripts/vm.sh up` / `down` |

Nix never runs on the host. The flake describes the VM only.

## 2. Where everything lives

| What | Where | Restore |
| --- | --- | --- |
| Apps and Mac config | this repo | the steps in section 3 |
| Project code | your Git remotes | `git clone` |
| Passwords and secrets | Proton Pass | `scripts/setup-proton-pass.sh`, then log in |
| Firefox bookmarks, passwords | Firefox Sync | `scripts/setup-firefox.sh restore`, then `login` |
| SSH keys | one per Mac, never copied | `scripts/setup-ssh.sh --generate`, then authorize and `--publish` (README) |
| Firefox profile list and icons | `~/.config/mac-setup/firefox-profiles` and your PNGs | **not in the repo**: back them up (e.g. iCloud) |
| Documents, photos, anything else | Time Machine or iCloud | **not covered by this repo** |

## 3. Setting up a new Mac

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

## 4. The VM

Needs Tart on the host: it is in the `Brewfile` (tap `openai/tools`); see [docs/tart.md](tart.md). If Homebrew calls the tap untrusted: `brew trust openai/tools`.

```bash
scripts/vm.sh up        # a fresh macOS VM with Nix and the flake applied
scripts/vm.sh ssh
scripts/vm.sh down      # deletes it
```

- `up` installs your public key (`~/.ssh/id_ed25519.pub`) in the VM. Override with `VM_PUBKEY=<path>`.
- The VM reaches your servers through the host's network, so Tailscale stays on the host (tested against `dev`: the TCP connection works).
- The VM has no key of its own for your servers. Generate one inside it and authorize it, or forward your SSH agent.
- Disk: about 28 GB for the cached image plus about 27 GB per VM, and about 4.5 GB of RAM while running. Details in [docs/tart.md](tart.md).
- Fewer resources: `tart set <name> --cpu 2 --memory 4096` (not tested here).

## 5. Keeping it clean

- Try a tool without installing it, inside the VM: `nix run nixpkgs#<package>`; the leftovers go away with `nix-collect-garbage`.
- Make the host match the `Brewfile`: `brew bundle cleanup` lists what is not in it, `--force` uninstalls it.
- Dotfiles live in the repo (`dotfiles/`), linked into `~/.config`. Some apps (Claude Code's `~/.claude`) create their own folders anyway.
