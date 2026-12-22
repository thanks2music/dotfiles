# dotfiles

> *"Insanity is doing the same thing over and over and expecting different results."*
>
> `setup.sh` is idempotent: run it over and over and you get the same result. So we're sane.
> (Einstein [never said it](https://quoteinvestigator.com/2017/03/23/same/), by the way.)

macOS (Apple Silicon) dotfiles by [@thanks2music](https://github.com/thanks2music), maintained since 2011.
Originally based on [shiwano/dotfiles](https://github.com/shiwano/dotfiles).

## What's inside

| Path | Goes to | What |
|---|---|---|
| `dot.*` | `~/.*` (symlink) | zsh, git, tmux, Vim / Neovim, ... |
| `dot.*.example` | `~/.*` (copied if missing) | Templates for machine-specific files |
| `config/*` | `~/.config/*` (symlink) | Alacritty, fish, ... |
| `bin/*` | `~/bin/*` (symlink) | Small helper scripts |
| `Brewfile*` | `~/.Brewfile` (core, symlink) | Homebrew bundles. `setup.sh` installs the core one; the rest are opt-in |
| `iterm2/DynamicProfiles/` | `~/Library/Application Support/iTerm2/DynamicProfiles` (directory symlink) | The terminal profile (Homework). Edit the JSON, not iTerm2's settings window. See `docs/iterm2.md` |

Machine-specific settings and secrets go in `*.local` files, which git ignores.

## Install

Clone first, then run the script.

```
git clone https://github.com/thanks2music/dotfiles.git ~/dotfiles
bash ~/dotfiles/setup.sh
```

Piping through `curl` is intentionally not documented here. You cannot inspect the
script before it runs, and `setup.sh` clones this repository anyway — so cloning
first is strictly better. See the note at the top of `setup.sh`.

Re-running is safe: phases that already completed report `ok`. It exits
non-zero if any phase failed **or was skipped**, so read the summary rather than
treating a non-zero exit as a failure on its own.

## Claude Code sessions across a restart

`bin/claude-snapshot` records which Claude Code session runs in each tmux pane (a **snapshot**, see
[GLOSSARY.md](GLOSSARY.md)) and reopens them all after the Mac restarts.

```
claude-snapshot save                # before restarting: writes ~/.claude/tmux-snapshots/<date>.json and .md
claude-snapshot restore --dry-run   # after restarting: shows which pane gets which session
claude-snapshot restore             # reopens them with `claude --resume <id>` in the main session
claude-snapshot list                # the snapshots, newest first
```

- A snapshot is also taken every 15 minutes by `launchd/com.thanks2music.claude-snapshot.plist`,
  for a restart nobody planned. It writes nothing when no Claude Code is running or nothing changed,
  and it deletes its own snapshots after 7 days. Failures go to `~/Library/Logs/claude-snapshot/`;
  run it now with `launchctl kickstart gui/$(id -u)/com.thanks2music.claude-snapshot`.
- `restore` without a path picks the newest snapshot taken before tmux last started. It fills the main
  session that iTerm2 already built: windows are matched by name and panes by number, missing ones are
  added, and only panes running a plain shell get `claude --resume`. A session that never got a message
  has no transcript yet and cannot be resumed; it is marked "会話なし" (no conversation) and skipped.
- Panes are matched to sessions by a `SessionStart` hook in `~/.claude/settings.json` (managed in
  avengers) that runs `claude-snapshot record`. A session started before the hook was added is looked up
  in Claude Code's own `~/.claude/sessions/<pid>.json`, which is undocumented, and is marked "推定" (estimated).
- `claude --resume` does not restore the flags a session was started with (`--add-dir`, `--mcp-config`, ...).
  Pass them again by hand in that pane if it needs them.
- tmux-resurrect is not used: it saves the command line (`claude`), not which conversation it was.
- A snapshot taken while the Mac is shutting down can miss some panes. Check the counts with
  `restore --dry-run` or `list`, and pass an older snapshot if needed.

## More

Shell config layers, PATH order and version managers are covered in [CLAUDE.md](CLAUDE.md).
