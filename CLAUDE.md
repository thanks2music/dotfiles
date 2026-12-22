# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

This is a personal dotfiles repository for macOS (Apple Silicon) based on [shiwano's dotfiles](https://github.com/shiwano/dotfiles). It manages shell configuration, development tools setup, and environment configurations through symbolic linking.

## Installation & Setup

### Initial Setup
```bash
# Fresh installation (clone first, then run — do NOT pipe curl into bash)
git clone https://github.com/thanks2music/dotfiles.git ~/dotfiles
bash ~/dotfiles/setup.sh

# Local setup (if repository already exists)
cd ~/dotfiles
./setup.sh
```

The setup script performs:
1. Clones repository to `~/dotfiles`
2. Creates symbolic links for `~/bin` executables
3. Links `~/.config` directory contents
4. Symlinks all `dot.*` files to home directory (as `.filename`)
5. Copies `dot.*.example` files if they don't exist
6. Sets up Neovim configuration (plugins are installed by `vim.pack` on first launch)
7. Installs Homebrew (macOS only)

### Package Management
```bash
# setup.sh installs the core Brewfile automatically. The other three are opt-in:
brew bundle install --file=~/dotfiles/Brewfile            # core (both machines)
brew bundle install --file=~/dotfiles/Brewfile.desktop    # heavy / desktop-only
brew bundle install --file=~/dotfiles/Brewfile.vscode     # VS Code itself + extensions
brew bundle install --file=~/dotfiles/Brewfile.mas        # Mac App Store apps (sign in to the App Store first)

# Update everything by hand (Homebrew formulae + casks, App Store, pnpm globals)
brew-up        # run from iTerm2, not Zed: cask upgrades quit running apps (Zed, Docker)
brew-up -n     # --dry-run: brew update and the preview only, changes nothing
```

`brew-up` first prints a preview of everything it would upgrade (old → new version) for Homebrew,
the App Store and pnpm, then asks y/N for each of the three before upgrading anything.

A **self-updating app** (see `GLOSSARY.md`; a cask with `auto_updates true`, such as Chrome or Firefox) is left
to the app: `brew-up` and the daily check set `HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS=1`, which takes it out of
`brew outdated` and `brew upgrade` (Homebrew 7 otherwise upgrades it when the app is older than the cask).
The preview lists only its name. An app that is rarely opened stays old until it is opened.

### Held packages (`brew-hold`)

A **held package** (see `GLOSSARY.md`) is never upgraded, by `brew-up` or by the daily check:
for example TablePlus, whose paid licence covers only versions up to 26.x.

- List them in `brew-hold` at the repository root: `<formula|cask> <name> [<bundle id>]  # reason`.
  The reason is shown in the preview; the repository is public, so keep it publishable.
- `tools/brew-hold.sh sync` makes Homebrew match the list (run by `brew-up` first and by `setup.sh` after
  `brew bundle`): it `brew pin`s what is listed, `brew unpin`s anything pinned that is not, and with a
  bundle id also turns off the app's own Sparkle updater (`SUEnableAutomaticChecks` / `SUAutomaticallyUpdate`).
  If any line cannot be read, it warns and unpins nothing that run. Removing a cask from the list unpins it
  and turns its app's updater back on (`defaults delete`; the bundle id is read from the cask's `.app`.
  This also undoes an updater the owner had turned off by hand). Run `brew-up` after editing the list (the daily check also reads the list,
  so it skips a held package even before it is pinned).
- Holding keeps the version installed; it cannot install an older one. On a new Mac `brew bundle` installs
  the latest, so reinstall the licensed version by hand (`setup.sh` warns).

### Update checks (LaunchAgent)

`bin/brew-update-check` runs daily at 12:00 via `launchd/com.thanks2music.brew-update-check.plist`
(rendered into `~/Library/LaunchAgents` and loaded by `setup.sh`'s `phase_launchd`).

- It auto-upgrades **formulae only**, and only on AC power. `terraform` is excluded (`EXCLUDE`)
  because projects pin it; `brew-up` still upgrades it. Do not `brew pin` instead — pinning
  also blocks `brew-up`, and pins belong to held packages (`brew-up` removes pins not in `brew-hold`).
- Everything else (casks, `mas outdated`, `pnpm outdated -g`, same-series asdf releases) is
  only reported (self-updating apps and held packages are not counted), via macOS notification,
  one Todoist task in "Private 🎧" (needs `TODOIST_API_TOKEN` in `~/.airc.local`), and a line printed by `.zshrc` from
  `~/.cache/brew-update-check/motd`.
- Logs: `~/Library/Logs/brew-update-check/`. Run now:
  `launchctl kickstart gui/$(id -u)/com.thanks2music.brew-update-check` (no `-k`: it would kill a run in progress)

## File Structure & Naming Convention

- `dot.*` → Symlinked to `~/.*` (e.g., `dot.zshrc` → `~/.zshrc`)
- `dot.*.example` → Template files copied to `~/.{filename}` if not exists
- `dot.*.local` → Local overrides (not tracked in this public repository). A `.local`
  that should still be versioned (project names, paths) lives in the private avengers repository,
  whose `bootstrap.sh` symlinks it into `~`; secrets are sops-encrypted there and decrypted into `~`
- `bin/` → Executable scripts symlinked to `~/bin`
- `config/` → Configuration files symlinked to `~/.config`
- `tools/` → Helper scripts run by hand or by git (not linked to `~/bin`)
- `brew-hold` → Held packages that `brew-up` and the daily check never upgrade (see above)
- `iterm2/DynamicProfiles/` → The terminal profile (Homework) as a Dynamic Profile. While iTerm2 is not running,
  `setup.sh` symlinks `~/Library/Application Support/iTerm2/DynamicProfiles` to this directory and makes Homework the
  default profile. Changes made in iTerm2's settings window are not saved to the file: edit the JSON
  (see `docs/iterm2.md` and `docs/adr/0001-iterm2-profile-as-dynamic-profile.md`)
- `launchd/` → LaunchAgent templates (`__HOME__` placeholder). `setup.sh` renders them into
  `~/Library/LaunchAgents` and loads them (generated, not symlinked: plists need absolute paths)
- `.gitattributes` → Assigns a git clean filter to `config/zed/settings.json`
  (`tools/git-filter-zed-settings.sh`; see its header for what it does and how to change the defaults)

### Configuration Layers

The shell configuration is split into multiple layers (loaded in order):

**ZSH:**
1. `.zshenv` - Read on **every** zsh invocation (interactive, non-interactive, scripts).
   Sources `.airc` then `.airc.local`, so Claude Code settings and API keys reach
   child processes such as MCP servers. Also exports `XDG_CONFIG_HOME` (Homebrew reads
   `trust.json` from there; launchd jobs need it too). Keep it silent and cheap.
2. `.zprofile` - Login shells only. Holds `brew shellenv` (the only place it lives).
3. `.zshrc` - Main interactive configuration
4. `.aliasrc` - Shared aliases
5. `.aliasrc.local` - Local aliases
6. `.cloudrc` - Cloud provider configs (AWS, GCP)
7. `.cloudrc.local` - Local cloud configs
8. `.zshrc.local` - Local overrides (**last**, so it wins over everything above)

Note: `.airc` / `.airc.local` moved from `.zshrc` to `.zshenv`. `.zshrc` is only read by
interactive shells, so anything defined there never reaches a fresh non-interactive zsh
(cron, `#!/bin/zsh` scripts, `ssh host cmd`).

**Bash:**
1. `.bash_profile` - Login shell configuration
2. `.bashrc` - Interactive shell configuration

## Key Development Tools

### Version Managers
- **asdf** - The only version manager. Scoped to language runtimes
  (Node.js, Ruby, Python, Java, Go, Bun, Rust) via `dot.tool-versions`.
  Run `bash tools/asdf.sh` to install plugins and pinned versions.
- CLI tools (kubectl, helm, jq, yq, direnv, terraform) come from Homebrew, not asdf.
- rbenv / anyenv were removed: they layered shims on top of asdf and changed
  the resolution order.

### Package Managers
- **Homebrew** - macOS package manager (`/opt/homebrew` for Apple Silicon)
- **pnpm** - Node.js package manager. Note asdf shims come FIRST in PATH, so
  asdf-managed runtimes win; pnpm global tools (vercel etc.) are still reachable
  because asdf does not manage them. pnpm itself is not managed by asdf: it updates
  itself with `pnpm self-update`, and projects pin their version with `packageManager`.
  Since pnpm 11, global commands (including pnpm) live in `$PNPM_HOME/bin`.
  See `docs/pnpm-upgrade-and-global-cli.md`
- **Composer** - PHP package manager

### Shell & Terminal
- **zsh** - Default shell with Powerlevel10k theme
- **tmux** - Terminal multiplexer with custom keybindings
- **neovim** - Primary editor (aliased as `vi`, `vim`)

### ccstatusline (Claude Code status line)
- Config: `config/ccstatusline/settings.json` → `~/.config/ccstatusline/` (directory symlink)
- The version Claude Code runs is pinned in `~/.claude/settings.json` (`statusLine.command` and the
  `--hook` entries, managed in avengers). Open the editor with the **same** version:
  `bunx ccstatusline@<pinned>`. A newer editor migrates the config to a schema the pinned
  renderer does not understand (2026-12-01: v2.2.34 moved the config to schema v4 and dropped `flexMode`;
  v2.2.27 then fell back to `full-minus-40`, leaving 40 empty columns on the right).
- To upgrade, bump every pin and open the editor with the new version in the same change.
  Saving from the editor also rewrites the `hooks` in `~/.claude/settings.json`; run avengers'
  `snapshot.sh` afterwards.

## Common Commands & Workflows

### Tmux Sessions

iTerm2 attaches to the `main` session on launch (`dot.zshrc` runs `bin/tmux-main --auto`).
When it does not exist, it is built from the windows listed in `~/.tmux-main.local`
(not in this repository, see `dot.*.local` above; `dot.tmux-main.local.example` shows the format).
When it exists, it is attached as it is. A second iTerm2 tab, Zed and VS Code stay plain zsh.
See `GLOSSARY.md` for "main session" and "window" (the owner's "tab" is a tmux window).

Before restarting the Mac, `claude-snapshot save` records the Claude Code session in each pane; after
restarting, `claude-snapshot restore` reopens them in main (`--dry-run` first). See README.md and the
header of `bin/claude-snapshot`. A LaunchAgent also saves every 15 minutes.

```bash
# Attach to main (build it if missing); from inside tmux, switch to it
t

# Create new session
tn session-name

# Attach to session (or create if doesn't exist)
ta session-name

# Attach or create new
tan

# Kill session
tk session-name

# List sessions
tls

# Tmux keybindings (prefix: Ctrl-t)
Ctrl-t , - Split into 4 panes
Ctrl-t . - Split into 4 panes with AI tools (Gemini + Claude)
Ctrl-t ; - Split into 4 panes with monitoring tools
Ctrl-t n - New window with current directory
Ctrl-t e - New window with nvim
Ctrl-t v - Vertical split
Ctrl-t h - Horizontal split
Ctrl-t T / N - Set the pane label shown on the pane's top border (empty to clear; see GLOSSARY.md)
               Claude Code sets its own label with bin/claude-pane-label; a label set by hand wins
Ctrl-t O - Pick a .md path shown in the pane (or in recent Claude Code replies) and open it in Typora (macOS only, bin/tmux-open-md)
```

### Git Workflows (with fzf integration)
```bash
# Interactive git file operations
a              # Add files (fzf selection)
r              # Restore files (fzf selection)
edit-git-file  # Edit git tracked files (fzf)
edit-git-changed-file  # Edit changed files (fzf)

# Git aliases
g    # git
ga   # git add -A
gg   # git grep
s    # git status
st   # git status -s
d    # git diff
```

### LLM/AI Tools
```bash
# Claude CLI
cl                    # claude
claude-cost           # Check Claude API usage (bunx ccusage)
csid "keyword"        # Search Claude session IDs
claude-find "keyword" # Find Claude sessions with timestamp

# The dotfiles include AI configurations in ~/.airc and ~/.airc.local
```

### Cloud Provider Management
```bash
# AWS
aws-t2m       # Switch to thanks2music profile
aws-t4v       # Switch to thanks4ven profile
aws-tokyo     # AWS Tokyo region
aws-us        # AWS US East region

# Google Cloud
gcloud-default      # Activate default configuration
gcloud-personal     # Activate personal configuration
gcloud-thanks4ven   # Activate business configuration
gcloud-company      # Activate company configuration
gcloud-current      # Show current active configuration
```

### Development Shortcuts
```bash
# Navigate
dotf        # cd ~/dotfiles
..          # cd ../
...         # cd ../../
....        # cd ../../../

# Editor
o           # Open with $EDITOR
vi/vim      # neovim (aliased)

# Package managers
pn/pm       # pnpm

# Utilities
cat         # bat (with syntax highlighting)
reload      # Reload shell configuration
```

### Search & File Operations
```bash
# FZF-based functions
move-to-ghq-directory      # Navigate to ghq managed repository
grep-git-files "pattern"   # Ripgrep with pager

# File compression/extraction
compress file.txt          # Create tar.gz
extract archive.tar.gz     # Auto-detect and extract
```

## Environment Variables

### Critical Paths
- `GOPATH`: `$HOME/code`
- `PNPM_HOME`: `$HOME/Library/pnpm` (`$PNPM_HOME/bin` goes on PATH behind the asdf shims, so asdf wins)
- `BREW_PREFIX`: `/opt/homebrew` (Apple Silicon)
- `ANDROID_SDK_ROOT`: `$HOME/Library/Android/sdk`
- `JAVA_HOME`: Set from Homebrew OpenJDK (the Android Studio branch was removed
  because it silently differed between machines)

### PATH Priority
1. `$BREW_PREFIX/opt/openjdk/bin` (JAVA_HOME)
2. `$HOME/.bun/bin`
3. `$HOME/.asdf/shims` (asdf-managed runtimes — these win over pnpm)
4. `$PNPM_HOME/bin` (pnpm and its global packages)
2. `$HOME/bin`
3. Homebrew bins
4. asdf shims (Node.js, Ruby, Python, etc.)
5. System bins

## Vim/Neovim Configuration

- Main config: `dot.vimrc` (symlinked to `~/.config/nvim/init.vim`)
- Plugin manager: `vim.pack` (built into Neovim 0.12). Versions are pinned in `dot.vim/nvim-pack-lock.json`; update with `:lua vim.pack.update()`
- Notable plugins: yankround, vim-surround, nerdcommenter, vim-prettier, vim-goimports

## Shell Features

### FZF Configuration
- Exact matching by default
- Uses ripgrep as default command
- Custom keybindings: Tab/Shift-Tab navigation, Ctrl-a select all
- Integrated with git operations, history search, and file navigation

### History
- Shared across all zsh sessions
- Size: 100,000 entries
- Deduplication enabled
- Ctrl-r for fzf-based history search

### Auto-completion
- zsh-completions via Homebrew
- GitHub Copilot CLI alias integration
- Case-insensitive matching
- Enhanced completion for make, git, etc.

## Platform-Specific Notes

### macOS (Apple Silicon)
- Homebrew prefix: `/opt/homebrew`
- Uses GNU coreutils/sed (prefer GNU versions over BSD)
- Includes reattach-to-user-namespace for tmux clipboard integration
- MySQL client installed via Homebrew

### Darwin-Specific Tmux Config
Additional config loaded from `~/.tmux.darwin.conf` when on macOS

## Editing Configuration Files

```bash
# Quick edit aliases
vimrc     # ~/.vimrc
zshrc     # ~/.zshrc
aliasrc   # ~/.aliasrc
cloudrc   # ~/.cloudrc
tmuxrc    # ~/.tmux.conf
sshrc     # ~/.ssh/config
zshlog    # ~/.zsh_history
```

## Important Considerations

1. **Local Overrides**: Always use `.local` files for machine-specific configurations (API keys, local paths, etc.)
2. **PATH Management**: asdf shims take priority over pnpm global packages.
   pnpm tools like the vercel CLI still resolve because asdf does not manage them
3. **Version Managers**: asdf only, and only for language runtimes. rbenv/anyenv were removed
4. **Shell Integration**: The VS Code shell integration is loaded automatically. Kiro CLI (formerly Amazon Q)
   is a standalone binary in `~/.local/bin` and no longer has pre/post blocks in the rc files
5. **Security**: Never commit `.local` files - they contain sensitive information

## Agent skills

### Issue tracker

Issues live in GitHub Issues (thanks2music/dotfiles), via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary (needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
