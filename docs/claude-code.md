# Claude Code

Terminal notes for Claude Code: finding and resuming sessions, background sessions, and prompt shortcuts.
Config lives in `dotfiles/claude/settings.json`.

> Written for Claude Code 2.1.352 from `claude --help`, plus things learned while using it (marked *used*).
> Anything not marked *used* was read from the help text and not tested here. When in doubt: `claude --help`,
> `claude <command> --help`, or `/help` inside a session.

## 1. Listing and resuming sessions

| What | How |
| --- | --- |
| Pick from saved conversations | `claude --resume` (or `-r`). Type to filter. |
| Same, with a search term | `claude -r "herdr"` |
| Same, from inside a session | `/resume` |
| Continue the latest one in this directory | `claude -c` |
| Resume by id or name | `claude -r <id-or-name>` |
| Resume the session linked to a PR | `claude --from-pr [number-or-url]` |
| Resume as a copy (new session id) | add `--fork-session` to `-r` / `-c` |

- Name sessions when you start them so the picker is readable: `claude -n "mac-setup"`.
- Left arrow: inside an attached background session, `←` returns to the agent view (the `claude agents` list); `ctrl+z` drops back to your shell. The session keeps running either way. (From `claude attach --help`. If you also saw a left-arrow behavior in the `/resume` picker, note it here.)

## 2. Background sessions

Sessions that keep running without a terminal attached. This is the closest thing to a session list you can look at before entering one.

| What | How |
| --- | --- |
| Start one in the background | `claude --bg` (prints the id) |
| Continue an old session in the background | `claude --bg --resume <session-id>` |
| List them | `claude agents` |
| Enter one | `claude attach <id-or-name>` (part of the name works) |
| Read its recent output without entering | `claude logs <id-or-name>` |
| Stop one (conversation is kept) | `claude stop <id>` |
| Remove it from the list (conversation is kept) | `claude rm <id>` |
| Restart on the current Claude Code version | `claude respawn [id]` or `--all` |

Open question: whether `claude agents` also shows sessions started interactively with Remote Control. Not tested.

## 3. Remote Control and other entry points

- `claude --remote-control "name"`: interactive session with Remote Control on, with a name.
- `claude --cloud [description|session-id|url]`: create or attach to a cloud session.
- `claude --teleport [session]`: resume a teleport session.
- `claude --desktop` (with `-c` or `-r <id>`): open the session in the Claude Desktop app instead of the terminal.

## 4. Prompt shortcuts

- `!` at the start of the prompt: shell mode. *used* The command runs directly in your shell and its output lands in the conversation, so Claude sees it too. Example: `! gcloud auth login`. With `respondToBashCommands: false` (set in `dotfiles/claude/settings.json`) Claude does not reply to these commands on its own.
- `/<name>`: slash commands and skills (`/resume`, `/help`, ...).

## 5. To dig into

- Left arrow and other keys in the `/resume` picker.
- How sessions relate to Remote Control and Claude Desktop.
- Worktrees (`-w`) and tmux (`--tmux`) per session.
- Permission modes (`--permission-mode`) and `dotfiles/claude/settings.json`.
