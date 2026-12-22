#!/bin/bash
#
# setup.sh — 新しい Mac に開発環境を構築する
#
#   使い方: git clone https://github.com/thanks2music/dotfiles.git ~/dotfiles
#           bash ~/dotfiles/setup.sh
#
#   NOTE: パイプ実行 (curl | bash) は推奨しない。実行前に中身を確認できず、
#         本スクリプト自身が clone するので clone 先行の方が厳密に優位。
#
# 設計:
#   - `set -e` は使わない。1 個の失敗が以降の phase を黙って切り捨てるのを防ぐため、
#     phase 単位で失敗を集約し最後に非ゼロ終了する。
#   - 各 phase 関数は 0=成功 / 2=手動ゲート(SKIP) / その他=失敗(FAIL) を返す。
#     `set -e` に頼れないので、関数内の失敗しうるコマンドは明示的に `|| return 1` する。
set -uo pipefail

readonly local_bin_dir="$HOME/bin"
readonly local_dotconfig_dir="$HOME/.config"
readonly dotfiles_dir="$HOME/dotfiles"
readonly dotfiles_repo="https://github.com/thanks2music/dotfiles.git"
readonly stamp="$(date +%Y%m%d%H%M%S)"

# 本スクリプトは bash なので dot.zshenv を読まない。brew bundle が `trusted: true` の信頼を書く trust.json の
# 置き場所（${XDG_CONFIG_HOME}/homebrew、未設定なら ~/.homebrew）を、シェルや launchd のジョブと揃える。
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$local_dotconfig_dir}"

declare -a FAILED=()
declare -a SKIPPED=()

function topic { printf '\033[1;36m==> %s\033[0m\n' "$*"; }
function ok    { printf '     ok    %s\n' "$*"; }
function info  { printf '     ..    %s\n' "$*"; }
function warn  { printf '\033[1;33m     warn  %s\033[0m\n' "$*"; }
function fail  { printf '\033[1;31m     FAIL  %s\033[0m\n' "$*"; }

# phase <label> <function>
function phase {
	local label="$1" fn="$2" rc=0
	topic "$label"
	"$fn" || rc=$?
	case "$rc" in
		0) ;;
		2) SKIPPED+=("$label") ;;
		*) FAILED+=("$label") ;;
	esac
	return 0
}

# link <src> <dest> — 既存の実体は退避してから symlink を張る。
#   `ln -sfn` は使わない。dest が「実ディレクトリ」の場合、BSD ln は -n/-h を
#   symlink にしか適用しないため dest の *中* に入れ子リンク (dest/basename) を作る。
#   実測: ~/.config/fish は実ディレクトリなので、再実行で ~/.config/fish/fish ができる。
function link {
	local src="$1" dest="$2"
	if [ -L "$dest" ]; then
		if [ "$(readlink "$dest")" = "$src" ]; then
			ok "$dest"
			return 0
		fi
		rm -- "$dest" || return 1
	elif [ -e "$dest" ]; then
		mv -- "$dest" "$dest.backup.$stamp" || return 1
		info "backup  $dest -> $(basename "$dest").backup.$stamp"
	fi
	ln -s -- "$src" "$dest" || return 1
	info "link    $dest"
}

# ---------------------------------------------------------------- phases

function phase_clone {
	if [ -d "$dotfiles_dir/.git" ]; then
		ok "dotfiles は既に clone 済み"
		return 0
	fi
	# --recursive は付けない。.gitmodules は削除済み（index に gitlink が無く無言の no-op だった）。
	git clone "$dotfiles_repo" "$dotfiles_dir" || return 1
	ok "clone 完了"
}

function phase_bin {
	mkdir -p "$local_bin_dir" || return 1
	local src rc=0
	while IFS= read -r src; do
		[ -n "$src" ] || continue
		link "$src" "$local_bin_dir/$(basename "$src")" || rc=1
	done < <(find "$dotfiles_dir/bin" -maxdepth 1 -mindepth 1 -type f)
	return $rc
}

function phase_config {
	mkdir -p "$local_dotconfig_dir" || return 1
	# NOTE: zed は下の phase_zed でファイル単位に扱う。
	#       ~/.config/zed には LMDB のランタイム DB があり、ディレクトリ単位で
	#       symlink すると git 作業ツリーに巻き込むため。
	local src rc=0
	while IFS= read -r src; do
		[ -n "$src" ] || continue
		case "$(basename "$src")" in zed) continue ;; esac
		link "$src" "$local_dotconfig_dir/$(basename "$src")" || rc=1
	done < <(find "$dotfiles_dir/config" -maxdepth 1 -mindepth 1)
	return $rc
}

function phase_dotfiles {
	local src dest name rc=0
	while IFS= read -r src; do
		[ -n "$src" ] || continue
		name="$(basename "$src")"
		case "$name" in *example*) continue ;; esac
		dest="$HOME/$(printf '%s' "$name" | sed -e 's/^dot\./\./')"
		link "$src" "$dest" || rc=1
	done < <(find "$dotfiles_dir" -maxdepth 1 -mindepth 1 -name 'dot.*')
	return $rc
}

function phase_examples {
	# *.example は「無ければコピー」。実体はマシン固有 or 秘密を含むため symlink にしない。
	local src dest name rc=0
	while IFS= read -r src; do
		[ -n "$src" ] || continue
		name="$(basename "$src")"
		dest="$HOME/$(printf '%s' "$name" | sed -e 's/^dot\./\./' -e 's/\.example$//')"
		if [ -e "$dest" ]; then
			ok "$dest (既存を保護)"
		else
			cp "$src" "$dest" || { rc=1; continue; }
			info "copy    $dest"
		fi
	done < <(find "$dotfiles_dir" -maxdepth 1 -mindepth 1 -type f -name 'dot.*.example')
	return $rc
}

function phase_vim {
	link "$dotfiles_dir/dot.vim" "$HOME/.config/nvim" || return 1
	link "$dotfiles_dir/dot.vimrc" "$HOME/.config/nvim/init.vim" || return 1
	# プラグインは nvim 組み込みの vim.pack が初回起動時に dot.vim/nvim-pack-lock.json の版で入れる
}

function phase_zed {
	mkdir -p "$HOME/.config/zed" || return 1
	link "$dotfiles_dir/config/zed/settings.json" "$HOME/.config/zed/settings.json" || return 1
	link "$dotfiles_dir/config/zed/keymap.json" "$HOME/.config/zed/keymap.json" || return 1
	# UI が書き換える値で差分が出ないようにする clean フィルタ（.gitattributes で割り当て済み）
	git -C "$dotfiles_dir" config filter.zed-agent-defaults.clean "tools/git-filter-zed-settings.sh" ||
		warn "git の clean フィルタを登録できなかった（Zed の設定は使える。差分にノイズが出るだけ）"
}

function phase_iterm2 {
	if [ "$(uname)" != "Darwin" ]; then
		info "macOS ではないため skip"
		return 0
	fi
	# iTerm2 のプロファイルは Dynamic Profile として iterm2/DynamicProfiles/ で管理する（docs/adr/0001）。
	# フォルダごと張る。ファイル単位の symlink だと、置き換え型の保存の 2 回目から iTerm2 が気付かない（docs/iterm2.md）。
	local src="$dotfiles_dir/iterm2/DynamicProfiles"
	local dest="$HOME/Library/Application Support/iTerm2/DynamicProfiles"
	local running=0
	pgrep -xq iTerm2 && running=1
	if [ "$running" = 1 ] && [ "$(readlink "$dest" 2> /dev/null)" != "$src" ]; then
		# 起動中の iTerm2 は、消えたフォルダをすぐ作り直す。張り替えても、再起動するまで読み込まない。
		warn "iTerm2 が起動中のため、$dest を張り替えていない。iTerm2 を終了して本スクリプトを再実行してください"
		return 2
	fi
	if [ -d "$dest" ] && [ ! -L "$dest" ] && [ -n "$(ls -A "$dest")" ]; then
		warn "$dest にあったファイルは退避先に移り、iTerm2 は読まなくなる。必要なら iterm2/DynamicProfiles/ に移す"
	fi
	mkdir -p "$(dirname "$dest")" || return 1
	link "$src" "$dest" || return 1

	# 既定のプロファイルは Dynamic Profile のファイルに書けず、iTerm2 の設定（plist）にしか持てない。
	local guid current domain=com.googlecode.iterm2
	guid="$(plutil -extract Profiles.0.Guid raw -o - "$src/homework.json")" || return 1
	current="$(defaults read "$domain" 'Default Bookmark Guid' 2> /dev/null || true)"
	if [ "$current" = "$guid" ]; then
		ok "既定のプロファイルは Homework"
		return 0
	fi
	# 起動中のアプリの設定を defaults で書き換えると、アプリが気付かずに上書きすることがある（man defaults）。
	if [ "$running" = 1 ]; then
		warn "iTerm2 が起動中のため、既定のプロファイルを設定していない"
		cat <<-EOS
		       iTerm2 の 設定 > プロファイル で Homework を選び、
		       「その他のアクション > デフォルトに設定」を行ってください（または iTerm2 を終了して本スクリプトを再実行）
		EOS
		return 2
	fi
	defaults write "$domain" 'Default Bookmark Guid' -string "$guid" || return 1
	info "既定のプロファイルを Homework にした"
}

function phase_homebrew {
	if [ "$(uname)" != "Darwin" ]; then
		info "macOS ではないため skip"
		return 0
	fi

	if command -v brew > /dev/null 2>&1; then
		ok "Homebrew は既に導入済み"
	else
		# IMPORTANT: installer は必ず一時ファイルへ落としてから実行する。
		#   `/bin/bash -c "$(curl -fsSL URL)"` の形は使わない。curl が 404 で失敗しても
		#   `-f` が本文を捨てて空文字を返し、bash が空スクリプトを exit 0 で実行するため、
		#   「何もインストールせず成功扱い」になる。しかも引数位置のコマンド置換なので
		#   `set -e` でも捕まらない（実測: macOS 26.5.1 で確認）。
		local installer
		installer="$(mktemp "${TMPDIR:-/tmp}/brew-install.XXXXXX")" || return 1
		if ! curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"; then
			rm -f "$installer"
			fail "Homebrew installer の取得に失敗（URL/ネットワークを確認）"
			return 1
		fi
		if [ ! -s "$installer" ]; then
			rm -f "$installer"
			fail "Homebrew installer が空だった"
			return 1
		fi
		info "Homebrew を導入する"
		NONINTERACTIVE=1 /bin/bash "$installer" || {
			rm -f "$installer"
			fail "Homebrew の導入に失敗"
			return 1
		}
		rm -f "$installer"
	fi

	# brew を「このプロセスの」PATH に載せる。~/.zprofile はここでは読まれないため、
	# 後続の phase_brew_bundle が brew を見つけられるようにするのに必須。
	local p
	for p in /opt/homebrew/bin/brew /usr/local/bin/brew; do
		if [ -x "$p" ]; then
			eval "$("$p" shellenv)"
			break
		fi
	done
	command -v brew > /dev/null 2>&1 || {
		fail "brew が PATH に載らなかった"
		return 1
	}
	ok "$(brew --version | head -1)"
}

function phase_brew_bundle {
	command -v brew > /dev/null 2>&1 || {
		warn "brew が無いため skip"
		return 2
	}
	local core="$dotfiles_dir/Brewfile"
	[ -f "$core" ] || {
		warn "Brewfile が無い"
		return 2
	}
	info "brew bundle install (core)"
	brew bundle install --file="$core" --no-upgrade || {
		fail "brew bundle が失敗（brew bundle check --file=$core で詳細確認）"
		return 1
	}
	ok "core パッケージ導入完了"

	# desktop 側は任意。重量級（Xcode / Adobe CC / iOS 実機ツール / メディア系）を含むため
	# 自動では入れない。持ち運び機には core だけで足りる。
	if [ -f "$dotfiles_dir/Brewfile.desktop" ]; then
		info "任意: brew bundle install --file=$dotfiles_dir/Brewfile.desktop"
	fi
	if [ -f "$dotfiles_dir/Brewfile.vscode" ]; then
		info "任意: brew bundle install --file=$dotfiles_dir/Brewfile.vscode  (VS Code 本体と拡張)"
	fi
	if [ -f "$dotfiles_dir/Brewfile.mas" ]; then
		info "任意: brew bundle install --file=$dotfiles_dir/Brewfile.mas  (App Store サインインが必要)"
	fi
}

function phase_brew_hold {
	# 保留パッケージ（リポジトリ直下の brew-hold）を brew pin し、アプリ自身の自動更新を止める。
	# 保留できるのは「今の版のまま止める」ことだけ。新しい Mac では brew bundle が最新版を入れているので、
	# ライセンスの範囲の版を手で入れ直すよう警告する。
	command -v brew > /dev/null 2>&1 || {
		warn "brew が無いため skip"
		return 2
	}
	local tool="$dotfiles_dir/tools/brew-hold.sh" kind name reason
	zsh "$tool" sync || {
		fail "保留パッケージの反映の一部が失敗（zsh $tool sync --dry-run で確認）"
		return 1
	}
	# bundle id が無い行は "-" なので、タブが続いて列がずれることはない。
	while IFS=$'\t' read -r kind name _ reason; do
		warn "保留 $kind $name（${reason:-理由なし}）: 新しい Mac では最新版が入っている。ライセンスの範囲の版を手で入れ直す"
	done < <(zsh "$tool" list 2> /dev/null)
	ok "保留パッケージを反映"
}

function phase_brewfile_global {
	# `brew bundle --global` は ~/.Brewfile を読む。repo の Brewfile への symlink にして
	# 「--global と --file= が別の内容を見る」状態を構造的になくす。
	link "$dotfiles_dir/Brewfile" "$HOME/.Brewfile"
}

function phase_launchd {
	if [ "$(uname)" != "Darwin" ]; then
		info "macOS ではないため skip"
		return 0
	fi
	# launchd/*.plist は __HOME__ を含むテンプレート。plist には絶対パスが必要なので、
	# symlink ではなく ~/Library/LaunchAgents に生成し、読み込み直す。
	local agents="$HOME/Library/LaunchAgents" uid src label dest key out rc=0
	uid="$(id -u)"
	mkdir -p "$agents" || return 1
	while IFS= read -r src; do
		[ -n "$src" ] || continue
		dest="$agents/$(basename "$src")"
		sed "s|__HOME__|$HOME|g" "$src" > "$dest.tmp" || { rc=1; continue; }
		# 既存の正常な plist を壊さないよう、置き換える前に検査する。
		if ! plutil -lint -s "$dest.tmp" || ! label="$(plutil -extract Label raw -o - "$dest.tmp")"; then
			fail "plist が不正: $src"
			rm -f "$dest.tmp"
			rc=1
			continue
		fi
		# launchd.plist(5) が「無ければ作る」としているのはログのファイルだけで、ディレクトリは先に作っておく。
		for key in StandardOutPath StandardErrorPath; do
			out="$(plutil -extract "$key" raw -o - "$dest.tmp" 2> /dev/null)" && { mkdir -p "$(dirname "$out")" || rc=1; }
		done
		# 内容が同じで読み込み済みなら何もしない。bootout は実行中のジョブ（brew upgrade の途中かもしれない）を止めるため。
		if cmp -s "$dest.tmp" "$dest" && launchctl print "gui/$uid/$label" > /dev/null 2>&1; then
			rm -f "$dest.tmp"
			ok "$label"
			continue
		fi
		mv "$dest.tmp" "$dest" || { rc=1; continue; }
		launchctl bootout "gui/$uid/$label" 2> /dev/null || true
		# bootout の直後は bootstrap が "Input/output error" で失敗することがあるので、1 回だけ待って再試行する。
		if launchctl bootstrap "gui/$uid" "$dest" 2> /dev/null ||
			{ sleep 2; launchctl bootstrap "gui/$uid" "$dest"; }; then
			info "load    $label"
		else
			fail "launchctl bootstrap に失敗: $label"
			rc=1
		fi
	done < <(find "$dotfiles_dir/launchd" -maxdepth 1 -name '*.plist')
	return $rc
}

function phase_avengers {
	local dir="${AVENGERS_DIR:-$HOME/work/dev/my-projects/avengers}"
	local ssh_url="git@github.com:thanks2music/avengers.git"
	local https_url="https://github.com/thanks2music/avengers.git"

	if [ -d "$dir/.git" ]; then
		ok "avengers は既に clone 済み"
	else
		mkdir -p "$(dirname "$dir")" || return 1
		# `ssh -T git@github.com` は認証成功でも exit 1 を返すので、終了コードでは判定できない。
		# メッセージで判定する。accept-new で新規 Mac のホスト鍵プロンプト待ちを防ぎ、
		# BatchMode でパスワード入力待ちも防ぐ（どちらも stdin を掴んで停止する経路）。
		#
		# IMPORTANT: パイプで grep に渡してはいけない。本スクリプトは set -o pipefail なので
		#   `ssh ... | grep -q ...` はパイプ全体が ssh の exit 1 を採用し、認証が成功していても
		#   常に false になる（実測で確認）。出力を変数に取ってから判定する。
		#   `|| true` は exit 1 で $ssh_msg の代入自体が失敗扱いになるのを防ぐため。
		local ssh_msg
		ssh_msg="$(ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 -o BatchMode=yes \
			-T git@github.com 2>&1 || true)"
		case "$ssh_msg" in
		*'successfully authenticated'*)
			info "SSH 認証 OK。clone する"
			git clone "$ssh_url" "$dir" || { fail "avengers の clone に失敗"; return 1; }
			;;
		*)
			if command -v gh > /dev/null 2>&1 && gh auth status > /dev/null 2>&1; then
				info "gh 認証を使って HTTPS で clone する"
				gh auth setup-git > /dev/null 2>&1 || true
				git clone "$https_url" "$dir" || { fail "avengers の clone に失敗"; return 1; }
			else
				warn "avengers (private) の認証がありません"
				cat <<-EOS
				       次のいずれかを行ってから本スクリプトを再実行してください:
				         a) ~/.ssh の秘密鍵を復元して chmod 600 する
				         b) gh auth login
				EOS
				return 2
			fi
			;;
		esac
	fi

	if [ ! -f "$dir/bootstrap.sh" ]; then
		warn "bootstrap.sh が無いため skip"
		return 2
	fi
	info "avengers/bootstrap.sh を実行（~/.claude を復元）"
	bash "$dir/bootstrap.sh" || { fail "bootstrap.sh が失敗"; return 1; }
}

# ---------------------------------------------------------------- main

phase 'Clone the repository'                 phase_clone
phase 'Setup bin directory'                  phase_bin
phase 'Setup .config directory'              phase_config
phase 'Setup dotfiles'                       phase_dotfiles
phase 'Setup dotfiles (.example)'            phase_examples
phase 'Setup Vim'                            phase_vim
phase 'Setup Zed settings'                   phase_zed
phase 'Setup iTerm2 profile'                 phase_iterm2
phase 'Setup Homebrew'                       phase_homebrew
phase 'Install packages (Brewfile)'          phase_brew_bundle
phase 'Hold packages (brew-hold)'            phase_brew_hold
phase 'Link ~/.Brewfile'                     phase_brewfile_global
phase 'Setup LaunchAgents'                   phase_launchd
phase 'Setup avengers (private AI config)'   phase_avengers

topic 'summary'
if [ ${#SKIPPED[@]} -gt 0 ]; then
	for x in "${SKIPPED[@]}"; do printf '\033[1;33m  SKIP  %s\033[0m\n' "$x"; done
fi
if [ ${#FAILED[@]} -gt 0 ]; then
	for x in "${FAILED[@]}"; do printf '\033[1;31m  FAIL  %s\033[0m\n' "$x"; done
fi

if [ ${#FAILED[@]} -eq 0 ] && [ ${#SKIPPED[@]} -eq 0 ]; then
	printf '\033[1;32m  すべて完了しました\033[0m\n'
	printf '  次: bash %s/tools/asdf.sh  (言語ランタイム。30〜60 分かかる)\n' "$dotfiles_dir"
	exit 0
fi

printf '\n  未完了の phase があります。上記を解消して本スクリプトを再実行してください。\n'
printf '  （本スクリプトは冪等です。完了済みの phase は ok と表示されます）\n'
exit 1
