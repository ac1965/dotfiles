# AGENTS.md

このリポジトリで作業する AI コーディングエージェント向けの指示書です。人間向けのセットアップ手順は [README.md](README.md) を参照してください。

## リポジトリの構造

macOS 用の個人 dotfiles です。直すのはリポジトリ側のファイルで、`dotfiles.zsh` の deploy で `$HOME` へ反映します。`$HOME` → リポジトリの取り込み(reverse)は、必要なときに手で実行します。リポジトリのファイル配置は基本的に `$HOME` 直下の配置をそのまま反映しています（例: `.config/` → `~/.config/`、`.local/bin/xxx.sh` → `~/.local/bin/xxx.sh`）。

```bash
./dotfiles.zsh status      # repo と $HOME の違い（書き込みなし）
./dotfiles.zsh deploy -n   # dry-run
./dotfiles.zsh deploy      # repo → $HOME
./dotfiles.zsh reverse -n  # $HOME → repo の dry-run
./dotfiles.zsh prune -n    # repo から削除したファイルの削除の dry-run
./dotfiles.zsh list        # 管理ファイルの一覧
```

`rollback` は過去の版に戻して commit するので、指示がないときは `-n` を付けます（例: `./dotfiles.zsh rollback .zshenv 1 -n`）。

**自動で同期する仕組みは置きません。** 以前の `dotfiles-autosync.zsh`（launchd で reverse → commit → push）は廃止しました。定期実行や、双方向の同期を追加しないでください。

`dotfiles.zsh` 冒頭の `DOTFILES` 配列に列挙されたトップレベルのファイル/ディレクトリだけが配置の対象になります。**新しいトップレベルの設定ディレクトリを追加したら、この配列にも追記してください。**

`dotfiles.zsh` を変更するときの前提は次のとおりです。

- 上書き・削除の前に `~/.local/state/dotfiles/backup/` へ控えを残します。
- `git` の判定に失敗したら終了します（判定できないままコピーしません）。
- 知らないオプションはエラーにします。`--new` と `--force` は reverse だけで使えます。
- deploy は、未コミットの変更や未追跡の許可ファイルも配置し、`$HOME` 側のリンクは通常のファイルに置き換えます。
- prune は、今の `.gitignore` の許可ルールに合わないパスを削除しません。
- rollback はシンボリックリンク（`.Brewfile`）をリンクのまま戻し、リンク先には書き込みません。
- reverse は追跡中で許可リストに合うファイルだけを上書きします。`git add -f` した固定ファイル（`.local/bin/proj-archive`）は上書きしません。`$HOME` にだけある新しいファイルは `--new` を付けたときだけ取り込みます。
- 管理ファイルの一覧が必要なスクリプトは `dotfiles.zsh list` を使います（`reinstall/verify.zsh`）。dry-run の表示を解析しないでください。
- 変更したら `zsh tests/dotfiles_test.zsh` を実行します（一時フォルダの中の仮の repo と `$HOME` だけを使います）。

macOS クリーンインストール直後のフルセットアップは `bootstrap.zsh` が担います。Homebrew 導入 → `brew bundle` → `dotfiles.zsh deploy` → private アーカイブの復号/`cd private && zsh dotfiles.zsh deploy` → Emacs ビルド → 後回しにした項目の `brew bundle` を順に呼び出す薄いオーケストレーターで、独自の処理は最小限にします(現状は、`Brewfile.later` と mas の項目を後回しにする処理、aider の導入、仮想マシンで mas の項目を飛ばす処理、失敗の集計)。`private/dotfiles.zsh` はスクリプトのあるフォルダを基準にしますが、古いアーカイブの版は実行した場所を基準にするので、`bootstrap.zsh` は `(cd -- "$PRIVATE_DIR" && zsh dotfiles.zsh deploy)` の形で呼んでいます。セットアップ手順を変更する場合は個々の委譲先スクリプト(`.local/bin/init-setup.zsh` 等)を直すのが基本で、`bootstrap.zsh` 側は呼び出し順序・スキップフラグの調整にとどめます。`private.tar.xz.enc`/展開後の `private/` はリポジトリのディレクトリツリーの外(親ディレクトリ)に置く前提なので、パスをいじる際は `REPO_ROOT` 直下決め打ちにしないでください。

`reinstall/` は、macOS を入れ直してツールを確かめる手順書と確認スクリプトを置きます。`$HOME` へは配置しないので、`DOTFILES` 配列には追記しません。

## `.gitignore` は「まず全部無視、必要な物だけ許可」方式

これがこのリポジトリで最も踏み外しやすい点です。冒頭で

```
*
!*/
```

によって全ファイルを無視した上で、`!/path/to/file` のような否定パターンで個別に許可しています。つまり **新しいファイルを追加しても、`.gitignore` に許可ルールを足さない限り `git add` できません**。

- ルート直下の設定ファイルは `!/foo` の形にします（先頭の `/` 必須。無いと `.config/emacs/README.md` のような同名ファイルにも誤って当たります）。
- `.local/bin` はスクリプト拡張子ごとに許可（`!.local/bin/*.sh` など）しています。
- `.local/share` はデフォルトで丸ごと無視した上で、`.local/share/favorite-repos.json` のように **ファイル単位で個別に許可**しています。ディレクトリパターン（`dir/`）で一度無視されたディレクトリは、後から `!dir/file` を書いても再度追跡対象にはできません（git の仕様です）。許可したい場合は該当ディレクトリの無視パターンを `dir/*`（グロブ）にした上で個別ファイルを否定します。
- ファイル末尾付近の「明示的に除外」セクションは、allow-list を通り抜けてしまう可能性のあるパスへの二重ブロック（`.zsh_history` や機種固有バイナリなど）です。

新規ファイルを追加したら、`git status --short` と `git check-ignore -v <path>` で意図通りに allow/deny されているか必ず確認してください。

## `.local/bin/` のスクリプト規約

既存スクリプト（`hub-clone.sh`, `hub-repos.sh`, `clone-favorite-repos.sh` など）の作法に合わせます。

- shebang は `#!/usr/bin/env zsh` です。zsh は関数内で `$0` が関数名に化ける（`FUNCTION_ARGZERO`）、`read -p` はプロンプト表示ではなくコプロセス読み込みを意味する、bash の `PIPESTATUS` 配列が無く `pipestatus`（小文字・1-indexed）を使う、といった bash との違いがあるので、bash から移植する際は注意が必要です。
- **`echo "$var"` は使わないでください。** zsh の組み込み `echo` はデフォルトで `\n` 等のバックスラッシュエスケープを解釈してしまいます（bash の `echo` は解釈しません）。JSON レスポンスや LLM の出力など、変数の中身に `\n`/`\"`/`\\` が含まれ得る場合、`echo "$var" | jq ...` や `echo "$var" | python3 -c 'json.load(...)'` のようにパーサへ渡すと、パース対象の文字列そのものが壊れて `Invalid control character` 等のエラーになります（実際に踏んだ不具合です）。`printf '%s\n' "$var"` を使うか、可能なら変数を経由せずファイル/`jq`の引数に直接読ませます。
- 厳格モードはシェルに合わせます。 zsh は `set -o errexit -o nounset -o pipefail`、bash は `set -euo pipefail`。意図的に外す場合（例: `cleanup_home.sh` と `defaults.zsh` は失敗しても続行する設計のため errexit なし、`makepass.sh` は SIGPIPE のため pipefail なし）は理由をコメントに書きます。shebang は `#!/usr/bin/env zsh` / `#!/usr/bin/env bash`、拡張子は実際のシェルに合わせる（zsh は `.zsh`）。
- ヘルプ（`-h`）の終了コードは、`sync2org-roam.sh` / `defaults.zsh` / `star-sort.sh` / `pdf2org.sh` / `md2org.sh` / `git-bundle-create.zsh` / `private-archive.zsh` で 99 です（引数エラーは 1）。`dotfiles.zsh` と `bootstrap.zsh` は 0 です。
- ファイル先頭に日本語コメントで用途・使い方・必須/任意環境変数を書きます。
- `log_info()` / `log_error()` / `usage()` / `require_command()` のような小さなヘルパーを定義し、標準エラーへのログは `❌ [${SCRIPT_NAME}] ...` の形式にします。
- 引数パースは `case` ベース、`-h/--help` と `-n/--dry-run` を用意するものが多いです。
- 新規スクリプトを追加したら実行権限を付与し（`chmod +x`）、`.gitignore` の `.local/bin/*.sh` 等の許可ルールに引っかかることを確認します。

## Emacs デーモン（launchd 常駐）

Emacs は launchd の LaunchAgent `~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist` で `~/.local/bin/emacs --fg-daemon` を常駐させています。plist は個人設定なのでこのリポジトリではなく、暗号化アーカイブ `private.tar.xz.enc` の `private/Library/LaunchAgents/com.ac1965.emacs-daemon.plist` で管理します（`private/dotfiles.zsh` の `HOME_FILES` に登録済み。この `dotfiles.zsh` の deploy 対象ではありません）。復元は `bootstrap.zsh --with-private` か `cd private && zsh dotfiles.zsh deploy`。plist を変更したら `~/Library/LaunchAgents` を直接直すのではなく、private 側にも反映して再アーカイブします（`private-archive.zsh`）。リポジトリにあるのは切り替え用の `.local/bin/toggle-emacs-daemon.sh` だけです（plist が無いと「plist が見つかりません」と通知して終了します）。

deploy は plist を置くだけで launchd には登録しません。更新後は toggle を2回（停止→起動）実行します。クリーンインストール後は次回ログインで `RunAtLoad` により起動します。

macOS Ventura 以降は、LaunchAgent が新しく登録されると「アプリのバックグラウンドでのアクティビティ “emacs” はバックグラウンドで実行できます」という通知が出ます。エラーではなく、常駐項目の登録を知らせるだけの通知です。オン/オフは システム設定 → 一般 → ログイン項目と機能拡張 でも切り替えられます。

plist の要点は次のとおりです。

- `RunAtLoad=true`: ログイン時に自動起動します。
- `KeepAlive` は `SuccessfulExit=false`: 異常終了のときだけ再起動します。ログは `~/.emacs.d/.var/log/emacs-daemon{,.err}.log` です。

### 止め方・起動の仕方

- **切り替え（推奨）**: `~/.local/bin/toggle-emacs-daemon.sh`。稼働中なら停止、停止中なら起動し、結果を通知で知らせます。
  - 停止は `launchctl bootout gui/$(id -u) <plist>`、起動は `launchctl bootstrap gui/$(id -u) <plist>`。`bootout` はジョブ定義ごと launchd から外すので、`KeepAlive` による自動復帰は起きません。
  - 一時的な停止であり、次回ログイン時は `RunAtLoad` で再び起動します。
- **状態確認**: `launchctl print gui/$(id -u)/com.ac1965.emacs-daemon`
- **自動起動もやめる**: 先に `bootout` で止めてから、plist を削除せず `.disabled` に退避します（復元元は private のアーカイブ。private 側に反映済みか確認してから削除してください）。

```sh
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist
mv ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist.disabled
```

### 注意

- **`kill` や `launchctl kickstart/kill` で止めないでください**: SIGTERM 相当の停止は異常終了とみなされ、`KeepAlive` で即座に再起動されます。
- 停止中は `emacsclient` がデーモンに接続できません。
- **ログ出力先 `~/.emacs.d/.var/log/` は launchd が作りません**: ないとデーモンが起動せず、`launchctl print` で `state = not running` のままになったことがあります（ディレクトリを `mkdir -p` で作ってから `launchctl kickstart gui/$(id -u)/com.ac1965.emacs-daemon` で起動できました）。クリーンインストール後や `.emacs.d/.var` を消した後は、先にディレクトリを作ります。起動確認は `emacsclient -e t` が `t` を返すことで行います。
- エージェントは、ユーザーの指示なしにデーモンを止めたり plist を変更したりしないでください。

## `private/` ディレクトリと暗号化アーカイブ

個人情報は `private.tar.xz.enc`（AES-256-CBC, PBKDF2）として管理し、**このリポジトリには含めません**（`.gitignore` で除外済み・86MB 超のバイナリ）。`private/dotfiles.zsh` が同様の deploy/reverse を private アーカイブ展開先に対して行います。エージェントは `private/` 配下の復号済みファイルや `.gnupg` のようなランタイム鍵ディレクトリを **読む・コミットする対象にしないでください**。`.gnupg` は永続鍵とプロセス生存期間限定のランタイムファイル（`.#lk*`, `S.gpg-agent*`, `random_seed` 等）が混在しており、後者を巻き込むと stale lock で `gpg` がタイムアウトする既知の問題があるため特に注意してください（README.md 参照）。

## Zsh 環境

`~/.zshenv` で `ZDOTDIR=$HOME/.config/zsh` を設定しているため、`.zshrc` 等の Zsh 関連ファイルは `$HOME` 直下ではなく `.config/zsh/` 配下に置きます。`.zshenv` だけは `ZDOTDIR` が定義される前に読まれる必要があるため例外的に `$HOME` 直下（リポジトリでは `/.zshenv`）に置かれています。

## ドキュメント

`.docs/`(長文の Org 解説)は private 扱いで、このリポジトリでは管理しません。`dotfiles.zsh` の `DOTFILES` 配列にも含めません。`.gitignore` の allow-list にも許可ルールを置かないので、`.docs/` 配下はコミットできません。`pdf2org.sh` / `md2org.sh` は `.docs/` があればそこへ、無ければカレントへ出力します。

## コミットメッセージ規約

`git log` から読み取れる規約は次のとおりです。

- 日本語で記述します。
- `type(scope): 要約` の Conventional Commits 風（例: `feat(bin): ...`, `fix(zsh): ...`, `chore(gitignore): ...`, `docs: ...`）。scope はディレクトリ名や機能名（`bin`, `zsh`, `dotfiles`, `gitignore` など）。
- 本文（任意）は `- ` の箇条書きで変更点を列挙することが多いです。

`.local/bin/gen-commit-msg.sh` は Claude Code（`claude -p --bare`）を使ってステージ済み diff からこの形式のメッセージを生成するツールです（要 `claude` コマンド。既定はローカルの Magnitude 推論エンジンで diff は外部へ送信されません。`GEN_COMMIT_MSG_ALLOW_FALLBACK=1` を付け、かつ応答が 200 秒を超えた場合に限り、`--api`（それもタイムアウトしたら `--oauth`）の動きへ切り替わり Anthropic API へ送信されます。`--api` / `--oauth` 指定時は diff が Anthropic API へ送信されます。`--api` で `ANTHROPIC_API_KEY` が未設定なら `--oauth` の動きになります）。エージェントはこれを実行する必要はなく、同じ規約に沿って自分でメッセージを書いてください。

## 変更後の確認

UI や設定変更を含むタスクでは、可能な範囲で実際に動作確認します。

- スクリプトは `-n/--dry-run` があれば先にそれで対象を確認してから本実行します。
- `dotfiles.zsh` の deploy/reverse を試すときは必ず `-n` を先に付けます（`$HOME` 上の実ファイルを上書き/削除しうるためです）。
- `.gitignore` を変更したら、対象ファイルが `git add` できる/できないを実際に確認します。
