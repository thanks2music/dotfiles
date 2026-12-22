# iTerm2 の記録

iTerm2 について試したこと・起きたことと、そう決めた理由をまとめる。

- [プロファイル（Homework）の管理](#プロファイルhomeworkの管理): Dynamic Profile にした経緯と、変え方
- [シェル統合と Claude Code 連携](#シェル統合と-claude-code-連携): 2026-11-28 に試した記録

## プロファイル（Homework）の管理

iTerm2 のプロファイルは `iterm2/DynamicProfiles/homework.json` を正本とする Dynamic Profile で、名前は Homework（[ADR 0001](adr/0001-iterm2-profile-as-dynamic-profile.md)）。

- 一次資料: [Dynamic Profiles](https://iterm2.com/documentation-dynamic-profiles.html)
- 色やフォントは **JSON を直接直す**。保存すると、開いている iTerm2 がすぐに読み直す。設定画面で変えた値はファイルに反映されない（`Rewritable` を付けていないため。公式: "If you change its properties through the Settings UI those changes will not be reflected in the property list."）
- **JSON が決めるのは、JSON に書いたキーだけ**。書いていないキーは既定のプロファイル（Homework 自身）から引き継ぐ（公式: "Any attribute not specified will inherit its value from the default profile"）。iTerm2 は Dynamic Profile も plist（`New Bookmarks`）に保存するので、JSON に無いキーを設定画面で変えると、その値が引き継がれて残る（v3.7.10 の `iTermDynamicProfileManager.m` の `prototypeForDynamicProfile` と `profileByMergingProfile:intoProfile:`。実機では、JSON に無い `Description` と `Working Directory` が、作ったときの Default から引き継がれて plist に入っていた）。守りたいキーは JSON に書く。今の JSON には、元の Default のキーを全部書いてある
- `setup.sh` の `phase_iterm2` が、`~/Library/Application Support/iTerm2/DynamicProfiles` を**フォルダごと** `iterm2/DynamicProfiles/` への symlink にし、既定のプロファイルを Homework にする（`defaults write com.googlecode.iterm2 'Default Bookmark Guid'`）。どちらも iTerm2 が止まっているときだけ行い、起動中なら警告して SKIP する。理由は次のとおり
  - 起動中の iTerm2 は、消えた DynamicProfiles フォルダをすぐ作り直す。2026-12-22 に `rmdir` と `ln -s` の間に作り直され、symlink がフォルダの中にできて「動的プロファイルのエラー」が出た
  - iTerm2 は起動時に DynamicProfiles の symlink を解決して、その先のフォルダを監視する（v3.7.10 の `dynamicProfilesPath` と `pathsToWatch`）。起動中に張り替えても、再起動するまで読み込まない
  - 起動中のアプリの設定を `defaults` で変えると、アプリが気付かずに上書きすることがある（`man defaults`: "you shouldn't modify the defaults of a running application"）
- フォルダごとにした理由: ファイル単位の symlink だと、iTerm2 は symlink の先のファイルを開いて、そのファイル自体（vnode）を監視する（v3.7.10 の `NSFileManager+iTerm.m` の `monitorFile`）。別のファイルに書いてから置き換える保存をすると、1 回目は読み直すが、2 回目からは気付かなかった（2026-12-22 に実機で確かめた）。フォルダごとにすると、置き換える保存を 2 回続けても、その場で書き換える保存でも読み直された
- 元の DynamicProfiles フォルダは、`setup.sh` がその隣（`DynamicProfiles.backup.<日時>`）に退避する。中に別のプロファイルがあったら、iTerm2 は読まなくなるので、必要なら `iterm2/DynamicProfiles/` に移す。フォルダの中に退避すると、iTerm2 が退避したファイルも読み、GUID の重複のエラーになる
- **プロファイルは Homework の 1 つだけにしておく**。iTerm2 は、JSON が無くなったり（その JSON が無いブランチへの `git switch`）壊れたりすると、Homework を外す。既定のプロファイルが外れたときは一覧の先頭を既定にして plist に書き込み、JSON が戻っても既定は戻さない（v3.7.10 の `ProfileModel.m` の `removeBookmarkAtIndex:` と `setDefaultByGuid:`）。ただし、最後の 1 つのプロファイルは外さない（`ITAddressBookMgr.m` の `canRemoveProfile:fromModel:`: "Can't remove last profile"）。Homework だけなら、既定は変わらない
- 既定が別のプロファイルに変わってしまったら、設定画面の「その他のアクション > デフォルトに設定」で Homework に戻す（または iTerm2 を終了して `setup.sh` を再実行する）
- 背景画像は `~/Library/CloudStorage/Dropbox/...` と書いてある。窓を描くときに iTerm2 が `~` を展開する（v3.7.10 の `PTYSession.m` の `stringByExpandingTildeInPath`）。Dropbox の配置や選択同期は Mac ごとに違うことがある（`dot.zshrc` の `DIR_HOME` の注記）。画像が無い Mac でどう表示されるかは、まだ試していない
- 新しいプロファイルを作るときは、別の GUID（`uuidgen`）にする。通常のプロファイルと同じ GUID の Dynamic Profile は無視される（公式）
- 新しい Mac で、iTerm2 を一度も起動していない状態から既定のプロファイルが Homework になるかは、実機ではまだ試していない。ソースでは成り立つ。iTerm2 は起動時に plist の既定の GUID を覚えておき、Dynamic Profile を読み込んだ後にその GUID のプロファイルを既定に戻す（v3.7.10 の `ITAddressBookMgr.m`: "One of the dynamic profiles has the default guid."）。ならなかったら、iTerm2 を終了して `setup.sh` を再実行する

### 2026-12-22: 再起動したら、色・フォント・背景画像がすべて効かなくなった

Mac を再起動すると、iTerm2 の窓が白い背景になり、フォントも変わって、プロンプトのアイコンが「?」になった。

- **原因**: 2026-12-14 に iTerm2 を 3.7.10 に上げたとき、Web ブラウザ（Rich Tabs）の紹介画面での操作で、唯一のプロファイル Default の種類がブラウザ用になっていた（`Custom Command = Browser`。設定画面では「プロファイルタイプ: ウェブブラウザ」）。Time Machine で遡り、12-13 までは `No`（ログインシェル）、12-14 から `Browser` だったことを確かめた。同時に `Default Browser Profile Guid`（この Default を指す）、`TabViewType = 2`（タブバーを左）、アイコン（なし → アプリのアイコン）も変わっていた
- **気付かなかった理由**: 開いていた窓は前の状態のまま動いていたため（推測）。再起動で iTerm2 が設定を読み直して表に出た
- **直し方**: 設定画面でプロファイルタイプを「ターミナル」に戻し（コマンドはログインシェル）、**iTerm2 を再起動する**。戻しただけでは、開いている iTerm2 の新しい窓にも反映されなかった。タブバーとアイコンも設定画面で戻した。`Default Browser Profile Guid` は残した。指す先がブラウザ用でなければ iTerm2 は無視する（v3.7.10 の `ProfileModel.m` の `defaultBrowserProfile`）
- tmux のサーバーは launchd の子なので、iTerm2 を終了しても main セッションは残る
- 再発を防ぐため、プロファイルを Dynamic Profile に移した（上記）

## シェル統合と Claude Code 連携

2026-11-28 に、iTerm2 の 2 つの機能（シェル統合と、Claude Code 連携）を入れて試した。シェル統合は残し、Claude Code 連携は外した。この節は、何を試したかと、そう決めた理由をまとめる。

- 一次資料: [Shell Integration](https://iterm2.com/documentation-shell-integration.html) / [Claude Code Integration](https://iterm2.com/claude-code-integration.html)
- 前提: iTerm2 を開くと main セッション（tmux）に自動で入る（`dot.zshrc` の tmux の節、`bin/tmux-main`）。2 つ目以降の iTerm2 タブは tmux に入らない普通の zsh になる

### 結論

| 機能 | 判断 | 理由 |
|---|---|---|
| シェル統合 | **残す** | tmux の外のタブで効く。tmux の中では何もしないので害が無い |
| Claude Code 連携 | **外した** | 普通の tmux の中では Session Status も Workgroup も効かない。一方で hook は、どこで起動した Claude Code でも毎回走る |
| Python API | **OFF** | tmux の Claude には使い道が無く、ローカルのプログラムが iTerm2 を操作する入口が開くだけになる |

tmux での操作の方が使い慣れていて使いやすい。tmux で効かない機能は、深掘りしない。

### シェル統合

#### 入れた物

- `curl -L https://iterm2.com/shell_integration/v2/install_shell_integration_and_utilities.sh | bash` で入れた（iTerm2 > Install Shell Integration のダイアログから）
- 本体: `~/.iterm2_shell_integration.zsh`（dotfiles では管理しない）
- ユーティリティ: `~/.iterm2/` に `imgcat`・`it2copy` などのスクリプトが 16 本。iTerm.app に同梱の同じ物（`/Applications/iTerm.app/Contents/Resources/utilities/`）以外とは、名前がぶつからない
  - `it2` だけはダウンロードが HTTP 500 で失敗した。iTerm.app に同梱の物があるので困らない
- `dot.zshrc` の末尾に読み込みの 1 行（PR #33）。`test -e` で守っているので、本体が無い Mac では何もしない
  - インストーラーは `iterm2_shell_integration` の文字列で既存の行を探す。行そのものを書き換えると、再インストールの時に行が重複する

#### 試した結果

- **tmux の外のタブ**: プロンプトの左に青い三角のマークが出た。スクロールバーにも、マークの位置が横線で出る
- **tmux の中**: 効かない。公式の仕様どおり、既定で無効になっている。`ITERM_ENABLE_SHELL_INTEGRATION_WITH_TMUX=1` を読み込みより前に export すると有効になるが、効くのは `tmux -CC`（iTerm2 の tmux 統合）の時だけで、普通の tmux の画面では動かない（公式）
- tmux の中でインストールすると、インストールのダイアログが回り続けて閉じない。ファイルは入り終わっているので、キャンセルで閉じてよい。ダイアログは新しいシェルからシェル統合の信号を待っているが、tmux の中では信号が届かないためと思われる（推測）

### Claude Code 連携

#### 入れた物（外した後は残っていない）

- `~/.claude/settings.json` に、10 のイベント（SessionStart / SessionEnd / UserPromptSubmit / PreToolUse / PostToolUse / PermissionRequest / Notification / Stop / StopFailure / SubagentStop）の hook として `"~/.config/iterm2/it2" handle-agent-hook` が足された。既存の hook はすべて残っていた
- `~/.config/iterm2/it2` と `cc-status` は、iTerm.app の中のバイナリへの symlink。中に URL の文字列は無く、iTerm2 とはローカルのソケットでやりとりする。iTerm2 の外で動かしても exit 0 で終わり（約 0.25 秒）、Claude Code を止めない
- iTerm2 の設定に Workgroup と Session Status。Python API が ON になる

#### 試した結果

| 起動した場所 | Session Status（⌘⇧B のツールベルト） | Workgroup（チャット / 差分 / コードレビューのバー） |
|---|---|---|
| tmux の外のタブ | （ツールベルトを開いていなかったので未確認） | 自動で入った。承認待ちの間は、ウィンドウのタイトルが「…への書き込み」に変わった |
| main セッションの中（ペインを 4 つにして 2 つで `claude`） | **何も出ない**。新しく起動しても出ない | 入らない（変な分割もできない） |

iTerm2 からは tmux 全体が 1 つのセッションに見えるので、ペインごとの Claude を区別できないためと思われる。

#### 外した理由

- hook は `~/.claude/settings.json`（ユーザー全体の設定）に入るので、tmux・Zed・`claude -p` など、どこで起動した Claude Code でもイベントのたびに走る。tool を 1 回呼ぶと、前後で 2 回走る
- `~/.claude/settings.json` は avengers に吸い上げて管理している（`avengers/dot-claude/snapshot.sh`）。hook のパスはこの Mac の iTerm2 が作る symlink なので、連携を入れていない Mac では「コマンドが無い」エラーになる

#### 外し方

1. iTerm2 > **Uninstall Claude Code Integration**。`settings.json` の hook、Workgroup、プロファイルの Enter/Exit のトリガーが消える
2. 続けて「Python API を無効にしますか」と聞かれるので、**無効にする**
3. 確認: `grep -c handle-agent-hook ~/.claude/settings.json` が 0、avengers のスナップショットとの差分が無い、`defaults read com.googlecode.iterm2 EnableAPIServer` が 0

`~/.config/iterm2/` の `it2`・`cc-status` の symlink は外した後も残るが、どこからも呼ばれないので害は無い。入れ直す時は、iTerm2 のメニューから再設定できる。

### 見直す時

- main セッションを `tmux -CC` に移すなら、シェル統合と Session Status がペインごとに効く可能性がある（公式の記述と推測。試していない）
- iTerm2 の Claude Code 連携が普通の tmux に対応したら、もう一度試す
