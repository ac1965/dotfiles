# クリーンインストールによるツール確認の手順

macOS を入れ直して、このリポジトリのツールが使えることを確かめる手順です。実機で通して実行したことは、まだありません。

## 0. 予行演習(推奨)

先に [UTM](https://docs.getutm.app/guest-support/macos/) の macOS 仮想マシンで、手順 4 から 7 を通します。実機を消去する前に失敗を見つけられます。UTM は無料です。

仮想マシンには SSH 鍵などの秘密情報が入ります。確認が終わったら、仮想マシンをスナップショット(`guest-tools` または `factory-image`)の状態に戻して(中の秘密情報が消えます)、`~/utm-share` を削除します。仮想マシンとスナップショットは、macOS を更新するまで次の予行演習に使うので、残します。スナップショットがない場合は、仮想マシンを削除します。

### 準備(実機)

UTM を入れます。

```bash
brew install --cask utm
```

共有ディレクトリを用意します。空き容量(100GB 以上)を確かめて、`private.tar.xz.enc` と `reinstall/vm/` のスクリプトを `~/utm-share` にコピーします。このフォルダに、ほかのファイル(パスワードのメモなど)を置かないでください。

```bash
zsh ~/Projects/dotfiles/reinstall/vm-prepare.zsh
```

### 復元イメージを先にダウンロードする(任意)

仮想マシンの作成でいちばん時間がかかるのは、macOS の復元イメージ(IPSW)のダウンロードです。次のスクリプトで先にダウンロードしておくと、作り直すたびに待たずに済みます。`-n` を付けると、大きさと保存先の確認だけをします。

```bash
zsh ~/Projects/dotfiles/reinstall/vm-ipsw.zsh
```

### 仮想マシンを作る(実機)

1. UTM の「新規仮想マシンを作成」→「仮想化」→「macOS 12+」を選びます。先にダウンロードした場合は、IPSW にそのファイルを指定します。指定しなければ、最新版がダウンロードされます(1 回目は 1 時間半ほどかかりました)。
2. ウィザードのメモリは 8192MiB、ディスクは **128GB** にします。ディスクは、作成後に「サイズを変更...」で広げようとすると失敗したので、最初に指定します。
3. 作成したら、起動する前に編集画面(右上のスライダーの形のアイコン)で、共有ディレクトリに `~/utm-share` を追加します。
4. 起動して初期設定を進めます。「このMacにデータを転送」では「新しいMacとして設定」を選びます。Apple ID のサインインは省略できます。

「復元イメージのカタログは読み込まれませんでした」と表示されて、「この仮想マシンは現在のホストマシンでは実行できません」となる場合は、UTM を終了して起動し直してから、作り直します(2 回目の予行演習で、起動し直すと作成できました)。

ディスクを後から大きくする場合は、「ドライブ」の「新規...」で大きいディスクを作り、元のディスクを削除します(macOS のインストール前に限ります)。

#### 仮想マシンをやり直す

インストールの直後(言語を選ぶ画面)で仮想マシンを停止して、スナップショットを作っておくと、次の予行演習をすぐに始められます。

```bash
utmctl stop macOS
```

```bash
utmctl snapshot create macOS --name factory-image
```

次の予行演習では、仮想マシンを停止してから、スナップショットの状態に戻して起動します。戻すと、その後の仮想マシンの中の変更はすべて消えます。ふだんは、下の `guest-tools` に戻します。初期設定から確かめるときは、`factory-image` に戻します。

```bash
utmctl snapshot restore macOS --snapshot guest-tools
```

```bash
utmctl start macOS
```

戻した後は、`vm-prepare.zsh` をもう一度実行して、共有ディレクトリのアーカイブとスクリプトを新しくします。

スナップショットがない場合は、仮想マシンを削除して、IPSW から作り直します。使っていた仮想マシンの復旧の画面からの再インストールは、「デバイス所有者の読み込み中にエラー」で進めませんでした(2027-01-01 に確認)。

#### クリップボードの共有(任意)

ホストと仮想マシンの両方が macOS 15 以降なら、コピーと貼り付けを共有できます([UTM の説明](https://docs.getutm.app/guest-support/macos/))。

1. 仮想マシンの編集画面の「Virtualization(仮想化)」で、クリップボードの共有を有効にします。
2. 仮想マシンを起動して初期設定を終えた後、ウィンドウ上部の CD のボタンから「Install Guest Tools」を選びます。
3. 表示されたドライブのインストーラーを実行します。`spice-vdagent` と `spice-vdagentd` を開く確認が出たら、許可します。

有効にしている間は、実機でコピーした内容が仮想マシンでも読めます。パスフレーズを貼り付けた後は、別の文字をコピーして上書きします。

##### Guest Tools を入れた状態のスナップショット

Guest Tools を入れた直後の状態を残しておくと、次の予行演習では初期設定を飛ばして、手順 4 から始められます。

1. `factory-image` に戻して起動し、初期設定を済ませて、上の手順で Guest Tools を入れます。
2. 貼り付けができることを確かめます。手順 4 は実行しません(秘密情報を入れないためです)。
3. 仮想マシンの  メニューから「システム終了」を選びます。
4. スナップショットを作ります。

```bash
utmctl snapshot create macOS --name guest-tools
```

### 手順 4 から 7(仮想マシン内)

共有ディレクトリは、起動すると `/Volumes/My Shared Files/utm-share` に自動で取り込まれます(macOS 27.3.1 で確認)。Finder で開き、順にダブルクリックします。

![共有ディレクトリ utm-share の中身。step4.command から step7.command、watch.command、diag.command、ログが並んでいます](images/utm-share.png)

この画面は、途中まで実行した後の例です。`bootstrap-*.log` と `reinstall-verify-*.log` は、実行すると増えます。

| 順 | 操作 | 手で入力するもの |
|---|---|---|
| 1 | `step4.command`。最初に出る Command Line Tools の画面では「インストール」を押します。スクリプトは、インストールが終わるまで待ちます | 管理者パスワード |
| 2 | `step5.command` | private アーカイブのパスフレーズ、管理者パスワード |
| 3 | `step6.command` | SSH 鍵のパスフレーズ |
| 4 | ログアウトしてログインし直し、2〜3 分待ちます | ログインのパスワード |
| 5 | `step7.command` | なし |

うまくいかないときは、`diag.command` で状態を調べます。結果のログは、共有ディレクトリに書き出されます。

手順 4 と 5 は時間がかかります。進み具合は `watch.command` をダブルクリックして確認します。ログの最後、動いている処理、ダウンロード中のファイルの大きさを、5 秒ごとに表示します。

`step7.command` の NG は、次の 1 件だけなら想定内です。

- `claude が PATH にありません`(`Brewfile` に含まれないためです)

### 実機と違う点

- 手順 4 の「`private.tar.xz.enc` を `~/Projects` に置く」は、`step4.command` が共有ディレクトリから行います。
- 仮想マシンでは Apple ID で App Store を使えないので、`bootstrap.zsh` と `verify.zsh` は、仮想マシンだと判定したときに `Brewfile` の `mas` の項目を飛ばします(`HOMEBREW_BUNDLE_MAS_SKIP`)。仮想マシンでは、`step5.command` が手順 5 の 3 まで実行します。実機では、手順 4 の最初にサインインします。
- 仮想マシンでは iCloud キーチェーンも使えません。private アーカイブのパスフレーズは、実機のログインキーチェーンだけにあり、iCloud でサインインしても引き継がれません。実機を消去すると読めなくなるので、「消去の直前の確認」の手順でパスワード管理アプリに控えます。仮想マシンには、そのパスフレーズと SSH 鍵のパスフレーズを、手で入力するか、クリップボードの共有で貼り付けます。`step5.command` では、実機の値を見ずに、パスワード管理アプリの控えだけを見て入力します。アーカイブを復号できれば、控えが正しいことを確認できます。復号できないときは、聞き直します。実機を消去する前に、この確認を済ませます。パスフレーズをファイルにして `~/utm-share` に置かないでください。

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

認証情報が入れ直した後にどうなるかは、次のとおりです。

| 認証情報 | 入れ直した後 | 必要な操作 |
|---|---|---|
| private アーカイブのパスフレーズ | 戻りません(キーチェーンだけにあります) | 控えた値を `keychain_store.sh private-archive` で登録します |
| GPG の秘密鍵(`~/.gnupg`) | 鍵はアーカイブで戻ります。パスフレーズは戻りません(`pinentry-mac` がキーチェーンに保存しています) | 最初に使うときに入力します。`~/.authinfo.gpg` を使うメール(`mbsync`)などに必要です |
| SSH の鍵(`~/.ssh`) | 鍵はアーカイブで戻ります。パスフレーズは戻りません | 最初に使うときに入力します |
| `gh` のログイン | 戻りません(キーチェーンにあります) | `gh auth login` |
| Claude Code のログイン | `~/.claude/oauth-token` はアーカイブで戻ります。通常のログインは戻りません | `claude` で必要に応じてログインします |
| `~/.kube/config`、`~/.docker/config.json` | アーカイブに入っていません | 必要なら作り直すか、ログインし直します |
| ブラウザーやアプリに保存したパスワード | iCloud などで同期しているものだけ戻ります | 各サービスにサインインします |

控えるものは次のとおりです。この Mac の中だけに置かず、別の端末でも読めることを確かめます。

- private アーカイブのパスフレーズ
- GPG の秘密鍵のパスフレーズ
- SSH 鍵のパスフレーズ
- Time Machine の暗号化パスワード
- Apple ID と、2 段階認証の回復手段

## 2. 消去の前の準備(現在の Mac)

1. `$HOME` で直接変えた設定をリポジトリに取り込んでから、未コミット・未 push の作業を片付けます。自動では同期しないので、この操作を忘れると、変更は消去で失われます。

```bash
cd ~/Projects/dotfiles && ./dotfiles.zsh status
```

`differ` と `new` の行があれば、[README.md](../README.md#dotfiles-の配置と取り込み) の使い分けに従います。`$HOME` 側の内容を残すときは `reverse`(`new` のファイルは `reverse --new`)で取り込み、リポジトリ側の内容が新しいときは `deploy` します。`reverse` は新旧を判定しないので、先に `-n` で確かめます。`git diff` で確認してから、コミット(新しいファイルは `git add` も必要)して push します。
2. macOS の設定を書き出します。

```bash
zsh ~/.local/bin/defaults.zsh backup-all
```

最後の行で、失敗した件数を確認します。読み取れないドメイン(Safari など)は失敗になり、前回のバックアップがあれば、それが残ります。

次に、`$HOME` の内容を `private` に取り込みます。先に `-n` で、内容が変わるファイルを確かめます。

```bash
cd ~/Projects/private && zsh dotfiles.zsh reverse -n
```

問題がなければ実行します。上書き前の内容は `~/.local/state/dotfiles/private-backup/` に残ります(消去すると失われます。取り込み前のアーカイブは `private.tar.xz.enc` にあります)。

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

GPG の秘密鍵のパスフレーズは、次のコマンドに控えた値を入力して確かめます。何も表示されずに終われば正しい値です。`gpgconf --kill gpg-agent` で、覚えているパスフレーズを消してから実行します。

```bash
gpgconf --kill gpg-agent && gpg --pinentry-mode loopback -o /dev/null --yes --sign ~/.zshenv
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

表示された画面で「インストール」を押し、インストールが終わってから次に進みます(終わる前は `git` が使えません)。

3. clone します。場所は `~/Projects/dotfiles` にします(`verify.zsh` の既定の場所です)。

```bash
mkdir -p ~/Projects && git clone https://github.com/ac1965/dotfiles.git ~/Projects/dotfiles
```

4. `private.tar.xz.enc` を `~/Projects` に置きます。
5. 必ず `dotfiles` の中で実行します。

```bash
cd ~/Projects/dotfiles && ./bootstrap.zsh --skip-emacs --skip-later 2>&1 | tee ~/bootstrap-1.log
```

大きいアプリと App Store のアプリは、時間がかかるので手順 5 の後で入れます。

## 5. private の復元と Emacs のビルド

1. パスフレーズを登録します。

```bash
zsh ~/Projects/dotfiles/.local/bin/keychain_store.sh private-archive
```

2. 復元、macOS の設定の反映、Emacs のビルドを実行します。設定の反映で失敗した項目があっても、ビルドまで進み、最後に警告を表示します。

```bash
cd ~/Projects/dotfiles && ./bootstrap.zsh --with-private --skip-brew --skip-dotfiles 2>&1 | tee ~/bootstrap-2.log
```

3. 後回しにした項目(`Brewfile.later` と App Store のアプリ)を入れます。

```bash
cd ~/Projects/dotfiles && ./bootstrap.zsh --later-only 2>&1 | tee ~/bootstrap-3.log
```

「復号に失敗しました」と表示されたときは、パスフレーズを登録し直してから、同じコマンドを実行します。登録済みの項目を上書きするときは、`keychain_store.sh --force private-archive` のように `--force` を付けます。

ビルドした Emacs を起動すると、次の画面になります。この時点では、手順 6 の設定をまだ読み込んでいません。

![ビルドした Emacs 32.0.50 の起動画面](images/emacs-start.png)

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

clone した直後は Org 文書しかありません。tangle して、`init.el` や `lisp/` を作ります(詳しくは `.emacs.d` の README の「Clone and First Steps」)。

```bash
cd ~/.emacs.d && /Applications/Emacs.app/Contents/MacOS/Emacs -Q --batch --eval '(require (quote ob-tangle))' --eval '(dolist (f (append (list "README.org") (directory-files "org" t "[.]org$"))) (org-babel-tangle-file f))'
```

ログアウトして、ログインし直します(デーモンが起動します)。初回の起動では、外部パッケージの取得とコンパイルに時間がかかります。ネットワークにつないで、終わるまで待ちます。

## 7. 確認

`claude` など、Brewfile に含まれないツールを入れてから実行します。

```bash
zsh ~/Projects/dotfiles/reinstall/verify.zsh --crypto
```

NG の項目は、原因を直して実行し直します。dotfiles の不一致は、`./dotfiles.zsh status` で対象を確認できます。最後の「手で確認すること」は、画面を見て記入します。

次は、予行演習で NG が出たときの表示の例です。末尾に NG の件数とログの場所が表示されます。例の `~/.emacs.d/.git がありません` は、手順 6 の clone とリンクができていないときに出ます。

![verify.zsh の結果の例。OK と NG の一覧、手で確認する項目、NG の件数とログの場所が表示されています](images/step7-verify.png)

## 付録(Appendix): 実機での予行演習の記録

2026-12-31 に、実機(Apple シリコン、macOS 27.3.1)で予行演習の準備をした記録です。実機の消去はしていません。

### 1 回目(2026-12-31)

UTM 5.0.9、macOS 27.3.1 の仮想マシンで、手順 4 から 7 を通しました。仮想マシンは、確認の後に削除しました。見つかった不具合は下のとおりで、手順とスクリプトに反映しています。

### 通し実行の結果

状態: **手順 4 と 5 は終了(終了コード 0)**しました。手順 6 と 7 も終わり、予行演習は完了しました。初期設定(使用許諾への同意とユーザーの作成)、管理者パスワードの入力、private アーカイブのパスフレーズの入力は、手で行います。

#### 手順 4(2026-12-31)

`bootstrap.zsh --skip-emacs` は完了し、公開 dotfiles の配置は 12 件すべて成功しました。`brew bundle` は 25 件が失敗しました。

- `mas` の 23 件: 仮想マシンでは App Store にサインインできませんでした。サインインの画面が繰り返し表示され、「キャンセル」で進みました。Amphetamine も入らないので、仮想マシンでは `disablesleep` を使えません。
- `npm "@mermaid-js/mermaid-cli"`: `brew "mermaid-cli"` が先に `/opt/homebrew/bin/mmdc` を作るため、失敗しました。実機の入れ直しでも起きると考えられます。`Brewfile` から `npm` の行を削除して直しました。
- `uv "aider-chat"`: 依存する `tiktoken` のビルドに失敗しました(Python 3.15 が使われ、「can't find Rust compiler」と表示されました)。実機の aider は Python 3.12 で動いています。`Brewfile` の行を削除し、`bootstrap.zsh` の手順 2 で Python 3.12 を指定して入れるように直しました。`brew bundle dump` で行が戻らないように、`.zshenv` で `HOMEBREW_BUNDLE_DUMP_NO_UV=1` を指定しています。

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

### 2 回目(2026-12-31)

UTM 5.0.9、macOS 27.3.1 の仮想マシンで、手順 4 から 7 を通しました。復元イメージは、`vm-ipsw.zsh` で先にダウンロードしました。

| 手順 | 結果 |
|---|---|
| 4 | 終了コード 0。`Brewfile` の 177 件が入り、`mas` の 23 件は飛ばしました。`aider-chat` 0.86.2 も入りました |
| 5 | 終了コード 0。控えのパスフレーズで復号でき、private の 19 件と、システム環境設定の 15 件を復元しました。Emacs のビルドも完了しました |
| 6 | 控えのパスフレーズで、`.emacs.d` を clone できました |
| 7 | NG は 2 件です。`claude`(想定どおり)と、シェルの起動エラーです |

見つかった不具合と対応は、次のとおりです。

- 手順 4 は、Command Line Tools がないと `git clone` で止まります。`step4.command` が、インストールの完了を待つように直しました。
- 新しいシェルを開くと、antidote のプラグインで `no such file or directory` が出ます。antidote が作る `.zsh_plugins.zsh` をリポジトリに入れていたためです。リポジトリから外しました。

修正した後にもう一度手順 7 を実行し、NG は `claude` の 1 件だけになりました。シェルの起動エラーは出ず、配置した dotfiles の 78 件はすべてリポジトリと一致しました。

iTerm2 の表示、Hammerspoon、Emacs の日本語入力、システム環境設定は、画面で確認しました。GitHub への SSH 接続は、手順 6 の clone で確認しました。`gh` のログインは引き継がれないので、実機では `gh auth login` を実行します。

### 3 回目(2027-01-01)

macOS 27.3.1 の仮想マシンを、スナップショット `factory-image` に戻して、初期設定から手順 7 まで通しました。

| 手順 | 結果 |
|---|---|
| 4 | 終了コード 0。`Brewfile` の 152 件が入り、`mas` の項目は飛ばしました。`aider-chat` 0.86.2 と、iTerm2 の配色 4 件の登録もできました |
| 5 | 終了コード 0。控えのパスフレーズで復号でき、private の 18 件と、システム環境設定の 15 件を復元しました。Emacs のビルドも完了しました |
| 6 | `.emacs.d` を clone できました |
| 7 | NG は `claude` の 1 件だけです(想定どおり)。配置した dotfiles の 76 件はすべて一致し、Emacs デーモンも応答しました |

予行演習の前の精査で、次の点を直しました。

- `Brewfile` に `uv "aider-chat"` の行が戻っていたので、削除しました。`preflight.zsh` でも確認します。
- `verify.zsh` に、iTerm2 の配色の登録の確認を追加しました。
- `vm-prepare.zsh` が、共有ディレクトリの予定にないファイルを知らせるようにしました。
- スナップショットに戻す手順を追記しました。

実行中に、進み具合を確認する `watch.command` を追加しました。確認の後に、初期設定と Guest Tools の導入を済ませたスナップショット `guest-tools` を作りました。

### 4 回目(2027-01-02)

UTM 5.0.9、macOS 27.3.1 の仮想マシンを、スナップショット `guest-tools` に戻して、手順 4 から 7 を通しました。

始める前に、次のことが分かりました。

- `guest-tools` に Guest Tools が入っていなくて、クリップボードの共有が使えませんでした。入れ直して、`utmctl snapshot overwrite` でスナップショットを上書きしました。次に戻したときは、最初に貼り付けができることを確かめます。

| 手順 | 結果 |
|---|---|
| 4 | 終了コード 0。優先するものの 126 件が入り、後回しの項目は飛ばしました |
| 5 | 終了コード 0。控えのパスフレーズで復号でき、システム環境設定の 15 件を復元しました。Emacs 32.0.50 をビルドし、後回しの項目を入れて、`Brewfile` の 152 件がそろいました。`aider-chat` 0.86.2 も入りました |
| 6 | `.emacs.d` を clone できました。下の直しを入れた後で、設定の tangle もできました |
| 7 | NG は `claude` の 1 件だけです(想定どおり) |

iTerm2、Hammerspoon、Emacs の日本語入力とフォントは、下の対応の後に画面で確認しました。GitHub には SSH で接続できました。

見つかった不具合と対応は、次のとおりです。

- 時間のかかるパッケージが、private の復元と Emacs のビルドより先に入っていました。後回しにする項目を `Brewfile.later` に書き、`bootstrap.zsh` の最後に入れるように変えました。
- 仮想マシンに前の clone が残っていると、`step4.command` が古い `bootstrap.zsh` を実行しました。実行の前に `git pull` をするように直しました。
- 手順 6 の前にログインし直していたため、デーモンが `~/.emacs.d` にファイルを作っていて、`step6.command` が止まりました。git の clone でなければ、名前を変えて進むように直しました。
- clone した `.emacs.d` には Org 文書しかなく、設定が読み込まれませんでした。手順 6 と `step6.command` に tangle を追加し、`verify.zsh` で `init.el` を確認するようにしました。
- iTerm2 のフォントが戻りませんでした。`com.googlecode.iterm2` を復元の対象に追加し、private アーカイブを作り直しました。この復元は、まだ確かめていません。
- Hammerspoon は、起動してアクセシビリティを許可する操作が必要でした(手で行う操作です)。

確認の後、仮想マシンは `guest-tools` に戻し、`~/utm-share` を削除しました。
