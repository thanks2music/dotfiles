# iTerm2 のプロファイルは Dynamic Profile で管理し、設定画面からは変えない

ターミナルのプロファイル（Homework）は、`iterm2/DynamicProfiles/homework.json` を Dynamic Profile として読ませ、`Rewritable` は付けない。色やフォントは JSON を直接直し、JSON に書いたキーは設定画面で変えても iTerm2 の再起動で JSON の値に戻る。2026-12-14 に iTerm2 の紹介画面での操作でプロファイルがブラウザ用に書き換わり、12-22 の再起動まで気付かなかったので（`docs/iterm2.md`）、設定画面からの変更が残らないようにした。

## Considered Options

- **通常のプロファイルのまま、Time Machine に頼る**: 今回は Time Machine から変わった日と値を特定できた。ただし、変わったこと自体には気付けない
- **`Rewritable: true` にする**: 設定画面での変更が JSON に書き込まれ、git の差分で気付ける。ただし、今回のような変更も正本に入ってしまい、気付くかどうかは差分を見るかどうか次第になる
- **iTerm2 の設定フォルダ（Load settings from a custom folder）ごと管理する**: plist 全体に AI の設定や窓の位置なども入り、公開リポジトリには向かない

## Consequences

- JSON に書いていないキーは既定のプロファイルから引き継がれ、設定画面での変更が残る。守りたいキーは JSON に書く
- JSON は git の作業ツリーにあるので、ブランチの切り替えや書き損じで読めなくなることがある。iTerm2 は最後の 1 つのプロファイルを外さないので、プロファイルを Homework だけにしておく（`docs/iterm2.md`）
- 既定のプロファイル（`Default Bookmark Guid`）は Dynamic Profile のファイルに書けず、iTerm2 の plist に残る。`setup.sh` が iTerm2 の止まっているときに書き込む
- 名前を iTerm2 の初期状態の名前（Default）と変えたので、ファイルが読めずに iTerm2 が初期状態のプロファイルを作ったときは、`$ITERM_PROFILE` が `Default` になって分かる
