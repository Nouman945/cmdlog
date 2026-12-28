# cmdlog: bash and zsh command history with time, folder, duration and exit code

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Shell: bash 5+ and zsh 5+](https://img.shields.io/badge/shell-bash%205%2B%20%7C%20zsh%205%2B-4EAA25)
![Platform: Linux](https://img.shields.io/badge/platform-Linux-lightgrey)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-brightgreen)

cmdlog is a shell history logger for Linux. It records every command you run in bash or zsh together with **when** you ran it, **in which folder**, **how long it took** and its **exit code**. Then it lets you find that command again: by folder, by day, by text, from the terminal or from a local web UI.

Plain `~/.bash_history` and `~/.zsh_history` forget the folder, and bash loses commands when two terminals are open. cmdlog keeps all of it in one local SQLite file.

<img src="docs/demo.gif" alt="cmdlog terminal demo: list the commands run in the current folder, find a starred command by its note, and pick an old command with the Alt+H fuzzy picker" width="918">

The same history in the local web UI:

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshot-light.png">
  <img src="docs/screenshot-dark.png" alt="cmdlog web UI showing shell command history grouped by day and working directory, with exit codes and durations">
</picture>

## Features

- **Working directory for every command.** See what you ran in a project folder, even months later.
- **Timestamps, duration and exit code.** Filter to failed commands only.
- **Logged when the command starts.** A dev server or a long job is in the log while it still runs, and stays there if you close the terminal.
- **Stars and notes.** Star a command, write what it is for ("deploy to staging") and find it by that note later.
- **Ignore rules for secrets.** Commands with passwords, tokens or API keys are never written to the log.
- **Search** command text and folder names with plain words.
- **Fuzzy picker on Alt+H** (needs [fzf](https://github.com/junegunn/fzf)). Pick an old command for the current folder and it lands on your prompt.
- **Local web UI.** Commands grouped by day and by folder, a 6 week activity strip, click to copy, "copy with cd".
- **Imports your existing `~/.bash_history` and `~/.zsh_history`** on install.
- **Fast.** The shell hooks use shell builtins only. No program is started per command.
- **Private.** Everything stays on your machine. No account, no sync, no telemetry, no daemon.
- **No dependencies.** One Python file (standard library only), one hook file per shell, one HTML file.

## Install

Needs Linux, Python 3.8 or newer, and bash 5 or newer or zsh 5 or newer.

```bash
git clone https://github.com/Nouman945/cmdlog.git ~/cmdlog
~/cmdlog/install.sh
```

Open a new terminal. Logging starts from there.

The installer links `cmdlog` into `~/.local/bin`, adds one line to `~/.bashrc` and to `~/.zshrc` (backups are saved as `~/.bashrc.before-cmdlog` and `~/.zshrc.before-cmdlog`), adds a "Command Log" entry to your app menu and imports your old history.

A shell gets the hook line when it is your login shell or already has its rc file. To add zsh by hand, put this in `~/.zshrc`:

```zsh
. ~/cmdlog/hook.zsh  # cmdlog
```

## Usage

```
cmdlog                 latest commands
cmdlog here            commands run in this folder (-r adds subfolders)
cmdlog today           also: yesterday, week
cmdlog docker build    search command text and folder names
cmdlog dirs            folders you worked in, latest first
cmdlog top             commands you run most
cmdlog star -m NOTE    star the command you just ran, with a note
cmdlog starred         your starred commands
cmdlog ignore          rules for commands that are never logged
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

### Stars and notes

Search only helps when you remember a word from the command. A note lets you find it by what it does.

```
$ helm upgrade api ./chart -n staging --wait
$ cmdlog star -m "deploy the API to staging"
Starred #1: helm upgrade api ./chart -n staging --wait

$ cmdlog starred
  #1  ~/code/infra  helm upgrade api ./chart -n staging --wait  # deploy the API to staging

$ cmdlog deploy staging      # search also reads the notes
```

- `cmdlog star` with no id stars the last command of this terminal. `cmdlog star ID` stars any entry, ids come from `cmdlog --ids`.
- A star belongs to the command and its folder, so every later run of it shows the star too.
- `cmdlog unstar N` removes star number N. The commands stay in the log.

<img src="docs/screenshot-starred.png" alt="cmdlog starred commands view with notes, folder, run count and last run time">

### Alt+H picker

Press **Alt+H** at the prompt. It lists the commands you ran in the current folder and its subfolders. Enter puts the chosen one on your prompt so you can edit it before running. Ctrl+A switches to all folders, Ctrl+O switches back, Ctrl+S shows only starred commands.

To use another key, set `CMDLOG_KEY` before the hook line, for example `CMDLOG_KEY='\C-g'` in `~/.bashrc` or `CMDLOG_KEY='^G'` in `~/.zshrc`. In zsh, Alt+H is `run-help` by default and cmdlog takes the key over.

### Web UI

`cmdlog ui` opens the viewer at `http://127.0.0.1:8790`. It listens on localhost only and stops by itself 15 minutes after you close the page. Use `cmdlog ui --tab` to open it as a normal browser tab, and `CMDLOG_PORT` to change the port.

## Privacy

- The log is a local SQLite file at `~/.local/share/cmdlog/cmdlog.db`, readable only by you.
- **Ignore rules** keep secrets out. A command that matches a rule is never written, not even to the spool file. The built in rules in [`ignore.default`](ignore.default) cover `password=...`, `--token ...`, `Authorization: Bearer ...`, `user:password@host` URLs, GitHub, GitLab, OpenAI, Hugging Face, Slack and AWS token shapes, `sshpass -p`, `mysql -pSECRET` and `curl -u user:pass`.
- A command typed with a **leading space is not logged** either.
- Remove an entry with `cmdlog --ids` then `cmdlog forget ID`, or `cmdlog forget --match TEXT`. The web UI has a delete button on each row.
- The web UI rejects requests that do not come from its own localhost page.

### Ignore rules

```
cmdlog ignore                          show the built in rules and yours
cmdlog ignore add 'vault (read|write)' add a rule (POSIX regex, lowercase)
cmdlog ignore test 'some command'      would this command be logged?
cmdlog ignore scan                     list logged commands that match a rule
cmdlog ignore scan --delete            and delete them from the log
```

Your rules live in `~/.config/cmdlog/ignore`, one regex per line. A new rule applies from your next command. Values that are a variable, like `TOKEN=$MY_TOKEN`, are still logged because they hold no secret. Set `CMDLOG_DEFAULT_IGNORE=0` before the hook line to turn the built in rules off.

The rules match common shapes, not every possible secret. For anything unusual, add a rule or type a leading space.

## How it works

1. The hook is sourced from your rc file. Right before a command runs it appends a start record to `~/.local/share/cmdlog/spool.log`. At the next prompt it appends the end record with the duration and exit code. `hook.bash` does this with `PS0` and `PROMPT_COMMAND`, `hook.zsh` with `preexec` and `precmd`.
2. `cmdlog` moves the spool into SQLite whenever it runs.
3. `cmdlog ui` serves `ui.html` with Python's built in HTTP server.

In bash, the hook removes `ignoredups` from `HISTCONTROL` and turns `ignorespace` on. Without the first, bash hides a repeated command and it could not be logged. The second is what keeps a leading-space command out of the log. The zsh hook changes no history options.

## FAQ

**How do I see which directory a bash command was run in?**
Bash does not save that. Install cmdlog, then use `cmdlog here` inside the folder or `cmdlog -d ~/some/folder`.

**Does bash history save timestamps?**
Only if you set `HISTTIMEFORMAT`, and never the folder, duration or exit code. cmdlog saves all four for every command.

**Does it slow down my prompt?**
The hook took about 4 ms per command in bash and under 1 ms in zsh in my tests. It uses shell builtins only, no external program.

**Is my shell history sent anywhere?**
No. There is no network code apart from the localhost viewer.

**Does it work with zsh or fish?**
zsh yes, from version 0.3.0. Both shells write to the same log, so you can use bash in one terminal and zsh in another. fish is not supported. macOS is not tested.

**What happens when I close the terminal while a command runs?**
The command is already in the log, because it is written when it starts. It just has no duration or exit code. While it runs, lists show it as `running`.

**What is not logged?**
Commands that match an ignore rule, commands typed with a leading space, and commands you run on a remote machine after `ssh` (only the `ssh` itself is logged). Old history is imported only where it has a time: bash lines written with `HISTTIMEFORMAT` set, zsh lines written with `EXTENDED_HISTORY` set. Imported commands never have a folder.

**How is this different from Atuin, McFly or hstr?**
[Atuin](https://github.com/atuinsh/atuin) does more, like syncing history between machines and supporting fish. cmdlog is the small option: no binary to install, no sync, and a browser view that groups your history by folder. If you only want better Ctrl+R, [McFly](https://github.com/cantino/mcfly) and [hstr](https://github.com/dvorka/hstr) are good choices.

## Uninstall

```bash
sed -i '/# cmdlog$/d' ~/.bashrc ~/.zshrc 2>/dev/null
rm ~/.local/bin/cmdlog ~/.local/share/applications/cmdlog.desktop
rm -r ~/.local/share/cmdlog    # this deletes the log
```

## License

[MIT](LICENSE)
