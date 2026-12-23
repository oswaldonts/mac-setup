# Herdr

Terminal workspace manager for AI coding agents: it keeps terminals (and the agents running in them) alive when you close the window.
Docs: https://herdr.dev/llms.txt (index of the raw docs for the installed version).

> Written for herdr 0.9.5 from its official docs. The shortcuts marked *mine* are in `dotfiles/herdr/config.toml`
> (installed by `scripts/setup-dotfiles.sh`). Anything not listed there was not tested here. When in doubt:
> `herdr --help`, `prefix+?` inside herdr, or `herdr config check`.

## 1. Concepts

```
Workspace  = one project / app (the "Spaces" list in the sidebar)
 └─ Tab    = one scenario or process (code, tests, pipelines...)
     └─ Pane = one real terminal; a tab can be split into several
```

- **Agent**: not something you create. It is a process herdr recognizes inside a pane (Claude Code, Codex...).
  Its state: `blocked` (needs you), `working`, `done` (finished, not seen yet), `idle`, `unknown`.
- **Session**: the persistent herdr server. `herdr` attaches to the default one.
- A workspace's state in the sidebar is the roll-up of its agents, so you see which project needs attention.

## 2. Keys

The prefix is `ctrl+b`: press it, release, then the action key. The prefix-free shortcuts are *mine*; the prefix ones keep working.

| Action | Prefix | Prefix-free (mine) |
| --- | --- | --- |
| Previous / next tab | `prefix+p` / `prefix+n` | `ctrl+alt+←` / `ctrl+alt+→` (also `ctrl+alt+[` / `]`) |
| Jump to tab 1–9 | `prefix+1..9` | `ctrl+alt+1..9` |
| New tab | `prefix+c` | `ctrl+alt+t` (also `ctrl+alt+c`) |
| Goto picker (every agent/terminal, grouped by workspace) | `prefix+g` | `ctrl+alt+g` |
| Workspace navigation | `prefix+w` (leave with `Esc`) | |
| New / rename / close workspace | `prefix+shift+n` / `+shift+w` / `+shift+d` | |
| Close tab | `prefix+shift+x` | `ctrl+alt+x` |
| Split right / down | `prefix+v` / `prefix+minus` | `ctrl+alt+d` (right) |
| Move between panes | `prefix+h/j/k/l` | `ctrl+alt+h` / `ctrl+alt+l` (left / right) |
| Zoom pane / close pane | `prefix+z` / `prefix+x` | |
| Copy mode | `prefix+[` | |
| Toggle sidebar | `prefix+b` | |
| Detach (everything keeps running) | `prefix+q` | |
| All bindings | `prefix+?` | |

`ctrl+alt` was chosen because terminals and macOS leave it free. On Linux (GNOME, Konsole) `ctrl+alt+arrows` is taken.

### Goto picker (`ctrl+alt+g`)

Lists each agent or terminal on its own row, grouped by workspace, so it replaces the sidebar. `Enter` jumps to the row;
`/` searches names, tabs, workspaces, branches or paths; outside search, `b` / `w` / `i` / `d` filter blocked / working / idle / done
agents and `a` shows everything again.

## 3. Names and IDs

Rename (keyboard opens a text box: type, `Enter` confirms, `Esc` cancels; right click on tabs / workspaces / agents also works):

| What | Keyboard | CLI |
| --- | --- | --- |
| Tab | `prefix+shift+t` (mine: `ctrl+alt+shift+t`) | `herdr tab rename <tab_id> <name>` |
| Workspace (space) | `prefix+shift+w` | `herdr workspace rename <workspace_id> <name>` |
| Pane | `prefix+shift+p` | `herdr pane rename <pane_id> <name>` |
| Agent | none | `herdr agent rename <target> <name>` (`--clear` to remove) |

IDs look like `wA` (workspace), `wA:t1` (tab), `wA:p1` (pane). List them with `herdr workspace list`, `herdr tab list`, `herdr pane list` and `herdr agent list`
(the agent JSON has `workspace_id`, `tab_id`, `pane_id`, `agent_status`, `cwd`).

An agent `<target>` is **a unique agent name or the ID of the pane hosting it** (e.g. `wA:p1`). The terminal id (`term_...`) and the bare
kind (`claude`) are not valid targets. Herdr detects the agent kind by itself; `agent rename` only gives that agent your own name, after
which `herdr agent get|focus|read <name>` work too.

## 4. Sidebar

Shows the **Spaces** (workspace, git branch, rolled-up agent state) and the **Agents** (state, workspace, tab, agent name).
It is hidden by default here:

```toml
[ui]
sidebar_collapsed_mode = "hidden"   # default "compact" keeps a strip of icons
sidebar_start_collapsed = true
```

`prefix+b` toggles it. It is useful once several agents run in parallel; with one agent the Goto picker is enough.

## 5. What else it gives you

- **Persistence**: `prefix+q` detaches; panes and agents keep running; `herdr` reattaches. `herdr server stop` ends everything.
  After a full stop, the saved session shape is restored.
- **Named sessions**: `herdr session attach work` (separate panes, tabs and workspaces; same config file).
- **Claude Code integration**: `herdr integration install claude` lets herdr resume the same Claude session after a server restart
  and read its state directly (*unverified here*). Other agents: `herdr integration --help`, or the integrations tab in settings (`prefix+s`).
- **Notifications** (tested here: `herdr`, `terminal` and `system` all work): herdr notifies when a background agent finishes or needs input. `[ui.toast] delivery` is one of `herdr` (in-app toast, **the one used here**),
  `terminal` (Ghostty asks macOS; needs Ghostty's notification permission), `system` (needs `brew install terminal-notifier` **and** its own
  permission in System Settings > Notifications; without it herdr falls back to `osascript`, shown as "Script Editor") or `off`.
  Test any of them without waiting for an agent: `herdr notification show "title" --body "text" --sound done`.
  Also `delay_seconds`, `[ui.toast.herdr] position` and `ui.sound.*` (per-agent sounds).
- **Git worktrees**: `prefix+shift+g` / `herdr worktree ...`, so two agents on the same app can use separate checkouts without
  overwriting each other's files (*unverified here*).
- **Remote machines**: `herdr --remote <ssh-target>` or saved machines (`herdr machine ...`).
- **Automation**: `herdr workspace|tab|pane|agent ...` from scripts or from another agent. `herdr --skill` prints a skill file that
  teaches an agent to use it.
- **Status area**: `ui.tab_bar_right` can show the time, hostname or the output of a command at the right of the tab row.

## 6. Automation: several agents on one project

Idea: separate functions of one project into tabs, each with its own agent, and let one agent hand work to another.

```
Tab "code"  -> agent A writes code
Tab "tests" -> agent B runs / reviews tests
```

The orchestrator is agent A (it runs shell commands); herdr only provides the commands:

```bash
herdr agent prompt <B> "run the tests for what changed" --wait   # send a prompt and wait until B finishes
herdr agent read <B>                                              # read what B answered
herdr agent wait <B> --until idle --timeout 120000                # just wait (ms)
herdr agent send-keys <B> enter                                   # press keys (e.g. answer an approval)
```

Then A summarizes the result in its own conversation, so it comes back to you in the "code" tab.

- `<B>` is the agent's unique name (`herdr agent rename`) or its pane ID (`wA:p2`). `herdr agent start` launches a named agent in an existing shell pane.
- The three primitives: layout (`herdr workspace|tab|pane create ...`), pane (run commands, send input, read output) and agent (prompt / read / wait).
- Agent A must be allowed to run `herdr ...` (Claude Code asks for approval). `herdr --skill` prints a skill file that teaches an agent these commands.
- If B blocks on an approval, `--wait` can hang: use `--timeout`.
- Both agents share the working directory; for parallel edits use git worktrees (`prefix+shift+g`, `herdr worktree ...`).
- *Not tested yet.* Everything here comes from the CLI reference (https://herdr.dev/llms.txt -> "Agent automation").

## 7. CLI cheat sheet

Tested here unless marked otherwise. Most commands print JSON.

```bash
# status and config
herdr config check                       # validate config.toml
herdr server reload-config               # apply config without restarting panes
herdr server stop                        # end the session and every pane (careful: stops running agents)

# names and IDs
herdr workspace list | tab list | pane list | agent list
herdr workspace rename <workspace_id> <name>
herdr tab rename <tab_id> <name>
herdr pane rename <pane_id> <name>
herdr agent rename <pane_id|name> <name>      # --clear removes the name

# notifications
herdr notification show "title" --body "text" --sound done   # --position top-left|top-right|bottom-left|bottom-right

# agents (from docs, not tested yet)
herdr agent prompt <target> "text" --wait [--timeout MS]
herdr agent read <target>
herdr agent wait <target> --until idle
herdr agent send-keys <target> enter
herdr agent focus <target>
```

## 8. Ghostty opens herdr

`dotfiles/ghostty/config` has `command = /opt/homebrew/bin/herdr`, so every Ghostty window and tab starts herdr instead of zsh. Panes inside herdr are still zsh.

- Absolute path on purpose: Ghostty launched from the Dock has a minimal `PATH`. It is the Apple Silicon Homebrew path.
- All Ghostty windows attach to the **same herdr session**; manage tabs and workspaces in herdr, not in Ghostty.
- `prefix+q` detaches and closes that Ghostty window; the session keeps running.
- Inside herdr `TERM` is `xterm-256color`, so `ssh` + `nano` should not hit the `xterm-ghostty` error (*not tested from a herdr pane*).
- Escape hatch if herdr breaks: `ghostty -e zsh` from another terminal, or comment the `command` line and reload with `Cmd+Shift+,`.
- Needs herdr installed first: it is in the `Brewfile` (`brew "herdr"`), so `scripts/setup-brew.sh` installs it.

## 9. Config

- `~/.config/herdr/config.toml` is a symlink to `dotfiles/herdr/config.toml`.
- Validate: `herdr config check`. Apply without restarting: `herdr server reload-config` (or `prefix+shift+r`).
- If a custom `[keys]` block misbehaves: `herdr config reset-keys` backs up the file and removes it.
- Key reference with every option and default: `curl -fsSL https://raw.githubusercontent.com/herdrdev/herdr/v0.9.5/docs/next/website/src/data/config-reference.json`.
- If changing settings from herdr's own menu replaces the symlink with a regular file, re-run `scripts/setup-dotfiles.sh`
  (it tells you how to switch). *Not checked whether herdr does this.*
