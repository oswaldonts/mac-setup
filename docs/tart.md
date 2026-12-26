# Tart

> Not in use for now: `tart` is commented out in the `Brewfile`. Install it by hand (`brew install tart`) if you want to try this.

Throwaway macOS VMs to try scripts and configs without touching your real Mac.
Apple Silicon only. Docker and Apple `container` run Linux, not macOS, so a VM is the way.
Docs: https://github.com/cirruslabs/tart

> Checked on this Mac with Tart 2.43.0: the install, the subcommands used below (`tart --help`), `--no-graphics` and `--dir`.
> Not verified here: the default login, the shared-folder path inside the VM and the guest-agent notes (marked *unverified*).
> When in doubt: `tart help <subcommand>`.

## Quick start

```bash
tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest mac-test   # once
tart run --no-graphics mac-test                                     # terminal 1: leave it open
ssh admin@$(tart ip mac-test)                                       # terminal 2 (password: admin, unverified)
tart stop mac-test                                                  # when done
```

## 1. Install

The Homebrew formula lives in `openai/tools` (it moved from `cirruslabs/cli`):

```bash
brew tap openai/tools
brew install tart
```

If Homebrew complains about an untrusted tap or the `softnet` dependency: `brew trust openai/tools`.

## 2. Create a VM

```bash
tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest mac-test
```

| Image | Contents | Use it to |
| --- | --- | --- |
| `vanilla` | bare macOS, no Homebrew | test `bin/mac-setup brew` from scratch |
| `base` | vanilla + Homebrew and common tools | skip the brew install |

- The disk is 50 GB (sparse; about 38 GB used here) and the cached image about 28 GB. Check free disk space first.
- The first `clone` downloads the image into Tart's cache; later clones reuse it.
- If the clone fails, check the image name on Cirrus Labs' package list.
- `tart list` shows the local VMs and the cached images.

## 3. Run it

### Headless + SSH (recommended)

Work from your normal terminal, where copy/paste just works:

```bash
tart run --no-graphics mac-test       # terminal 1: leave it open
ssh admin@$(tart ip mac-test)         # terminal 2
```

- Login is usually `admin` / `admin` (from the image build template; *unverified*, confirm on first boot).
- Ghostty sets `TERM=xterm-ghostty`, unknown to a fresh VM. `dotfiles/ghostty/config` enables Ghostty's `ssh-terminfo`, which should cover
  this too (*unverified on the VM*). If you still get `unknown terminal type`: `ssh -o SetEnv=TERM=xterm-256color admin@$(tart ip mac-test)`.
- A running VM keeps a CPU core busy and warms up the Mac. Stop it when you are done.

### With a window

```bash
tart run mac-test --dir=mac-setup:$HOME/projects/mac-setup:ro
```

Host/VM clipboard sharing needs the Tart guest agent in the guest (*unverified*: the `base` image should have it, `vanilla` may not). SSH avoids the question.

## 4. Get the project into the VM

**Shared folder** (works with or without a window): add `--dir=mac-setup:$HOME/projects/mac-setup:ro` to `tart run`.
Inside the VM it should appear at `/Volumes/My Shared Files/mac-setup`, read-only (*unverified*). Copy it and run from the copy:

```bash
cp -R "/Volumes/My Shared Files/mac-setup" ~/mac-setup
cd ~/mac-setup && bin/mac-setup brew
```

Inside the VM `mac-setup` is not on the PATH until `bin/mac-setup dotfiles` has run and you open a new shell, so call it as `bin/mac-setup` from the copy.

The copy matters: `ssh` and `dotfiles` link files in `$HOME` to the repo path, so it must be stable and writable.

**From the host**: `scp -r ~/projects/mac-setup admin@$(tart ip mac-test):~/`

## 5. Stop, reset, delete

```bash
tart stop mac-test                 # or inside the VM: sudo shutdown -h now
tart delete mac-test               # delete the VM (the downloaded image stays cached)
tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest mac-test   # recreate from cache
tart prune --help                  # free the image cache (the next clone re-downloads)
```

To retry quickly without re-downloading, keep a pristine copy and clone from it:

```bash
tart clone mac-test mac-test-clean                       # before changing anything
tart delete mac-test && tart clone mac-test-clean mac-test
```

## 6. Testing the SSH scripts without real servers

Never point tests at real servers. Either use a throwaway HOME:

```bash
mkdir /tmp/fakehome && HOME=/tmp/fakehome bin/mac-setup ssh test --generate
```

or run a Linux container with `sshd` (Docker or Apple's `container`) and add it as a server alias.
