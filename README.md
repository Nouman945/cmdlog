# cmdlog: bash command history with time, folder, duration and exit code

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Shell: bash 5+](https://img.shields.io/badge/shell-bash%205%2B-4EAA25)
![Platform: Linux](https://img.shields.io/badge/platform-Linux-lightgrey)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-brightgreen)

cmdlog is a shell history logger for Linux. It records every command you run in bash together with **when** you ran it, **in which folder**, **how long it took** and its **exit code**. Then it lets you find that command again: by folder, by day, by text, from the terminal or from a local web UI.

Plain `~/.bash_history` forgets the folder and loses commands when two terminals are open. cmdlog keeps all of it in one local SQLite file.

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshot-light.png">
  <img src="docs/screenshot-dark.png" alt="cmdlog web UI showing bash command history grouped by day and working directory, with exit codes and durations">
</picture>

## Features

- **Working directory for every command.** See what you ran in a project folder, even months later.
- **Timestamps, duration and exit code.** Filter to failed commands only.
- **Search** command text and folder names with plain words.
- **Fuzzy picker on Alt+H** (needs [fzf](https://github.com/junegunn/fzf)). Pick an old command for the current folder and it lands on your prompt.
- **Local web UI.** Commands grouped by day and by folder, a 6 week activity strip, click to copy, "copy with cd".
- **Imports your existing `~/.bash_history`** on install.
- **Fast.** The shell hook uses bash builtins only. No program is started per command.
- **Private.** Everything stays on your machine. No account, no sync, no telemetry, no daemon.
- **No dependencies.** One Python file (standard library only), one bash file, one HTML file.

## Install

Needs Linux, bash 5 or newer and Python 3.8 or newer.

```bash
git clone https://github.com/Nouman945/cmdlog.git ~/cmdlog
~/cmdlog/install.sh
```

Open a new terminal. Logging starts from there.

The installer links `cmdlog` into `~/.local/bin`, adds one line to `~/.bashrc` (a backup is saved as `~/.bashrc.before-cmdlog`), adds a "Command Log" entry to your app menu and imports `~/.bash_history`.

## Usage

```
cmdlog                 latest commands
cmdlog here            commands run in this folder (-r adds subfolders)
cmdlog today           also: yesterday, week
cmdlog docker build    search command text and folder names
cmdlog dirs            folders you worked in, latest first
cmdlog top             commands you run most
cmdlog pick            fuzzy picker (same as Alt+H)
cmdlog ui              open the web UI
cmdlog stats           totals and where the data lives
```

Example:

```
$ cmdlog today
Tue 29 Dec  (today)
  09:12  ~/code/shop-api  git pull --rebase  1.9s
  09:13  ~/code/shop-api  docker compose up -d  8.3s
  09:19  ~/code/shop-api  pytest -q tests/test_orders.py  exit 1  15s
  09:29  ~/code/shop-api  pytest -q tests/test_orders.py  13s
  10:05  ~/code/shop-web  npm run build  41s
  10:31  ~                ssh build-server  exit 255  30s

$ cmdlog dirs
  runs  last used          folder
   127  today 10:46        ~/code/shop-api
    77  today 10:08        ~/code/shop-web
   104  yesterday 16:43    /etc/nginx
```

Filters work on every list:

| Option | Meaning |
|---|---|
| `-d DIR` | only this folder |
| `-r` | include subfolders |
| `--since 3d` | also `12h`, `2w`, `today`, `2026-12-25` |
| `--day yesterday` | one day, also `2026-12-25` |
| `-f` | only commands that failed |
| `-n 100` | how many to show, `0` for all |
| `--full` | do not cut long commands |
| `--ids` | show entry ids, used by `cmdlog forget` |

### Alt+H picker

Press **Alt+H** at the prompt. It lists the commands you ran in the current folder and its subfolders. Enter puts the chosen one on your prompt so you can edit it before running. Ctrl+A switches to all folders, Ctrl+O switches back.

To use another key, set `CMDLOG_KEY` before the hook line in `~/.bashrc`, for example `CMDLOG_KEY='\C-g'`.

### Web UI

`cmdlog ui` opens the viewer at `http://127.0.0.1:8790`. It listens on localhost only and stops by itself 15 minutes after you close the page. Use `cmdlog ui --tab` to open it as a normal browser tab, and `CMDLOG_PORT` to change the port.

## Privacy

- The log is a local SQLite file at `~/.local/share/cmdlog/cmdlog.db`, readable only by you.
- A command typed with a **leading space is not logged**. Use that for anything with a password or token.
- Remove an entry with `cmdlog --ids` then `cmdlog forget ID`, or `cmdlog forget --match TEXT`. The web UI has a delete button on each row.
- The web UI rejects requests that do not come from its own localhost page.

## How it works

1. `hook.bash` is sourced from `~/.bashrc`. `PS0` stores the start time right before a command runs. `PROMPT_COMMAND` then appends one record to `~/.local/share/cmdlog/spool.log`.
2. `cmdlog` moves the spool into SQLite whenever it runs.
3. `cmdlog ui` serves `ui.html` with Python's built in HTTP server.

The hook removes `ignoredups` from `HISTCONTROL`. Without that bash hides a repeated command and it could not be logged. `ignorespace` stays as it is.

## FAQ

**How do I see which directory a bash command was run in?**
Bash does not save that. Install cmdlog, then use `cmdlog here` inside the folder or `cmdlog -d ~/some/folder`.

**Does bash history save timestamps?**
Only if you set `HISTTIMEFORMAT`, and never the folder, duration or exit code. cmdlog saves all four for every command.

**Does it slow down my prompt?**
The hook took about 1 ms per prompt in my test. It runs one subshell and no external program.

**Is my shell history sent anywhere?**
No. There is no network code apart from the localhost viewer.

**Does it work with zsh or fish?**
Not yet. It needs bash 5 or newer. macOS is not tested.

**What is not logged?**
Commands typed with a leading space, and commands you run on a remote machine after `ssh` (only the `ssh` itself is logged). Old commands imported from `~/.bash_history` have a time only if `HISTTIMEFORMAT` was set, and never a folder.

**How is this different from Atuin, McFly or hstr?**
[Atuin](https://github.com/atuinsh/atuin) does more, like syncing history between machines and supporting zsh and fish. cmdlog is the small option: no binary to install, no sync, and a browser view that groups your history by folder. If you only want better Ctrl+R, [McFly](https://github.com/cantino/mcfly) and [hstr](https://github.com/dvorka/hstr) are good choices.

## Uninstall

```bash
sed -i '/# cmdlog$/d' ~/.bashrc
rm ~/.local/bin/cmdlog ~/.local/share/applications/cmdlog.desktop
rm -r ~/.local/share/cmdlog    # this deletes the log
```

## License

[MIT](LICENSE)
