# Proton Pass CLI (`pass-cli`)

Command-line access to Proton Pass. Installed in the Nix VM from nixpkgs (`proton-pass-cli`, in `nix/darwin.nix`); it is not on the host.
Docs: https://protonpass.github.io/pass-cli/

> Everything below comes from `pass-cli --help` (version 2.8.2). Anything marked *unverified* was not
> tested against a real account. When in doubt: `pass-cli <command> --help`.

## 1. Log in (manual, once per VM; or run `scripts/setup-proton-pass.sh` inside it)

```bash
pass-cli login          # opens a web login in the browser
pass-cli info           # confirm the session (add -o json for scripts)
pass-cli logout
```

`pass-cli login --pat <token>` logs in with a Personal Access Token (`pst_...::...`) for automation.
Treat that token like a password: never commit it, never put it in a script or alias.

## 2. Find things

```bash
pass-cli vault list                          # your vaults
pass-cli item list "Vault name"              # items in a vault
pass-cli item list "Vault name" --filter-type login --sort-by alphabetic-asc
```

Item types: `note, login, alias, credit-card, identity, ssh-key, wifi, custom`.

## 3. Read a value

```bash
pass-cli item view --vault-name "Vault name" --item-title "GitHub"                  # whole item
pass-cli item view --vault-name "Vault name" --item-title "GitHub" --field password # one field
```

- Prefer `--field` so only the value you need is printed.
- Field names (`password`, `username`, ...) are *unverified*: view the whole item once to see them.
- Every item also has a URI: `pass://SHARE_ID/ITEM_ID[/FIELD]`, accepted by `item view` and `item totp`.
- `item list --output json --show-secrets` prints full secrets: avoid it.

## 4. Two-factor codes

```bash
pass-cli item totp --vault-name "Vault name" --item-title "GitHub"
pass-cli totp generate ...        # from a raw secret or otpauth:// URI (see --help)
```

## 5. Generate passwords

```bash
pass-cli password generate random        # random password (see --help for length/options)
pass-cli password generate passphrase    # word-based passphrase
pass-cli password score                  # strength check
```

## 6. Use secrets without writing them down

This is where the CLI pays off for scripts: the secret never lands in a file, history or chat.

```bash
pass-cli run -- some-command             # runs a command with secrets as environment variables
pass-cli run --env-file .env -- ./deploy.sh
pass-cli inject -i template.txt -o out.txt   # fills secret references in a template (out.txt is mode 600)
```

- `run` masks secrets in the command's output unless you pass `--no-masking`.
- Which reference syntax goes inside `.env` / templates (IDs vs names) is *unverified*: check `pass-cli run --help`
  and the docs before relying on it.
- Keep the `.env` / template free of real values: only references. Output files from `inject` are secrets, delete them after use.

Idea for this repo (unverified): feed `TS_AUTHKEY` to `scripts/setup-tailscale.sh` from an item instead of pasting it:

```bash
TS_AUTHKEY="$(pass-cli item view --vault-name "Vault name" --item-title "Tailscale key" --field password)" \
  scripts/setup-tailscale.sh macmini
```

## 7. Create and edit

```bash
pass-cli item create --help      # login, note, credit-card, ssh-key, alias, ...
pass-cli item update --help
pass-cli item trash ...          # move to trash (reversible with item untrash)
pass-cli item delete ...         # permanent: think twice
```

## 8. Other commands worth knowing

- `pass-cli ssh-agent` (`start`, `load`, `daemon`, `debug`): serves or loads SSH keys stored in Proton Pass.
  Interesting alternative to files in `~/.ssh`, but this repo's flow keeps one key per Mac; read the docs before switching.
- `pass-cli settings view|set|unset`: persistent CLI settings.
- `pass-cli update`: check for and install updates (Homebrew users: prefer `brew upgrade`).
- `pass-cli export`: dumps your data. Treat the output as the most sensitive file you own.
- `pass-cli agent`: for AI agents. Not used here; understand what it grants before enabling it.

## Safety rules

- Don't paste a secret into chat, an issue or a commit. Don't echo it in a shared terminal.
- Prefer `--field`, `run` and `inject` over printing whole items.
- Shell history keeps what you type, not what a command prints: reading a secret is safer than typing one.
- The repo is public: it may contain references and commands, never values.
