# dotfiles

The shell, terminal and editor environment for the owner's Macs, kept reproducible through symlinks and setup scripts.

## Language

### Terminal workspace

**Main session**:
The one long-lived tmux session named `main`, holding the windows the owner works in every day. iTerm2 attaches to it on launch, and it is built from scratch only when it does not exist.
_Avoid_: workspace, session 0 / 1 / 2

**Window**:
A tmux window inside the main session, shown in the tmux status bar as `<index>:<name>` (for example `1:web`). The owner calls these "tabs"; they are not iTerm2 tabs.
_Avoid_: tab (when the tmux window is meant)

**Pane**:
One split region of a window, opened in a project directory.
_Avoid_: split, screen

**Pane label**:
The name shown on the top edge of a pane, telling the owner what work that pane is for, so that a pane running a Claude Code session can be recognised without reading back through its history. The owner can give a pane its own label, which always wins. Without one, the Claude Code session in the pane names the work itself when it starts a task or moves to another one; that automatic label is cleared when a session starts afresh or ends. Failing both, the topic Claude Code reports is shown, and in a plain shell pane, the directory and the running command. A label lives only as long as its pane.
_Avoid_: pane title (Claude Code keeps overwriting that value), pane name

**Pane border**:
The line drawn between panes, which tells the owner where one pane ends and the next begins. The top edge of each pane carries its Pane label, so when a window is split into an upper and a lower pane, the lower pane's top edge is the only thing separating them. The border of the pane the owner is in stands out by its colour. It is not one of the horizontal rules Claude Code draws inside its own screen, and must be told apart from them at a glance.
_Avoid_: separator, divider, split line

**Side panel**:
A region that Claude Code opens at the right of its own screen, inside a single pane, to show the diff of the session's changes or a file whose path was clicked in the conversation. It takes width from the conversation but is not a pane: tmux knows nothing about it, and it is closed from Claude Code (its "← back" or ✕, or `Ctrl+x d`, a key the owner added to Claude Code's own key bindings).
_Avoid_: pane (for this region), sidebar, split

**Claude Code session**:
One conversation with Claude Code, running in a pane. It has an ID of its own and can be reopened later with its history, in the same pane or another one; `/clear` starts a new one in the same pane. Several can run in the same project directory at once, one per pane.
_Avoid_: session (alone: the main session is a tmux session), conversation (when the ID matters)

**Snapshot**:
A record of the main session's windows and panes, and of which Claude Code session each pane was running, taken so that the owner can reopen them all in their panes after restarting the Mac. The owner takes one before a planned restart; one is also taken regularly on its own, for a restart nobody planned. Reopening uses the newest snapshot taken before tmux last started.
_Avoid_: backup, resurrect (that is a tmux plugin this does not use), session list

**Terminal profile**:
The iTerm2 settings that decide how a terminal window looks (colours, font, background image), named Homework and kept in this repository. It is not a browser profile, which opens a web page in the window instead of a shell.
_Avoid_: Default (the name iTerm2 gives its own built-in profile), theme, profile (alone)

### Keyboard

**Hyper**:
Holding Tab, which acts as ⌘+ctrl+⌥+⇧ pressed together so that "Hyper + key" never clashes with an app's own shortcut. Tapped alone, Tab is still Tab.
_Avoid_: Hyper key (for the Tab key itself), meh

**Hyper + Shift**:
Hyper with the physical left Shift added, used for the reverse direction of a Hyper action (for example page up instead of page down). The right Shift does not count.
_Avoid_: Shift+Hyper

### Package updates

**Daily update check**:
The check that runs once a day, upgrades command-line packages on its own while the Mac is on mains power, and only reports everything else (apps, App Store apps, global Node tools) to the owner.
_Avoid_: auto update (apps also update themselves, which is a different thing)

**Manual update**:
The update the owner starts by hand after the daily check reports something. It first shows a preview of everything it would upgrade, from which version to which, then asks before each part.
_Avoid_: brew-up (that is the command, not the activity)

**Held package**:
A package the owner keeps at the version installed on purpose, usually because a paid licence covers only versions up to a certain one (TablePlus, for example). Neither the manual update nor the daily check upgrades it, the app's own updater is switched off, and the daily check does not count it as waiting. A package that is only left out of the daily check, so that it moves together with projects (terraform), is not held: the manual update still upgrades it.
_Avoid_: pinned package (pinning is how Homebrew is told; holding is the owner's intent, and it also covers the app's own updater), excluded package, frozen

**Self-updating app**:
An app that updates itself (browsers such as Chrome and Firefox, for example). The manual update and the daily check leave it to the app and do not count it as waiting; the preview only lists its name. Unlike a held package, it does move to new versions: the app does it, not the manual update.
_Avoid_: auto-updating cask (that is Homebrew's flag for it), held package
