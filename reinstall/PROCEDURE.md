# クリーンインストールによるツール確認の手順

macOS を入れ直して、このリポジトリのツールが使えることを確かめる手順です。実機で通して実行したことは、まだありません。

## 0. 予行演習(推奨)

先に [UTM](https://docs.getutm.app/guest-support/macos/) の macOS 仮想マシンで、手順 4 から 7 を通します。実機を消去する前に失敗を見つけられます。UTM は無料です。仮想マシンでの通し実行は、まだ終わっていません。

### 仮想マシンを作る(実機)

1. UTM を入れます。

```bash
brew install --cask utm
```

2. 共有用のフォルダを作り、`private.tar.xz.enc` だけをコピーします。ホームフォルダは共有しません。

```bash
mkdir -p ~/utm-share && cp -p ~/Projects/private.tar.xz.enc ~/utm-share/
```

3. UTM の「+」から「Virtualization」→「macOS 12+」を選びます。IPSW は指定しなければ、対応する最新版が自動でダウンロードされます。
4. ディスクは 128GB を目安にします。APFS では使った分だけ実機の容量を使うので、実機の空き容量に注意します。
5. 仮想マシンの詳細画面の下部、または設定の「Sharing」で、共有ディレクトリに `~/utm-share` を追加します。
6. 起動して初期設定を進めます。移行アシスタントは使いません。

### 共有ディレクトリで渡す(仮想マシン内)

macOS の共有ディレクトリは、[実機と仮想マシンの両方が macOS 13 以降](https://docs.getutm.app/guest-support/sharing/directory/)である必要があります。macOS 27.3.1 では、起動すると `/Volumes/My Shared Files/utm-share` に自動で取り込まれました。`mount_virtiofs` は実行しません。

```bash
mkdir -p ~/Projects && cp -p "/Volumes/My Shared Files/utm-share/private.tar.xz.enc" ~/Projects/
```

コピーしたら、UTM の設定で共有ディレクトリを外し、実機の `~/utm-share` を削除します。UTM の文書には読み取り専用の設定が見当たらないので、共有は必要な間だけにします。

### 仮想マシン用のスクリプト

`reinstall/vm/` のスクリプトは、予行演習の手順 4 から 7 を仮想マシン内で実行するためのものです。仮想マシン以外では中止します。実機で、共有ディレクトリにコピーします。

```bash
cp -p ~/Projects/dotfiles/reinstall/vm/*.command ~/utm-share/
```

仮想マシンの Finder で共有ディレクトリを開き、順にダブルクリックします。

| スクリプト | 内容 | 手で入力するもの |
|---|---|---|
| `step4.command` | dotfiles を clone して、手順 4 を実行する | 管理者パスワード |
| `step5.command` | 手順 5(private の復元と Emacs のビルド) | private アーカイブのパスフレーズ、管理者パスワード |
| `step6.command` | 手順 6(`.emacs.d` の clone)。終わったらログインし直す | SSH 鍵のパスフレーズ |
| `step7.command` | 手順 7(`verify.zsh --crypto`) | なし |
| `diag.command` | うまくいかないときに、状態を調べる | SSH 鍵のパスフレーズ |

結果のログは、共有ディレクトリに書き出されます。`step4.command` は、共有ディレクトリに置いた `private.tar.xz.enc` を使います。

### 実機と違う点

- 手順 4 の「`private.tar.xz.enc` を `~/Projects` に置く」は、上の共有ディレクトリで行います。
- 仮想マシンでは App Store へのサインインが失敗することがあります。`mas` の項目の失敗は想定内です。
- 仮想マシンには SSH 鍵などの秘密情報が入ります。確認が終わったら、仮想マシンを削除します。

## 1. フルバックアップ(消去の前に必須)

消去すると、Mac の中のデータは戻せません。private アーカイブと Git に入るのは一部だけなので、先に全体のバックアップを取ります。

1. 外付けディスクを用意します。使用量の 2 倍以上(目安は 1TB 以上)の容量が必要です。
2. 「システム設定 → 一般 → Time Machine」で、そのディスクを追加します。「バックアップを暗号化」を有効にし、パスワードをパスワードマネージャーに保存します。
3. 仮想マシン(UTM)と Docker を終了します。
4. iCloud Drive の「Mac のストレージを最適化」を使っている場合は、必要なファイルを先にダウンロードします。Mac に実体がないファイルは、バックアップに入りません。
5. バックアップを実行し、完了を確認します。`tmutil` が失敗するときは、ターミナルに「フルディスクアクセス」を許可します。

```bash
tmutil startbackup --block
```

```bash
tmutil latestbackup
```

6. 戻せることを確かめます。Finder で Time Machine を開き、書類と仮想マシンのフォルダが見えることを確認して、ファイルを 1 つ別の場所へ復元します。
7. 失えないもの(`private.tar.xz.enc`、Git の bundle、書類、写真)は、Time Machine とは別のディスクかクラウドにも 1 部置きます。
8. 消去の直前にもう一度バックアップを実行し、ディスクを取り外して保管します。

うまくいかないときは、初期設定の「移行アシスタント」でこのバックアップから元の環境を戻せます。

### キーチェーンの注意点

Time Machine にはログインキーチェーンも入りますが、入れ直した後に取り出せるとは限りません。この手順では移行アシスタントを使わないので、**必要なパスワードは消去の前にパスワードマネージャーへ控えます**。

- private アーカイブのパスフレーズは、ログインキーチェーンにあります。
- macOS 26.4 以降のログインキーチェーンは、開くのにパスワードのほかに `/var/db/SystemKeys` の鍵ファイルが必要な場合があります。キーチェーンのファイルをコピーするだけでは開けないことがあり、鍵ファイルを手で戻すには SIP(システム保護)の無効化が必要とされています。これは Apple の公式文書ではなく、[Eclectic Light の解説](https://eclecticlight.co/2026/10/02/how-to-copy-login-keychains-that-can-be-unlocked/)(2026-10-02)によるもので、実際の復元は試していません。
- iCloud キーチェーンの項目は、Apple ID でサインインして同期し直します。iCloud に同期していない「ローカル項目」は、戻せることを確認できていないので、控えるか、同期をオンにします。

控えるものは次のとおりです。この Mac の中だけに置かず、別の端末でも読めることを確かめます。

- private アーカイブのパスフレーズ
- Time Machine の暗号化パスワード
- Apple ID と、2 段階認証の回復手段

## 2. 消去の前の準備(現在の Mac)

1. 未コミット・未 push の作業を片付けます。
2. macOS の設定を書き出します。

```bash
zsh ~/.local/bin/defaults.zsh backup-all
```

最後の行で、失敗した件数を確認します。読み取れないドメイン(Safari など)は失敗になり、前回のバックアップがあれば、それが残ります。

次に、`$HOME` の内容を `private` に取り込みます。**このコマンドに dry-run はありません**。`-n` を付けても、そのままコピーされます。取り込み前の内容は、`private.tar.xz.enc` に残っています。

```bash
cd ~/Projects/private && zsh dotfiles.zsh reverse
```

出力で次の 2 点を確認します。

- 最後の行が `0 failed` であること。
- `skip` の行は、`$HOME` に無いため取り込まなかった項目です。無いはずのものかを確かめます(`private` には、前の内容が残ります)。

問題がなければ、アーカイブを作り直します。

```bash
cd ~/Projects && private-archive.zsh
```

3. 確認スクリプトを実行し、NG を 0 件にします。

```bash
zsh ~/Projects/dotfiles/reinstall/preflight.zsh
```

4. `private.tar.xz.enc` を Mac の外(外付けディスクなど)にコピーします。コピー先で `shasum -a 256` の値を照合します。このリポジトリは push しておきます(入れ直した後に clone して、この手順書とスクリプトを使います)。手順書は、別の端末でも読めるようにしておきます。
5. パスフレーズがパスワードマネージャーにあることを確認します。

### 消去の直前の確認

#### パスフレーズを控える

コマンドは、iTerm2 で直接実行します。チャットや、画面を共有するツールの中では実行しません。

private アーカイブのパスフレーズは、次のコマンドで表示し、パスワード管理アプリに登録します。表示した後は、`clear` で画面を消します。

```bash
security find-generic-password -s com.encrypt.aes256gcm -a private-archive -w
```

控えた値が正しいかは、パスワード管理アプリから貼り付けて照合します(入力した文字は表示されません)。

```bash
read -rs "p?パスフレーズ: "; echo; [[ "$p" == "$(security find-generic-password -s com.encrypt.aes256gcm -a private-archive -w)" ]] && echo 一致 || echo 不一致; unset p
```

SSH 鍵のパスフレーズは、次のコマンドに控えた値を入力して確かめます。何も表示されずに終われば正しい値です。`incorrect passphrase` と出たら、値が違います。分からない場合は、消去の前に新しい鍵を作り、公開鍵を GitHub などに登録し直して、アーカイブを作り直します。

```bash
ssh-keygen -y -f ~/.ssh/github > /dev/null
```

#### アーカイブを Mac の外にコピーする

アーカイブを最後に作り直した後で、コピーします。`ディスク名` は実際の名前に置き換えます。

```bash
cp -p ~/Projects/private.tar.xz.enc "/Volumes/ディスク名/"
```

2 つの値が同じことを確かめます。

```bash
shasum -a 256 ~/Projects/private.tar.xz.enc "/Volumes/ディスク名/private.tar.xz.enc"
```

iCloud Drive にもコピーする場合は、`~/Library/Mobile Documents/com~apple~CloudDocs/` に置き、Finder でアップロードが終わったことを確かめます。

#### 未コミット・未 push の作業を片付ける

`~/Projects` の下と `~/.emacs.d-stable` を確かめます。`git status` で内容を見て、残すものをコミットして push します。

```bash
for d in ~/Projects/*/ ~/Projects/blog/mysite/ ~/.emacs.d-stable/; do [[ -e $d/.git ]] || continue; echo "== $d"; git -C $d status -sb; git -C $d log --branches --not --remotes --oneline; git -C $d stash list; done
```

`.gitignore` の対象のファイルと、Git で管理していないフォルダ(`~/Projects/backup`、`~/Projects/scripts` など)は、push しても残りません。Time Machine か、別のディスクへのコピーで残します。

## 3. 消去

[README.md](../README.md#macos-のセットアップ) の「macOS のセットアップ」の手順で「すべてのコンテンツと設定を消去」を実行します。移行アシスタントは使いません(使うと、古い設定が残り、確認になりません)。

## 4. 土台の導入

1. App Store にサインインします。
2. Command Line Tools を入れます。

```bash
xcode-select --install
```

3. clone します。場所は `~/Projects/dotfiles` にします(自動同期の既定の場所です)。

```bash
mkdir -p ~/Projects && git clone https://github.com/ac1965/dotfiles.git ~/Projects/dotfiles
```

4. `private.tar.xz.enc` を `~/Projects` に置きます。
5. 必ず `dotfiles` の中で実行します。

```bash
cd ~/Projects/dotfiles && ./bootstrap.zsh --skip-emacs 2>&1 | tee ~/bootstrap-1.log
```

## 5. private の復元と Emacs のビルド

1. パスフレーズを登録します。

```bash
zsh ~/Projects/dotfiles/.local/bin/keychain_store.sh private-archive
```

2. 復元、macOS の設定の反映、Emacs のビルドを実行します。設定の反映で失敗した項目があっても、ビルドまで進み、最後に警告を表示します。

```bash
cd ~/Projects/dotfiles && ./bootstrap.zsh --with-private --skip-brew --skip-dotfiles 2>&1 | tee ~/bootstrap-2.log
```

「復号に失敗しました」と表示されたときは、パスフレーズを登録し直してから、同じコマンドを実行します。登録済みの項目を上書きするときは、`keychain_store.sh --force private-archive` のように `--force` を付けます。

## 6. Emacs の設定

clone は SSH で接続します。SSH 鍵(`~/.ssh/github`)は private アーカイブで戻りますが、キーチェーンに保存したパスフレーズは戻らないので、初回に入力を求められます。パスフレーズは、消去する前にパスワード管理アプリに控えておきます。`gh` のログインもキーチェーンにあるため、`gh auth login` をやり直します。

Emacs のビルドで `~/.emacs.d`(中身は `eln-cache` だけ)ができているときは、先に名前を変えます。残したままだと、リンクが `~/.emacs.d` の中に作られます。

```bash
[[ -d ~/.emacs.d && ! -L ~/.emacs.d ]] && mv ~/.emacs.d ~/.emacs.d.build
```

```bash
git clone git@github.com:ac1965/.emacs.d.git ~/.emacs.d-stable && ln -s ~/.emacs.d-stable ~/.emacs.d
```

```bash
mkdir -p ~/.emacs.d/.var/log
```

ログアウトして、ログインし直します(デーモンが起動します)。

## 7. 確認

`claude` など、Brewfile に含まれないツールを入れてから実行します。

```bash
zsh ~/Projects/dotfiles/reinstall/verify.zsh --crypto
```

NG の項目は、原因を直して実行し直します。最後の「手で確認すること」は、画面を見て記入します。自動同期(`dotfiles-autosync.zsh install`)は、すべて確認した後に有効にします。

## 付録(Appendix): 実機での予行演習の記録

2026-12-31 に、実機(Apple シリコン、macOS 27.3.1)で予行演習の準備をした記録です。実機の消去はしていません。

### A. UTM の準備

1. UTM を入れます(入れたのは 5.0.9 です)。

```bash
brew install --cask utm
```

2. 共有用のフォルダに private アーカイブをコピーし、内容が一致することを確かめます。

```bash
mkdir -p ~/utm-share && cp -p ~/Projects/private.tar.xz.enc ~/utm-share/
```

```bash
cmp ~/Projects/private.tar.xz.enc ~/utm-share/private.tar.xz.enc && echo same
```

### B. 仮想マシンの作成

状態: **作成、設定、macOS のインストールまで済み**です。初期設定も済み、共有ディレクトリの中に `private.tar.xz.enc` が表示されることを確かめました。手順 4 から先は未実施です。

1. 「新規仮想マシンを作成」→「仮想化」→「macOS 12+」を選びます。IPSW は指定せず、UTM に最新の macOS をダウンロードさせます。
2. ダウンロードには 1 時間半ほどかかりました。終わると、`utmctl list` に `macOS`(停止中)が表示されます。

作成した直後は、メモリが 4GB で、ディスクは 64GB 前後、共有ディレクトリはありません。起動する前に、次の設定をします(2026-12-31 に設定済みです)。編集画面は、ウィンドウ右上のスライダーの形のアイコンで開きます。

1. ディスクを 128GB にします。「ドライブ」の「新規...」で 128GiB のディスクを作成し、元のディスクを削除します。
2. 「システム」でメモリを 8192MiB にして、「保存」を押します。
3. 「Details」タブの「新規共有ディレクトリ...」で `~/utm-share` を追加します。

「サイズを変更...」は使いません。スナップショットがなくても「A drive cannot be resized once a snapshot has been taken of it.」と表示されて、変更できませんでした(原因は分かっていません)。
一覧に表示されるディスクの容量(4MB)は、実際に使っている量です。
入れ替えた 128GB のディスクに、macOS をインストールできました。▷ を押して確認の画面で「OK」を押すと始まり、3〜4 分で初期設定の画面が表示されました。
初期設定の「このMacにデータを転送」では、「新しいMacとして設定」を選びます。

### C. 通し実行の結果

状態: **手順 4 と 5 は終了(終了コード 0)**しました。手順 6 と 7 も終わり、予行演習は完了しました。初期設定(使用許諾への同意とユーザーの作成)、管理者パスワードの入力、private アーカイブのパスフレーズの入力は、手で行います。

#### 手順 4(2026-12-31)

`bootstrap.zsh --skip-emacs` は完了し、公開 dotfiles の配置は 12 件すべて成功しました。`brew bundle` は 25 件が失敗しました。

- `mas` の 23 件: 仮想マシンでは App Store にサインインできませんでした。サインインの画面が繰り返し表示され、「キャンセル」で進みました。Amphetamine も入らないので、仮想マシンでは `disablesleep` を使えません。
- `npm "@mermaid-js/mermaid-cli"`: `brew "mermaid-cli"` が先に `/opt/homebrew/bin/mmdc` を作るため、失敗しました。実機の入れ直しでも起きると考えられます。`Brewfile` から `npm` の行を削除して直しました。
- `uv "aider-chat"`: 依存する `tiktoken` のビルドに失敗しました(Python 3.15 が使われ、「can't find Rust compiler」と表示されました)。実機の aider は Python 3.12 で動いています。`Brewfile` の行を削除し、`bootstrap.zsh` の手順 2 で Python 3.12 を指定して入れるように直しました。`brew bundle dump` で `Brewfile` を作り直すと行が戻るので、そのときは削除します。

#### 手順 5(2026-12-31)

1 回目は終了コード 1 で、`~/Projects/private` がないというエラーになりました。原因は `.local/bin/decrypt` の `openssl ... -out -` です。macOS 付属の `openssl`(LibreSSL 3.3.6)は `-` という名前のファイルに書き出すので、`tar` に何も渡らず、エラーにもなりませんでした。Homebrew の `openssl` が使える実機では起きていませんが、クリーンインストール直後は付属の `openssl` が使われるので、実機の入れ直しでも起きます。`-out -` を削除して直し、両方の `openssl` で、ダミーのデータが元どおりに戻ることを確かめました。

失敗した場合は、`~/Projects/-` に復号されたアーカイブ(秘密情報を含みます)が残るので、削除します。

修正を取り込んで再実行し、終了コード 0 で終わりました。private の配置は 20 件、macOS の設定の復元は 15 件がすべて成功し、Emacs 32.0.50(native-comp あり)をビルドできました。デーモンの再起動は、launchd に未登録のため飛ばされました。

#### 手順 7(2026-12-31)

`verify.zsh --crypto` の NG は 6 件でした。

- `Brewfile`: App Store のアプリが入っていません(仮想マシンでは想定内です)。
- `claude` がありません(`Brewfile` に含まれないので、想定内です)。
- `emacsclient` がなく、デーモンも応答しません。`build-emacs-macos.sh` が `emacsclient` を `~/.local/bin` に置いていなかったことが原因です。実機にあるのは、以前のビルドの残りでした。リンクを作るように直しました。
- 配置した dotfiles が 5 件、リポジトリと一致しません。`decrypt` と `Brewfile`(`.Brewfile` を含む)は、配置の後に `git pull` をしたためです。`aliases.zsh` は、private アーカイブの古い内容で上書きされました。実機の private の配置の対象から `.zshrc.d` を外し、アーカイブを作り直しました。`.zsh_plugins.zsh` は、antidote が作り直したものです。
- `~/.emacs.d/.git` がありません。ビルドで `~/.emacs.d` ができていたため、clone の前で止まりました。手順 6 を直しました。
- 新しいシェルを開くと、`.zsh_plugins.zsh` の読み込みで `no such file or directory` が出ます。新しい antidote が `path:ファイル名` をフォルダとして扱うためです。`.zsh_plugins.txt` をファイルのパスを直接書く形に直しました。

修正後の `verify.zsh` の NG は 4 件でした。`Brewfile`(App Store のアプリ)と `claude` は、仮想マシンでは想定内です。`.zsh_plugins.zsh` の不一致は、新しい antidote がファイルを作り直すためと考えられます。Emacs デーモンは、ログインし直した後に起動し、`emacsclient` に応答しました。GitHub へは、`~/.ssh/github` の鍵で接続できました。
