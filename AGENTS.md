# AGENTS.md

このリポジトリで作業する AI コーディングエージェント向けの指示書。人間向けのセットアップ手順は [README.md](README.md) を参照。

## リポジトリの構造

macOS 用の個人 dotfiles。`dotfiles.zsh` が **リポジトリ → `$HOME`**（deploy）/ **`$HOME` → リポジトリ**（reverse）の同期を行う。リポジトリのファイル配置は基本的に `$HOME` 直下の配置をそのまま反映している（例: `.config/` → `~/.config/`、`.local/bin/xxx.sh` → `~/.local/bin/xxx.sh`）。

```bash
./dotfiles.zsh deploy -n   # dry-run で差分確認
./dotfiles.zsh deploy      # repo → $HOME
./dotfiles.zsh reverse -n  # $HOME → repo の dry-run
```

`dotfiles.zsh` 冒頭の `DOTFILES` 配列に列挙されたトップレベルのファイル/ディレクトリだけが同期対象になる。**新しいトップレベルの設定ディレクトリを追加したら、この配列にも追記すること。**

`dotfiles.zsh` には `rollback` モード(`./dotfiles.zsh rollback <relpath> [n]`)もある。指定ファイルを `git log --follow` 上で n コミット前(既定1)の内容に戻し、repo と `$HOME` 双方へ反映して commit する単一ファイル用の操作で、deploy/reverse の一括コピーとは別経路(`do_rollback` 関数)。

[.local/bin/dotfiles-autosync.zsh](.local/bin/dotfiles-autosync.zsh) は launchd 経由で `reverse`→`commit`→`push` を定期実行する準自動同期(詳細は README の[「dotfiles の自動同期とロールバック」](README.md#dotfiles-の自動同期とロールバック)参照)。commit/push は `DOTFILES` 配列の範囲に限定しているため、他の作業中ファイルを巻き込む心配はない。ただし **`install` サブコマンド(launchd への登録)は実行前に必ずユーザーへ確認すること** — 有効化するとユーザーの確認なしに GitHub へ自動 push する常駐設定になるため、標準的なアカウント/システム設定変更と同様、都度の明示的な許可が必要な操作として扱う。

macOS クリーンインストール直後のフルセットアップは `bootstrap.zsh` が担う。Homebrew 導入 → `brew bundle` → `dotfiles.zsh deploy` → private アーカイブの復号/`cd private && zsh dotfiles.zsh deploy` → Emacs ビルドを順に呼び出す薄いオーケストレーターで、独自の処理は最小限にする(現状は、aider の導入、仮想マシンで mas の項目を飛ばす処理、失敗の集計)。`private/dotfiles.zsh` は実行時のカレントディレクトリを基準にパスを解決するため、`private/` の外側から `zsh private/dotfiles.zsh ...` のように直接呼び出すと正しく動作しない(`bootstrap.zsh` 内でも `(cd -- "$PRIVATE_DIR" && zsh dotfiles.zsh deploy)` の形で呼んでいる)。セットアップ手順を変更する場合は個々の委譲先スクリプト(`.local/bin/init-setup.zsh` 等)を直すのが基本で、`bootstrap.zsh` 側は呼び出し順序・スキップフラグの調整に留める。`private.tar.xz.enc`/展開後の `private/` はリポジトリのディレクトリツリーの外(親ディレクトリ)に置く前提なので、パスをいじる際は `REPO_ROOT` 直下決め打ちにしないこと。

`reinstall/` は、macOS を入れ直してツールを確かめる手順書と確認スクリプトを置く。`$HOME` へは配置しないので、`DOTFILES` 配列には追記しない。

## `.gitignore` は「まず全部無視、必要な物だけ許可」方式

これがこのリポジトリで最も踏み外しやすい点。冒頭で

```
*
!*/
```

によって全ファイルを無視した上で、`!/path/to/file` のような否定パターンで個別に許可している。つまり **新しいファイルを追加しても、`.gitignore` に許可ルールを足さない限り `git add` できない**。

- ルート直下の設定ファイルは `!/foo` の形（先頭の `/` 必須。無いと `.config/emacs/README.md` のような同名ファイルにも誤爆する）。
- `.local/bin` はスクリプト拡張子ごとに許可（`!.local/bin/*.sh` など）。
- `.local/share` はデフォルトで丸ごと無視した上で、`.local/share/favorite-repos.json` のように **ファイル単位で個別に許可**している。ディレクトリパターン（`dir/`）で一度無視されたディレクトリは、後から `!dir/file` を書いても再度追跡対象にはできない（git の仕様）。許可したい場合は該当ディレクトリの無視パターンを `dir/*`（グロブ）にした上で個別ファイルを否定する。
- ファイル末尾付近の「明示的に除外」セクションは、allow-list を通り抜けてしまう可能性のあるパスへの二重ブロック（`.zsh_history` や機種固有バイナリなど）。

新規ファイルを追加したら、`git status --short` と `git check-ignore -v <path>` で意図通りに allow/deny されているか必ず確認する。

## `.local/bin/` のスクリプト規約

既存スクリプト（`hub-clone.sh`, `hub-repos.sh`, `clone-favorite-repos.sh` など）の作法に合わせる:

- shebang は `#!/usr/bin/env zsh`。zsh は関数内で `$0` が関数名に化ける（`FUNCTION_ARGZERO`）、`read -p` はプロンプト表示ではなくコプロセス読み込みを意味する、bash の `PIPESTATUS` 配列が無く `pipestatus`（小文字・1-indexed）を使う、といった bash との違いがあるので、bash から移植する際は要注意。
- **`echo "$var"` は使わない。** zsh の組み込み `echo` はデフォルトで `\n` 等のバックスラッシュエスケープを解釈してしまう（bash の `echo` は解釈しない）。JSON レスポンスや LLM の出力など、変数の中身に `\n`/`\"`/`\\` が含まれ得る場合、`echo "$var" | jq ...` や `echo "$var" | python3 -c 'json.load(...)'` のようにパーサへ渡すと、パース対象の文字列そのものが壊れて `Invalid control character` 等のエラーになる（実際に踏んだ不具合）。`printf '%s\n' "$var"` を使うか、可能なら変数を経由せずファイル/`jq`の引数に直接読ませる。
- 厳格モードはシェルに合わせる: zsh は `set -o errexit -o nounset -o pipefail`、bash は `set -euo pipefail`。意図的に外す場合（例: `cleanup_home.sh` と `defaults.zsh` は失敗しても続行する設計のため errexit なし、`makepass.sh` は SIGPIPE のため pipefail なし）は理由をコメントに書く。shebang は `#!/usr/bin/env zsh` / `#!/usr/bin/env bash`、拡張子は実際のシェルに合わせる（zsh は `.zsh`）。
- ヘルプ（`-h`）の終了コードは `sync2org-roam.sh` / `defaults.zsh` / `dotfiles-autosync.zsh` で 99（引数エラーは 1）。
- ファイル先頭に日本語コメントで用途・使い方・必須/任意環境変数を書く。
- `log_info()` / `log_error()` / `usage()` / `require_command()` のような小さなヘルパーを定義し、標準エラーへのログは `❌ [${SCRIPT_NAME}] ...` の形式。
- 引数パースは `case` ベース、`-h/--help` と `-n/--dry-run` を用意するものが多い。
- 新規スクリプトを追加したら実行権限を付与し（`chmod +x`）、`.gitignore` の `.local/bin/*.sh` 等の許可ルールに引っかかることを確認する。

## Emacs デーモン（launchd 常駐）

Emacs は launchd の LaunchAgent `~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist` で `~/.local/bin/emacs --fg-daemon` を常駐させている。plist は個人設定なのでこのリポジトリではなく、暗号化アーカイブ `private.tar.xz.enc` の `private/Library/LaunchAgents/com.ac1965.emacs-daemon.plist` で管理する（`private/dotfiles.zsh` の `HOME_FILES` に登録済み。この `dotfiles.zsh` の deploy 対象ではない）。復元は `bootstrap.zsh --with-private` か `cd private && zsh dotfiles.zsh deploy`。plist を変更したら `~/Library/LaunchAgents` を直接直すのではなく、private 側にも反映して再アーカイブする（`private-archive.zsh`）。リポジトリにあるのは切り替え用の `.local/bin/toggle-emacs-daemon.sh` だけ（plist が無いと「plist が見つかりません」と通知して終了する）。

deploy は plist を置くだけで launchd には登録しない。更新後は toggle を2回（停止→起動）実行する。クリーンインストール後は次回ログインで `RunAtLoad` により起動する。

macOS Ventura 以降は、LaunchAgent が新しく登録されると「アプリのバックグラウンドでのアクティビティ “emacs” はバックグラウンドで実行できます」という通知が出る。エラーではなく、常駐項目の登録を知らせるだけの通知。オン/オフは システム設定 → 一般 → ログイン項目と機能拡張 でも切り替えられる。

plist の要点:

- `RunAtLoad=true`: ログイン時に自動起動する。
- `KeepAlive` は `SuccessfulExit=false`: 異常終了のときだけ再起動する。ログは `~/.emacs.d/.var/log/emacs-daemon{,.err}.log`。

### 止め方・起動の仕方

- **切り替え（推奨）**: `~/.local/bin/toggle-emacs-daemon.sh`。稼働中なら停止、停止中なら起動し、結果を通知で知らせる。
  - 停止は `launchctl bootout gui/$(id -u) <plist>`、起動は `launchctl bootstrap gui/$(id -u) <plist>`。`bootout` はジョブ定義ごと launchd から外すので、`KeepAlive` による自動復帰は起きない。
  - 一時的な停止であり、次回ログイン時は `RunAtLoad` で再び起動する。
- **状態確認**: `launchctl print gui/$(id -u)/com.ac1965.emacs-daemon`
- **自動起動もやめる**: 先に `bootout` で止めてから、plist を削除せず `.disabled` に退避する（復元元は private のアーカイブ。private 側に反映済みか確認してから削除する）。

```sh
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist
mv ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist ~/Library/LaunchAgents/com.ac1965.emacs-daemon.plist.disabled
```

### 注意

- **`kill` や `launchctl kickstart/kill` で止めない**: SIGTERM 相当の停止は異常終了とみなされ、`KeepAlive` で即座に再起動される。
- 停止中は `emacsclient` がデーモンに接続できない。
- **ログ出力先 `~/.emacs.d/.var/log/` は launchd が作らない**: 無いとデーモンが起動せず、`launchctl print` で `state = not running` のままになったことがある（ディレクトリを `mkdir -p` で作ってから `launchctl kickstart gui/$(id -u)/com.ac1965.emacs-daemon` で起動できた）。クリーンインストール後や `.emacs.d/.var` を消した後は、先にディレクトリを作る。起動確認は `emacsclient -e t` が `t` を返すこと。
- エージェントは、ユーザーの指示なしにデーモンを止めたり plist を変更したりしない。

## `private/` ディレクトリと暗号化アーカイブ

個人情報は `private.tar.xz.enc`（AES-256-CBC, PBKDF2）として管理し、**このリポジトリには含めない**（`.gitignore` で除外済み・86MB 超のバイナリ）。`private/dotfiles.zsh` が同様の deploy/reverse を private アーカイブ展開先に対して行う。エージェントは `private/` 配下の復号済みファイルや `.gnupg` のようなランタイム鍵ディレクトリを **読む・コミットする対象にしない**。`.gnupg` は永続鍵とプロセス生存期間限定のランタイムファイル（`.#lk*`, `S.gpg-agent*`, `random_seed` 等）が混在しており、後者を巻き込むと stale lock で `gpg` がタイムアウトする既知の問題があるため特に注意（README.md 参照）。

## Zsh 環境

`~/.zshenv` で `ZDOTDIR=$HOME/.config/zsh` を設定しているため、`.zshrc` 等の Zsh 関連ファイルは `$HOME` 直下ではなく `.config/zsh/` 配下に置く。`.zshenv` だけは `ZDOTDIR` が定義される前に読まれる必要があるため例外的に `$HOME` 直下（リポジトリでは `/.zshenv`）に置かれている。

## ドキュメント

`.docs/`(長文の Org 解説)は private 扱いで、このリポジトリでは管理しない。`dotfiles.zsh` の `DOTFILES` 配列にも含めない。`.gitignore` の allow-list にも許可ルールを置かないので、`.docs/` 配下はコミットできない。`pdf2org.sh` / `md2org.sh` は `.docs/` があればそこへ、無ければカレントへ出力する。

## コミットメッセージ規約

`git log` から読み取れる規約:

- 日本語で記述する。
- `type(scope): 要約` の Conventional Commits 風（例: `feat(bin): ...`, `fix(zsh): ...`, `chore(gitignore): ...`, `docs: ...`）。scope はディレクトリ名や機能名（`bin`, `zsh`, `dotfiles`, `gitignore` など）。
- 本文（任意）は `- ` の箇条書きで変更点を列挙することが多い。

`.local/bin/gen-commit-msg.sh` は Claude Code（`claude -p --bare`）を使ってステージ済み diff からこの形式のメッセージを生成するツール（要 `claude` コマンド。既定はローカルの Magnitude 推論エンジンで diff は外部へ送信されない。`GEN_COMMIT_MSG_ALLOW_FALLBACK=1` を付け、かつ応答が 200 秒を超えた場合に限り、`--api`（それもタイムアウトしたら `--oauth`）の動きへ切り替わり Anthropic API へ送信される。`--api` / `--oauth` 指定時は diff が Anthropic API へ送信される。`--api` で `ANTHROPIC_API_KEY` が未設定なら `--oauth` の動きになる）。エージェントはこれを実行する必要はなく、同じ規約に沿って自分でメッセージを書けばよい。

## 変更後の確認

UI や設定変更を含むタスクでは、可能な範囲で実際に動作確認する:

- スクリプトは `-n/--dry-run` があれば先にそれで対象を確認してから本実行する。
- `dotfiles.zsh` の deploy/reverse を試すときは必ず `-n` を先に付ける（`$HOME` 上の実ファイルを上書き/削除しうるため）。
- `.gitignore` を変更したら、対象ファイルが `git add` できる/できないを実際に確認する。
