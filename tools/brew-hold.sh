#!/bin/zsh
#
# brew-hold.sh — 保留パッケージ（リポジトリ直下の brew-hold）を、Homebrew の pin とアプリの設定に反映する
#
#   使い方:
#     zsh tools/brew-hold.sh list              # 一覧を「種類<TAB>名前<TAB>bundle id（無ければ -）<TAB>理由」で出す
#     zsh tools/brew-hold.sh sync [--dry-run]  # 一覧に合わせて brew pin / unpin し、アプリ自身の自動更新を止める
#
#   brew-up（最初）と setup.sh（brew bundle の後）が呼ぶ。一覧が正で、両方向に合わせる:
#     - 一覧にあるもの: brew pin する。bundle id があれば Sparkle の自動確認と自動インストールを止める
#     - 一覧に無いのに pin されているもの: brew unpin する
#   --dry-run は何も変えず、変える予定のものを表示する。何も変える必要が無ければ何も表示しない。
#   一覧の書式の誤りと、入っていないパッケージは、警告して飛ばす（残りは続ける）。ただし読めない行が 1 行でもある回は
#   pin を外さない（書き間違えた保留が「一覧に無い pin」として外れないように）。その回は非 0 で終わる。
#
#   Sparkle は、アプリの設定（自動確認・自動ダウンロード）を NSUserDefaults に保存する
#   （https://sparkle-project.org/documentation/preferences-ui/ の "backed by NSUserDefaults"）。キーは Info.plist の既定値と
#   同じ SUEnableAutomaticChecks / SUAutomaticallyUpdate（https://sparkle-project.org/documentation/customization/）。
#   Info.plist に SUDefaultsDomain があるアプリは別のドメインに保存するので、bundle id では止まらない。
#   一覧から外しても、止めたアプリの自動更新は戻さない（戻すなら defaults delete <bundle id> <キー>）。
#
#   テスト用: BREW_HOLD_FILE に別の一覧のパスを渡せる。
set -u
setopt pipefail extendedglob

readonly HOLD_FILE="${BREW_HOLD_FILE:-${0:A:h:h}/brew-hold}"
readonly -a SPARKLE_KEYS=(SUEnableAutomaticChecks SUAutomaticallyUpdate)

usage() { print -u2 'usage: brew-hold.sh list | sync [--dry-run]'; exit 2; }

# 読めない行があれば、読めた行を出したうえで 3 を返す。
list() {
	local raw line reason n=0 bad=0
	local -a f
	[[ -r $HOLD_FILE ]] || { print -u2 "⚠️  保留パッケージの一覧が読めません: $HOLD_FILE"; return 1; }
	while IFS= read -r raw || [[ -n $raw ]]; do
		(( n++ ))
		line=${raw%%\#*}
		reason=''
		[[ $raw == *\#* ]] && reason=${${raw#*\#}##[[:space:]]#}
		f=(${=line})
		(( $#f )) || continue
		if [[ $f[1] != (formula|cask) ]] || (( $#f < 2 || $#f > 3 )); then
			print -u2 "⚠️  brew-hold の $n 行目を読めないので飛ばします: $raw"
			bad=1
			continue
		fi
		print -r -- "$f[1]"$'\t'"$f[2]"$'\t'"${f[3]:--}"$'\t'"${reason%%[[:space:]]#}"
	done < "$HOLD_FILE"
	(( bad )) && return 3
	return 0
}

sync() {
	local dry=0 errors=0 unreadable=0 e kind name bid reason key
	local -a entries inst_f inst_c pin_f pin_c held inst pins keys stale   # stale は「種類:名前」
	[[ ${1:-} == --dry-run ]] && dry=1

	entries=(${(f)"$(list)"})
	case $? in
		0) ;;
		3) unreadable=1 ;;
		*) return 1 ;;
	esac
	export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1
	inst_f=(${(f)"$(brew list --formula -1)"}) || return 1
	inst_c=(${(f)"$(brew list --cask -1)"}) || return 1
	pin_f=(${(f)"$(brew list --pinned --formula)"}) || return 1
	pin_c=(${(f)"$(brew list --pinned --cask)"}) || return 1

	for e in "${entries[@]}"; do
		IFS=$'\t' read -r kind name bid reason <<< "$e"
		held+=("$name")
		if [[ $kind == cask ]]; then
			inst=("${inst_c[@]}") pins=("${pin_c[@]}")
		else
			inst=("${inst_f[@]}") pins=("${pin_f[@]}")
		fi
		if (( ! ${inst[(Ie)$name]} )); then
			print "⚠️  保留の $kind $name は入っていないので飛ばします（未インストールか、名前の誤り）"
			continue
		fi

		if (( ! ${pins[(Ie)$name]} )); then
			if (( dry )); then
				print "pin する予定: $name（保留）"
			elif brew pin "--$kind" "$name"; then
				print "pin しました: $name（保留）"
			else
				print "⚠️  brew pin --$kind $name に失敗しました"
				(( errors++ ))
			fi
		fi

		[[ $bid == - ]] || set_updater "$bid" off || (( errors++ ))
	done

	# 一覧に無いのに pin されているもの。一覧が正なので外す。種類を書き間違えた保留を外さないよう、名前だけで照らす。
	for name in "${pin_f[@]}"; do (( ${held[(Ie)$name]} )) || stale+=("formula:$name"); done
	for name in "${pin_c[@]}"; do (( ${held[(Ie)$name]} )) || stale+=("cask:$name"); done
	if (( unreadable && $#stale )); then
		print "⚠️  brew-hold に読めない行があるので、pin は外しません（一覧に無い pin: ${(j:, :)stale[@]#*:}）"
		stale=()
	fi
	for e in "${stale[@]}"; do
		kind=${e%%:*} name=${e#*:}
		if (( dry )); then
			print "pin を外す予定: $name（brew-hold に無いため）"
		elif brew unpin "--$kind" "$name"; then
			print "pin を外しました: $name（brew-hold に無いため）"
		else
			print "⚠️  brew unpin --$kind $name に失敗しました"
			(( errors++ ))
			continue
		fi
		[[ $kind == cask ]] && { restore_updater "$name" || (( errors++ )); }
	done

	(( errors == 0 && ! unreadable ))
}

# set_updater <bundle id> <off|on>: アプリ自身の自動更新（Sparkle）を止める（false を書く）か、戻す（キーを消して
# アプリの既定に戻す）。すでにその状態のキーには触れない。--dry-run（sync の dry）では予定だけを出す。
set_updater() {
	local bid=$1 mode=$2 key plan done
	local -a keys
	for key in "${SPARKLE_KEYS[@]}"; do
		if [[ $mode == off ]]; then
			[[ "$(defaults read "$bid" "$key" 2> /dev/null)" == 0 ]] || keys+=("$key")
		else
			[[ "$(defaults read "$bid" "$key" 2> /dev/null)" == 0 ]] && keys+=("$key")
		fi
	done
	(( $#keys )) || return 0
	if [[ $mode == off ]]; then plan=止める done=止めました; else plan=戻す done=戻しました; fi
	if (( dry )); then
		print "アプリの自動更新を${plan}予定: $bid（${(j:, :)keys}）"
		return 0
	fi
	for key in "${keys[@]}"; do
		if [[ $mode == off ]]; then
			defaults write "$bid" "$key" -bool false
		else
			defaults delete "$bid" "$key"
		fi || {
			print "⚠️  defaults で $bid の $key を変えられませんでした"
			# 戻す側は、pin を外した後なので次の sync では対象にならない。手で戻す方法を出す。
			[[ $mode == on ]] && print "   手で戻す: ${(j: && :)${(@)keys/#/defaults delete $bid }}"
			return 1
		}
	done
	print "アプリの自動更新を${done}: $bid（${(j:, :)keys}）"
}

# restore_updater <cask>: 保留をやめた cask のアプリで、止めていた自動更新を戻す。
# キーが 0 なら保留中に止めたものとみなす（保留とは別に手で止めていた場合も戻る）。
# 一覧から消えた行の bundle id は分からないので、cask の .app（target があればその名前）から調べる。
# 自分で更新するアプリは brew-up でも上げないので（HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS）、戻さないと誰も更新しない。
restore_updater() {
	local app dir bid
	app="$(brew info --cask --json=v2 "$1" 2> /dev/null |
		jq -r '[.casks[0].artifacts[]? | .app? // empty | (.[1]?.target? // .[0]) | strings][0] // empty')"
	[[ -n $app ]] || return 0
	for dir in /Applications ~/Applications; do
		bid="$(defaults read "$dir/${app:t}/Contents/Info" CFBundleIdentifier 2> /dev/null)" && break
	done
	if [[ -z $bid ]]; then
		print "⚠️  $1 の $app が /Applications にも ~/Applications にも無いので、自動更新は戻していません"
		return 0
	fi
	set_updater "$bid" on
}

case "${1:-}" in
	list) (( $# == 1 )) || usage; list ;;
	sync) (( $# == 1 )) || [[ $# == 2 && $2 == --dry-run ]] || usage; sync "${@:2}" ;;
	*) usage ;;
esac
