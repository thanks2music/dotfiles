# CLAUDE.md

このファイルは、Claude Code (claude.ai/code) がこのリポジトリで作業する際のガイダンスを提供します。

## リポジトリ概要

このリポジトリは、macOS (Apple Silicon) 用の個人dotfiles設定です。[shiwanoのdotfiles](https://github.com/shiwano/dotfiles)をベースにしています。シンボリックリンクを通じて、シェル設定、開発ツールのセットアップ、環境設定を管理します。

## インストール & セットアップ

### 初回セットアップ
```bash
# 新規インストール（clone してから実行する。curl をパイプで bash に渡さない）
git clone https://github.com/thanks2music/dotfiles.git ~/dotfiles
bash ~/dotfiles/setup.sh

# ローカルセットアップ（リポジトリが既に存在する場合）
cd ~/dotfiles
./setup.sh
```

セットアップスクリプトの処理内容：
1. リポジトリを`~/dotfiles`にクローン
2. `~/bin`の実行ファイルのシンボリックリンクを作成
3. `~/.config`ディレクトリの内容をリンク
4. すべての`dot.*`ファイルをホームディレクトリにシンボリックリンク（`.filename`として）
5. `dot.*.example`ファイルが存在しない場合はコピー
6. Neovim設定をセットアップ（プラグインは初回起動時に`vim.pack`が入れる）
7. Homebrewをインストール（macOSのみ）

### パッケージ管理
```bash
# core は setup.sh が自動導入する。残り 3 つは任意:
brew bundle install --file=~/dotfiles/Brewfile            # core（両方の Mac）
brew bundle install --file=~/dotfiles/Brewfile.desktop    # 重量級・据置専用
brew bundle install --file=~/dotfiles/Brewfile.vscode     # VS Code 本体と拡張
brew bundle install --file=~/dotfiles/Brewfile.mas        # Mac App Store のアプリ（先に App Store にサインイン）

# 手でまとめて更新する（Homebrew の formula と cask、App Store、pnpm のグローバル）
brew-up        # Zed ではなく iTerm2 から実行する。cask の更新で起動中のアプリ（Zed・Docker）が終了するため
brew-up -n     # --dry-run: brew update とプレビューだけを行い、何も変えない
```

`brew-up` は最初に、Homebrew・App Store・pnpm の更新するものを「今の版 → 新しい版」で一覧し（プレビュー）、
3 つそれぞれについて y/N で確かめてから更新する。

**自分で更新するアプリ**（`GLOSSARY.md` の Self-updating app。`auto_updates true` の cask。Chrome・Firefox など）は
アプリに任せる。`brew-up` と毎日の確認は `HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS=1` を付け、`brew outdated` と
`brew upgrade` の対象から外す（Homebrew 7 は既定で、アプリの版が古ければこれも上げる）。プレビューには名前だけを出す。
めったに起動しないアプリは、起動するまで古いままになる。

### 保留パッケージ（`brew-hold`）

**保留パッケージ**（`GLOSSARY.md` の Held package）は、`brew-up` でも毎日の確認でも更新しない。
例: 購入済みのライセンスが 26.x までの TablePlus。

- リポジトリ直下の `brew-hold` に `<formula|cask> <名前> [<bundle id>]  # 理由` と書く。
  理由はプレビューに出る。公開リポジトリなので、公開してよい範囲で書く
- `tools/brew-hold.sh sync` が Homebrew を一覧に合わせる（`brew-up` の最初と、`setup.sh` の `brew bundle` の後に実行される）。
  一覧にあるものを `brew pin` し、一覧に無いのに pin されているものを `brew unpin` する。bundle id があれば、
  アプリ自身の自動更新（Sparkle の `SUEnableAutomaticChecks` / `SUAutomaticallyUpdate`）も止める。
  読めない行が 1 行でもあれば警告し、その回は pin を外さない。一覧から消すと pin を外し、止めていたアプリの自動更新も戻す（`defaults delete`。保留とは別に手で止めていた場合も戻る）。
  一覧を変えたら `brew-up` を実行する（毎日の確認は一覧も読むので、pin する前でも保留のものは上げない）
- 保留できるのは今入っている版のまま止めることだけで、古い版は入れられない。新しい Mac では `brew bundle` が最新版を入れるので、
  ライセンスの範囲の版を手で入れ直す（`setup.sh` が警告する）

### 更新の確認（LaunchAgent）

`bin/brew-update-check` は `launchd/com.thanks2music.brew-update-check.plist` によって毎日 12:00 に実行される
（`setup.sh` の `phase_launchd` が `~/Library/LaunchAgents` に生成して読み込む）。

- 自動で更新するのは **formula だけ**で、電源につながっている時に限る。`terraform` はプロジェクトで版を固定しているので
  対象外（`EXCLUDE`）。`brew-up` では更新する。代わりに `brew pin` を使わないこと（pin すると `brew-up` でも更新されない。
  pin は保留パッケージ専用で、`brew-up` は `brew-hold` に無い pin を外す）
- それ以外（cask、`mas outdated`、`pnpm outdated -g`、asdf の同じ系列の新しい版）は通知だけ（自分で更新するアプリと
  保留パッケージは数えない）。通知先は macOS の通知センター、
  Todoist の「Private 🎧」のタスク 1 件（`~/.airc.local` に `TODOIST_API_TOKEN` が必要）、`.zshrc` が
  `~/.cache/brew-update-check/motd` から表示する 1 行
- ログ: `~/Library/Logs/brew-update-check/`。すぐ実行する:
  `launchctl kickstart gui/$(id -u)/com.thanks2music.brew-update-check`（`-k` は付けない。実行中のものを kill するため）

## ファイル構造と命名規則

- `dot.*` → `~/.*`にシンボリックリンク（例：`dot.zshrc` → `~/.zshrc`）
- `dot.*.example` → テンプレートファイル。存在しない場合は`~/.{filename}`にコピー
- `dot.*.local` → ローカル上書き設定（gitで追跡しない）
- `bin/` → `~/bin`にシンボリックリンクされる実行スクリプト
- `config/` → `~/.config`にシンボリックリンクされる設定ファイル
- `tools/` → 手で、または git から実行する補助スクリプト（`~/bin` にはリンクしない）
- `brew-hold` → `brew-up` と毎日の確認で更新しない保留パッケージの一覧（上記を参照）
- `iterm2/DynamicProfiles/` → ターミナルのプロファイル（Homework）を Dynamic Profile として置く。iTerm2 が止まっているときに、
  `setup.sh` が `~/Library/Application Support/iTerm2/DynamicProfiles` をこのフォルダへの symlink にし、Homework を既定の
  プロファイルにする。iTerm2 の設定画面での変更はファイルに保存されないので、JSON を直接直す
  （`docs/iterm2.md` と `docs/adr/0001-iterm2-profile-as-dynamic-profile.md`）
- `launchd/` → LaunchAgent のテンプレート（`__HOME__` を置き換える）。`setup.sh` が `~/Library/LaunchAgents` に
  生成して読み込む（plist には絶対パスが必要なので、symlink ではなく生成する）
- `.gitattributes` → `config/zed/settings.json` に git の clean フィルタを割り当てる
  （`tools/git-filter-zed-settings.sh`。何をするかと既定値の変え方はスクリプトの冒頭を参照）

### 設定の階層構造

シェル設定は複数の層に分割されています（読み込み順）：

**ZSH:**
1. `.zshenv` - zsh の**すべての**起動で読まれる（対話・非対話・スクリプト）。
   `.airc` → `.airc.local` を source するため、Claude Code の設定と API キーが
   MCP サーバーのような子プロセスにも届く。`XDG_CONFIG_HOME` もここで export する（Homebrew が
   `trust.json` をそこから読み、launchd のジョブにも要るため）。重い処理と出力は書かない。
2. `.zprofile` - ログインシェルのみ。`brew shellenv` の唯一の設置箇所。
3. `.zshrc` - 対話シェルのメイン設定
4. `.aliasrc` - 共有エイリアス
5. `.aliasrc.local` - ローカルエイリアス
6. `.cloudrc` - クラウド設定（AWS, GCP）
7. `.cloudrc.local` - ローカルのクラウド設定
8. `.zshrc.local` - ローカル上書き（**最後**に読まれるため上記すべてに勝つ）

補足: `.airc` / `.airc.local` は `.zshrc` から `.zshenv` へ移した。`.zshrc` は対話シェルしか
読まないため、そこに書いた値は新規の非対話 zsh（cron / `#!/bin/zsh` スクリプト /
`ssh host cmd`）に一切届かない。

**Bash:**
1. `.bash_profile` - ログインシェル設定
2. `.bashrc` - インタラクティブシェル設定

## 主要な開発ツール

### バージョンマネージャー
- **asdf** - 唯一のバージョンマネージャー。`dot.tool-versions` により
  言語ランタイム（Node.js / Ruby / Python / Java / Go / Bun / Rust）に限定する。
  `bash tools/asdf.sh` で plugin と pin されたバージョンを導入する。
- CLI ツール（kubectl / helm / jq / yq / direnv / terraform）は asdf ではなく Homebrew 側。
- rbenv / anyenv は削除した。asdf の shim の上に重なって解決順を変えるため。

### パッケージマネージャー
- **Homebrew** - macOSパッケージマネージャー（Apple Siliconでは`/opt/homebrew`）
- **pnpm** - Node.js パッケージマネージャー。PATH では asdf shims が先に来るため
  asdf 管理のランタイムが勝つ。pnpm のグローバルツール (vercel 等) は asdf が
  管理していないため引き続き参照できる。pnpm 本体も asdf では管理しない
  (`pnpm self-update` で更新し、プロジェクトごとの版は `packageManager` で固定する)。
  pnpm 11 以降、グローバルのコマンド (pnpm 本体を含む) は `$PNPM_HOME/bin` に入る。
  詳細は `docs/pnpm-upgrade-and-global-cli.md`
- **Composer** - PHPパッケージマネージャー

### シェル & ターミナル
- **zsh** - デフォルトシェル（Powerlevel10kテーマ）
- **tmux** - カスタムキーバインディング付きターミナルマルチプレクサ
- **neovim** - プライマリエディタ（`vi`、`vim`としてエイリアス設定）

## よく使うコマンド & ワークフロー

### Tmuxセッション
```bash
# 新規セッション作成
tn session-name

# セッションにアタッチ（存在しない場合は作成）
ta session-name

# アタッチまたは新規作成
tan

# セッションを終了
tk session-name

# セッション一覧
tls

# Tmuxキーバインディング（プレフィックス: Ctrl-t）
Ctrl-t , - 4分割
Ctrl-t . - AIツール付き4分割（Gemini + Claude）
Ctrl-t ; - 監視ツール付き4分割
Ctrl-t n - カレントディレクトリで新規ウィンドウ
Ctrl-t e - nvimで新規ウィンドウ
Ctrl-t v - 縦分割
Ctrl-t h - 横分割
```

### Gitワークフロー（fzf統合）
```bash
# インタラクティブなgitファイル操作
a              # ファイルを追加（fzf選択）
r              # ファイルを復元（fzf選択）
edit-git-file  # git管理ファイルを編集（fzf）
edit-git-changed-file  # 変更ファイルを編集（fzf）

# Gitエイリアス
g    # git
ga   # git add -A
gg   # git grep
s    # git status
st   # git status -s
d    # git diff
```

### LLM/AIツール
```bash
# Claude CLI
cl                    # claude
claude-cost           # Claude API使用量確認（bunx ccusage）
csid "keyword"        # ClaudeセッションIDを検索
claude-find "keyword" # タイムスタンプ付きでClaudeセッションを検索

# dotfilesには~/.aircと~/.airc.localにAI設定が含まれています
```

### クラウドプロバイダー管理
```bash
# AWS
aws-t2m       # thanks2musicプロファイルに切り替え
aws-t4v       # thanks4venプロファイルに切り替え
aws-tokyo     # AWS東京リージョン
aws-us        # AWS米国東部リージョン

# Google Cloud
gcloud-default      # デフォルト設定を有効化
gcloud-personal     # 個人設定を有効化
gcloud-thanks4ven   # 個人事業用設定を有効化
gcloud-company      # 仕事用設定を有効化
gcloud-current      # 現在のアクティブな設定を表示
```

### 開発ショートカット
```bash
# ナビゲーション
dotf        # cd ~/dotfiles
..          # cd ../
...         # cd ../../
....        # cd ../../../

# エディタ
o           # $EDITORで開く
vi/vim      # neovim（エイリアス）

# パッケージマネージャー
pn/pm       # pnpm

# ユーティリティ
cat         # bat（シンタックスハイライト付き）
reload      # シェル設定をリロード
```

### 検索 & ファイル操作
```bash
# FZFベースの関数
move-to-ghq-directory      # ghq管理リポジトリに移動
grep-git-files "pattern"   # ページャー付きripgrep

# ファイル圧縮/展開
compress file.txt          # tar.gzを作成
extract archive.tar.gz     # 自動検出して展開
```

## 環境変数

### 重要なパス
- `GOPATH`: `$HOME/code`
- `PNPM_HOME`: `$HOME/Library/pnpm`（PATH には `$PNPM_HOME/bin` を asdf shims より後ろに置くため asdf が優先）
- `BREW_PREFIX`: `/opt/homebrew`（Apple Silicon）
- `ANDROID_SDK_ROOT`: `$HOME/Library/Android/sdk`
- `JAVA_HOME`: Homebrew の OpenJDK から設定（Android Studio 分岐はマシン間で
  黙って差分が出るため削除した）

### PATH優先順位
1. `$BREW_PREFIX/opt/openjdk/bin`（JAVA_HOME）
2. `$HOME/.bun/bin`
3. `$HOME/.asdf/shims`（asdf 管理のランタイム。pnpm より優先される）
4. `$PNPM_HOME/bin`（pnpm 本体とグローバルパッケージ）
2. `$HOME/bin`
3. Homebrew bins
4. asdf shims（Node.js、Ruby、Pythonなど）
5. システムbins

## Vim/Neovim設定

- メイン設定：`dot.vimrc`（`~/.config/nvim/init.vim`にシンボリックリンク）
- プラグインマネージャー：`vim.pack`（Neovim 0.12 の組み込み）。版は`dot.vim/nvim-pack-lock.json`で固定し、`:lua vim.pack.update()`で更新する
- 主なプラグイン：yankround、vim-surround、nerdcommenter、vim-prettier、vim-goimports

## シェル機能

### FZF設定
- デフォルトで完全一致
- デフォルトコマンドとしてripgrepを使用
- カスタムキーバインディング：Tab/Shift-Tabナビゲーション、Ctrl-aで全選択
- git操作、履歴検索、ファイルナビゲーションと統合

### ヒストリ
- 全zshセッション間で共有
- サイズ：100,000エントリ
- 重複排除有効
- Ctrl-rでfzfベースの履歴検索

### 自動補完
- Homebrew経由のzsh-completions
- GitHub Copilot CLIエイリアス統合
- 大文字小文字を区別しないマッチング
- make、gitなどの強化された補完

## プラットフォーム固有の注意点

### macOS（Apple Silicon）
- Homebrewプレフィックス：`/opt/homebrew`
- GNU coreutils/sedを使用（BSD版よりGNU版を優先）
- tmuxクリップボード統合のためreattach-to-user-namespaceを含む
- MySQLクライアントはHomebrew経由でインストール

### Darwin固有のTmux設定
macOS上では`~/.tmux.darwin.conf`から追加設定が読み込まれます

## 設定ファイルの編集

```bash
# クイック編集エイリアス
vimrc     # ~/.vimrc
zshrc     # ~/.zshrc
aliasrc   # ~/.aliasrc
cloudrc   # ~/.cloudrc
tmuxrc    # ~/.tmux.conf
sshrc     # ~/.ssh/config
zshlog    # ~/.zsh_history
```

## 重要な考慮事項

1. **ローカル上書き**：マシン固有の設定（APIキー、ローカルパスなど）には常に`.local`ファイルを使用してください
2. **PATH 管理**：asdf shims が pnpm グローバルパッケージより優先されます。
   vercel CLI などの pnpm ツールは asdf が管理していないため引き続き解決されます
3. **バージョンマネージャー**：asdf のみ、かつ言語ランタイム専用です。rbenv/anyenv は削除しました
4. **シェル統合**：VS Code のシェル統合が自動的に読み込まれます。Kiro CLI（旧 Amazon Q）は `~/.local/bin` の単体バイナリになり、
   rc ファイルの pre/post ブロックは無くなりました
5. **セキュリティ**：`.local`ファイルは決してコミットしないでください - 機密情報が含まれています
