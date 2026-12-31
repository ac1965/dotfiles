# クリーンインストールによるツール確認の手順

macOS を入れ直して、このリポジトリのツールが使えることを確かめる手順です。実機で通して実行したことは、まだありません。

## 0. 予行演習(推奨)

先に Parallels などの macOS 仮想マシンで、手順 4 から 6 を通します。実機を消去する前に失敗を見つけられます。仮想マシンでは App Store のアプリ(`mas`)が入らないことがあります。

## 1. フルバックアップ(消去の前に必須)

消去すると、Mac の中のデータは戻せません。private アーカイブと Git に入るのは一部だけなので、先に全体のバックアップを取ります。

1. 外付けディスクを用意します。使用量の 2 倍以上(目安は 1TB 以上)の容量が必要です。
2. 「システム設定 → 一般 → Time Machine」で、そのディスクを追加します。「バックアップを暗号化」を有効にし、パスワードをパスワードマネージャーに保存します。
3. Parallels の仮想マシンと Docker を終了します。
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

## 2. 消去の前の準備(現在の Mac)

1. 未コミット・未 push の作業を片付けます。
2. 設定を取り込んで、private アーカイブを作り直します。

```bash
zsh ~/.local/bin/defaults.zsh backup-all
```

```bash
cd ~/Projects/private && zsh dotfiles.zsh reverse -n
```

内容を確認してから、`-n` を外して実行し、`~/Projects` で `private-archive.zsh` を実行します。

3. 確認スクリプトを実行し、NG を 0 件にします。

```bash
zsh ~/Projects/dotfiles/reinstall/preflight.zsh
```

4. `private.tar.xz.enc` を Mac の外(外付けディスクなど)にコピーします。コピー先で `shasum -a 256` の値を照合します。このリポジトリは push しておきます(入れ直した後に clone して、この手順書とスクリプトを使います)。手順書は、別の端末でも読めるようにしておきます。
5. パスフレーズがパスワードマネージャーにあることを確認します。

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

「復号に失敗しました」と表示されたときは、パスフレーズを登録し直してから、同じコマンドを実行します。

## 6. Emacs の設定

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
