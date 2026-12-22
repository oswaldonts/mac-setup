# Testing on a clean macOS VM with Tart

Use a throwaway macOS VM to try scripts and configs without touching your real Mac.
Apple Silicon only. Docker / Apple `container` cannot run macOS (they run Linux), so a VM is the way.

> Commands below come from Tart's docs and were not all verified on this machine.
> If one fails, check `tart --help`.

## Install

The Homebrew formula moved from `cirruslabs/cli` to `openai/tools`:

```bash
brew tap openai/tools
brew install tart
```

If Homebrew complains about an untrusted tap or the `softnet` dependency: `brew trust openai/tools`.

## Create a VM

```bash
tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest mac-test
```

- `vanilla`: bare macOS, no Homebrew. Use it to test `setup-brew.sh` from scratch.
- `base`: same image plus Homebrew and common tools. Faster if you don't need to test the brew install.
- The image is ~50 GB uncompressed (sparse). Keep an eye on free disk space.
- The first `clone` downloads the image into Tart's cache. Later clones reuse it.
- Check the exact image name on Cirrus Labs' package list if the clone fails.

## Run it

```bash
tart run mac-test --dir=mac-setup:$HOME/projects/mac-setup:ro
```

Login is usually `admin` / `admin` (from the image build template; confirm on first boot).

## Headless + SSH (recommended)

Run the VM without a window and work from your normal terminal, where copy/paste just works:

```bash
tart run --no-graphics mac-test       # terminal 1: leave it open
ssh admin@$(tart ip mac-test)         # terminal 2: log in (password: admin)
```

- Ghostty sets `TERM=xterm-ghostty`, which the VM does not know (`unknown terminal type`).
  Override it for plain `ssh` commands: `ssh -o SetEnv=TERM=xterm-256color admin@$(tart ip mac-test)`.
  (For your own servers, Ghostty's `ssh-terminfo` integration in `dotfiles/ghostty/config` handles it.)
- A running VM keeps a CPU core busy and warms up the Mac. Stop it when you are done: `tart stop mac-test`.
- The shared folder (`--dir=...`) works in this mode too: add it to the `tart run` command.
- Use `scp -r <repo> admin@$(tart ip mac-test):~/` to copy files in.
- Stop the VM with `tart stop mac-test` (or shut it down from inside over SSH: `sudo shutdown -h now`).
- With the graphical window, host/VM clipboard sharing needs the Tart guest agent in the guest.
  The `base` image has it; `vanilla` may not. SSH avoids the question.

## Copy the project in

Inside the VM, the shared folder appears at `/Volumes/My Shared Files/mac-setup` (read-only).
Copy it, then run from the copy (the SSH setup links `~/.ssh/config` to the repo path, so it must be stable):

```bash
cp -R "/Volumes/My Shared Files/mac-setup" ~/mac-setup
cd ~/mac-setup && scripts/setup-brew.sh
```

Alternative from the host: `scp -r <repo> admin@$(tart ip mac-test):~/`.

## Reset or delete

```bash
tart list                          # what exists
tart delete mac-test               # delete the VM (the downloaded image stays cached)
tart clone ghcr.io/cirruslabs/macos-tahoe-vanilla:latest mac-test   # recreate from cache
tart prune --help                  # free the image cache (next clone re-downloads)
```

To retry quickly without re-downloading, keep a pristine copy and clone from it:

```bash
tart clone mac-test mac-test-clean     # before changing anything
tart delete mac-test && tart clone mac-test-clean mac-test
```

## Testing the SSH scripts without real servers

Do not point tests at real servers. Either use a throwaway HOME:

```bash
mkdir /tmp/fakehome && HOME=/tmp/fakehome scripts/setup-ssh.sh test --generate
```

or run a Linux container with `sshd` (Docker or Apple's `container`) and add it as a server alias.
