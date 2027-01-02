# dotfiles

Homebrew と GNU Emacs で管理している、macOS(Apple Silicon / Intel)向けの個人用 dotfiles です。

## 目次

- [操作性の原則](#操作性の原則)
  - [ウィンドウ操作(Hammerspoon)](#ウィンドウ操作hammerspoon)
- [クイックスタート](#クイックスタート)
- [macOS のセットアップ](#macos-のセットアップ)
- [リカバリ後のフルセットアップ](#リカバリ後のフルセットアップ)
  - [入れ直しによるツールの確認](#入れ直しによるツールの確認)
- [Homebrew](#homebrew)
- [Zsh 環境](#zsh-環境)
- [ツール別セットアップ](#ツール別セットアップ)
  - [iTerm2](#iterm2)
  - [pyenv](#pyenv)
  - [MacTeX](#mactex)
  - [Emacs](#emacs)
  - [gen-commit-msg.sh(コミットメッセージ生成)](#gen-commit-msgshコミットメッセージ生成)
  - [git-bundle-create.zsh(Git bundle の作成)](#git-bundle-createzshgit-bundle-の作成)
  - [proj-archive(Git プロジェクトの安全な削除と復元)](#proj-archivegit-プロジェクトの安全な削除と復元)
  - [star-sort.sh(GitHub の star の整理)](#star-sortshgithub-の-star-の整理)
  - [pdf2org.sh(PDF を Org に変換)](#pdf2orgshpdf-を-org-に変換)
  - [md2org.sh(Markdown を Org に変換)](#md2orgshmarkdown-を-org-に変換)
- [プライベートファイルの管理](#プライベートファイルの管理)
  - [macOS システム環境設定(defaults)の永続化](#macos-システム環境設定defaultsの永続化)
- [dotfiles の配置と取り込み](#dotfiles-の配置と取り込み)

---

## 操作性の原則

macOS primitive(macOS が標準で持つウィンドウ・Space・Mission Control などの仕組みと操作)を基本にします。

### ウィンドウ操作(Hammerspoon)

ウィンドウの配置や隣のデスクトップへの移動、クリップボード履歴は [Hammerspoon](https://www.hammerspoon.org/) で行います。`Ctrl+Cmd+;` を 1 回押してから、矢印などのキーを単独で押します(隣のデスクトップへの移動だけは `Ctrl+Cmd+左右矢印`)。キーの一覧は [.hammerspoon/init.lua](.hammerspoon/init.lua) の冒頭にあります。`Ctrl+Cmd+;` → `A` のあとに `E` `S` `T` `M` `C` を押すと、Emacs・Safari・iTerm・ミュージック・Claude Desktop を開きます(起動するアプリは `config/settings.lua` で変えられます)。`W` は仕事(Safari・iTerm・`gtd.org`)、`H` は趣味(ミュージック・`hobby.org`)をまとめて開きます。開いたウィンドウは画面いっぱいに広げます(macOS の全画面表示ではありません)。起動済みのアプリは二重に起動せず、前面に出します。仕事はデスクトップ 1、趣味はデスクトップ 2 に開き、Emacs はそれぞれ専用のウィンドウを使います。Safari と iTerm は、別のデスクトップにしかウィンドウがなければ新しく作ります(初回は macOS の許可の確認が出ます)。ミュージックは場所を知らせるだけです。デスクトップの順番が変わらないように、システム設定の「デスクトップとDock」→ Mission Control で「最新の使用状況に基づいて操作スペースを自動的に並べ替える」をオフにしてください。`P` は定型文の一覧です。文面は `config/snippets.lua` で変えられます。個人情報を含む文は `~/.hammerspoon/snippets_local.lua`(Git の対象外)に書きます。`E` のあとに `A`(アジェンダ)、`C`(キャプチャ)、`J`(日誌)、`R`(org-roam)、`P`(プロジェクト)、`D`(org の Dired)を押すと、Emacs でそのコマンドを実行します。`O` は音声の出力先の切り替えです。

キー操作のほかに、`JPRiDE QUEST` がつながると出力先を自動で切り替え、設定の Lua ファイルが変わると自動で再読み込みします(書き間違いがあるときは読み込みません。再読み込みするとクリップボード履歴は消えます)。どちらも `config/settings.lua` の `automation` で変えたり止めたりできます。

設定は次のように分かれています。`Ctrl+Cmd+;` のあとに `R` を押すと設定を再読み込みします(クリップボード履歴は消えます)。エラーは Hammerspoon の Console で確認します。

| 場所 | 内容 |
|---|---|
| `init.lua` | 読み込みの順番 |
| `config/settings.lua` | アプリ名、定位置、秒数などの値 |
| `config/keybindings.lua` | キーの割り当て |
| `modules/` | 呼び出し、ウィンドウ、クリップボード、アプリ起動、定型文、音声、自動化の処理 |
| `lib/` | 共通の関数 |

---

## クイックスタート

```bash
git clone https://github.com/ac1965/dotfiles.git
dotfiles/dotfiles.zsh deploy
```

直すのはリポジトリ側のファイルです。直したら `deploy` で `$HOME` に反映します。実行前に `deploy -n` で対象を確認できます。詳しくは [dotfiles の配置と取り込み](#dotfiles-の配置と取り込み) を参照してください。

---

## macOS のセットアップ

Apple シリコン / T2 搭載 Intel Mac では、macOS を入れ直さずに「すべてのコンテンツと設定を消去」で初期化するのが最も簡単です。

**対象機種**

| モデル | チップ | 備考 |
|---|---|---|
| MacBook Pro 14-inch (Nov 2024) | Apple M4 | |
| MacBook Pro 13-inch (2020) | Intel | Four Thunderbolt 3 ports(T2 搭載) |

**事前準備**

1. Time Machine 等でバックアップを取ります(消去したデータは戻せません)。`private.tar.xz.enc` など dotfiles 関連の実体も退避しておきます([プライベートファイルの管理](#プライベートファイルの管理)参照)。
2. private アーカイブのパスフレーズをパスワードマネージャーに控えます(Keychain は新しい Mac に引き継がれず、控えがないと復号できません。取り出し方は[プライベートファイルの管理](#プライベートファイルの管理)の「このパスフレーズは他のMacに自動では引き継がれない」参照)。
3. 「システム設定 → 一般 → ソフトウェアアップデート」で macOS を最新にします。
4. ノートは電源アダプタに接続します(消去中の電源断は起動不能の原因になります。所要は 10〜30 分程度です)。

**初期化(上記 2 機種はどちらもこの手順)**

1. 「システム設定 → 一般 → 転送またはリセット → すべてのコンテンツと設定を消去」を開きます。
2. ログインパスワードを入力し、消去される項目を確認して進みます。
3. 求められたら Apple ID のパスワードを入力します(サインアウトと「探す」・アクティベーションロックの解除が自動で行われます)。
4. 最終確認後に消去を実行します。再起動して「ようこそ」画面が出れば完了です。
5. 初期設定を進め、必要なら「移行アシスタント」でバックアップから復元します。その後は [リカバリ後のフルセットアップ](#リカバリ後のフルセットアップ) に進みます。

> **Note — 項目が表示されない古い Mac(Apple シリコン・T2 のいずれでもない、または Big Sur 以前)**
> リカバリモードで起動します(Apple シリコン: 電源ボタン長押し →「オプション」/ Intel: 起動直後に `⌘ R`、最新版なら `⌥ ⌘ R`)。「ディスクユーティリティ」で「Macintosh HD」と残ったデータボリュームを消去(APFS)し、「macOS を再インストール」を選びます。この方法ではアクティベーションロックが残ることがあるので、事前に Apple ID でサインアウトして「探す」を解除しておきます。

参考:

- アクティベーションロック解除など Apple サポートの手順: <https://support.apple.com/ja-jp/HT212749>
- 手順の元にした記事: <https://macsell.jp/blog/2024/8086/>

---

## リカバリ後のフルセットアップ

macOS をクリーンインストール/初期化した直後は、`dotfiles.zsh` 単体ではなく **`bootstrap.zsh`** を使うと、Homebrew 導入から Emacs ビルドまでを1コマンドで通しで実行できます。

```bash
git clone https://github.com/ac1965/dotfiles.git
cd dotfiles
./bootstrap.zsh
```

実行順序は次のとおりです(各ステップの主な処理は既存スクリプトへの委譲。ステップ2の aider の導入と、仮想マシンで mas の項目を飛ばす処理は `bootstrap.zsh` が行います)。

1. Xcode Command Line Tools / Homebrew / iTerm2 / Claude Desktop インストール(`.local/bin/init-setup.zsh`)
2. `Brewfile` のうち優先するもののインストール(`brew bundle`)
3. 公開 dotfiles の配置(`dotfiles.zsh deploy`)
4. private アーカイブの復号・配置(`cd private && zsh dotfiles.zsh deploy`)
5. macOS システム環境設定(defaults)の復元(`.local/bin/defaults.zsh restore-all`)
6. Emacs ビルド(`.local/bin/build-emacs-macos.sh`)
7. 後回しにした項目のインストール(`brew bundle`)と、aider の導入(`uv tool install`)

> **Note** 大きいアプリや、なくても作業できるツールは、最後の手順 7 で入れます。後回しにする項目は [`Brewfile.later`](Brewfile.later) に書きます。App Store の項目(`mas`)は、すべて後回しです。手順 7 は `--skip-later` で飛ばせます。後で `./bootstrap.zsh --later-only` を実行すると、手順 7 だけを実行します。`--skip-brew` は、手順 1、2、7 を飛ばします。

> **Note** Apple Silicon と Intel のどちらでも同じコマンドで実行できます。Homebrew はハードウェアに合う場所(Apple Silicon は `/opt/homebrew`、Intel は `/usr/local`)のものを使います。Apple Silicon で Rosetta のターミナルから実行した場合は、自動で arm64 として実行し直します。

> **Note** Intel では、Homebrew の公式インストーラーが使えないため、`init-setup.zsh` が Homebrew 本体を `git clone` して `/usr/local` に置きます(管理者のパスワードが必要です)。公式の案内にない方法です。Intel は Homebrew の[サポート対象外](https://docs.brew.sh/Support-Tiers)で、ビルド済みのパッケージが作られないため、`brew bundle` に長い時間がかかったり、一部が失敗したりすることがあります。2027 年 9 月以降は、Intel では Homebrew が動かなくなる予定です。

> **Note** 実行中は `caffeinate` でスリープを防ぎます(スクリプトが終わると解除されます)。`.local/bin/init-setup.zsh` と `.local/bin/build-emacs-macos.sh` は、単独で実行した場合も同じようにスリープを防ぎます。`bootstrap.zsh` から呼ばれた場合は、二重に起動しません。ノート型の Mac でふたを閉じるとスリープするので、開けたまま電源につないで実行してください。

> **Note** ステップ4・5は**既定でスキップ**され、`--with-private` を付けたときだけ実行されます。ステップ4は `private.tar.xz.enc` が **`dotfiles` リポジトリの親ディレクトリ**(上記の例では `cd dotfiles` する前にいた場所)に存在する場合のみ実行されます。リポジトリの中には置きません([プライベートファイルの管理](#プライベートファイルの管理)参照)。iCloud Drive / NAS 等からまだ配置していない新規マシンでは自動的にスキップされるので、後から配置して `./bootstrap.zsh --with-private --skip-brew --skip-dotfiles --skip-emacs` のように private だけ個別に再実行してください(ステップ5も続けて実行され、private アーカイブに含まれる macOS 設定バックアップが復元されます)。

> **Note** ステップ5はステップ4で `~/.local/state/mac-defaults-backup/` にバックアップが実際に配置された場合のみ実行されます(private 未配置・復号失敗時は中断せず自動スキップします)。詳細は[macOS システム環境設定(defaults)の永続化](#macos-システム環境設定defaultsの永続化)参照。復元が一部失敗しても、ステップ6(Emacs ビルド)まで進み、最後に警告を表示して終了コード 1 で終わります。

> **Note** `-n`/`--dry-run` で副作用のあるコマンドを実行せず対象を確認できます。個別のステップを飛ばしたい場合は `--skip-brew` / `--skip-dotfiles` / `--skip-defaults` / `--skip-emacs` / `--skip-later` を組み合わせます(`-h`/`--help` で一覧表示)。`brew bundle` は mas(App Store)未サインイン等で一部パッケージが失敗しても、後続のステップは続行します。`brew bundle` か aider の導入が失敗した場合は、最後に警告を表示して終了コード 1 で終わります。

### 入れ直しによるツールの確認

macOS を入れ直して、このリポジトリのツールが使えることを確かめる手順は、[reinstall/PROCEDURE.md](reinstall/PROCEDURE.md) にまとめています。消去の前にフルバックアップを取ります。消去の前は `reinstall/preflight.zsh`、入れ直した後は `reinstall/verify.zsh` で確認します。

---

## Homebrew

Homebrew をインストールし、`Brewfile` に基づいて全パッケージを一括インストールします。`brew bundle --global` が参照する `~/.Brewfile` は `deploy` で配置するので、先に `deploy` を実行します。

```bash
cd ~/Downloads && git clone https://github.com/ac1965/dotfiles
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
./dotfiles/dotfiles.zsh deploy
brew bundle --global
```

> **Note** `brew bundle --global` は `~/.Brewfile`(`Brewfile` へのシンボリックリンク)を参照します。
> リポジトリ内の `Brewfile` を直接使う場合は、リポジトリの直下で `brew bundle` を実行します。

---

## Zsh 環境

`~/.zshenv` で `ZDOTDIR=$HOME/.config/zsh` を定義しているため、`.zshrc` をはじめとする Zsh 関連設定は **`$HOME` 直下ではなく `$ZDOTDIR`(`~/.config/zsh`)に配置されます**。`.zshenv` のみ `ZDOTDIR` 定義前に読まれる必要があるため例外的に `$HOME` 直下に置きます。

| ファイル/ディレクトリ | 配置先 |
|---|---|
| `.zshenv` | `$HOME` |
| `.zshrc` / `.zprofile` / `.zstyles` | `$ZDOTDIR`(`deploy` で配置) |
| `.p10k.zsh` / `.zshrc.d/` / `.zsh_plugins.txt` | `$ZDOTDIR`(`deploy` で配置) |
| `.antidote` | 配置しません(なければ `.zshrc` が `git clone` します) |

プラグイン管理は [antidote](https://antidote.sh) を使います。本体は `.zshrc` が `$ZDOTDIR/.antidote` が無いときに `git clone` するため、dotfiles・private アーカイブのどちらにも含めません。`$ZDOTDIR/.zsh_plugins.txt` にプラグインと `.zshrc.d/*.zsh` を 1 ファイルずつ列挙し、`.zshrc` から `antidote load` で一括で読み込みます。`antidote load` が作る `.zsh_plugins.zsh` は、リポジトリに入れません(入れると、新しい Mac でプラグインが取得されません)。`.zshrc.d/` 自体は for ループでソースせず、antidote の読み込みに一本化しています(`kind:zsh` はディレクトリ内の 1 ファイルしか拾わないため、ファイルのパスを 1 つずつ直接書きます)。

---

## ツール別セットアップ

### iTerm2

`brew bundle --global` を実行すると、`Brewfile` に含まれるパッケージとして自動でインストールされます。
iTerm2 だけを入れる場合は、次のコマンドを実行します。

```bash
brew install --cask iterm2
```

#### 配色とフォントの設定

配色のファイルは [iterm2-colors/](iterm2-colors/) にあります。`dotfiles.zsh` では配置しません。`.local/bin/init-setup.zsh`(`bootstrap.zsh` のステップ 1)が、これらを iTerm2 の Color Presets に登録します。登録するだけなので、配色の選択は iTerm2 の画面で行います。

| ファイル | 内容 |
|---|---|
| `Untitled.itermcolors` | 実機の `Default` プロファイルから書き出した配色(ライト・ダークの両方) |
| `Dracula.itermcolors` / `iceberg.itermcolors` / `ayu_light.itermcolors` | ほかの配色 |

実機と同じ配色にする手順は、次のとおりです。

1. iTerm2 の Settings(`⌘ ,`)→ Profiles → Colors を開きます。
2. Use separate colors for light and dark mode をオンにします。
3. 右下の Color Presets… を開き、`Untitled` を選びます。

一覧に `Untitled` がない場合は、iTerm2 を再起動します。それでもない場合は、Color Presets… → Import… で `iterm2-colors/Untitled.itermcolors` を読み込みます。

実機の配色は、ライトとダークのどちらも Dracula です。

フォントは、Profiles → Text の Font で `HackGen35 Console NF`(サイズ 18)を選びます。このフォントは、`Brewfile` の `font-hackgen-nerd` で入ります。

private アーカイブに iTerm2 の設定のバックアップがあれば、フォントと配色は `defaults.zsh restore-all`(`bootstrap.zsh` のステップ 5)で戻るので、上の操作は要りません。iTerm2 の起動中に復元すると、終了時に上書きされます。iTerm2 を終了して、ターミナルから実行します。

**参考**

- カラースキーム: <https://iterm2colorschemes.com>
- 設定ガイド: <https://zenn.dev/aldagram_tech/articles/0fc671a41021f3>

**主要キーバインド**

| キー | 動作 |
|---|---|
| `⌘ D` | 画面を左右に分割 |
| `⌘ ⇧ D` | 画面を上下に分割 |
| `⌘ N` | 新規ウィンドウ |
| `⌘ W` | ウィンドウを閉じる |
| `⌘ T` | 新規タブ |
| `⌘ ←/→` | タブの移動 |
| `⌘ [/]` | ペインの移動 |
| `⌘ Return` | 最大化 / 元のサイズ |

ホットキーウィンドウを設定すると、任意のデスクトップ上にフルスクリーンで重ねて表示できます。

---

### pyenv

```bash
brew install pyenv
```

初期化は `$ZDOTDIR/.zshrc.d/pyenv.zsh`(antidote 経由で読み込み)で行います。

参考: <https://qiita.com/santa_sukitoku/items/6cbb325a895653c81b36>

---

### MacTeX

`brew bundle --global` で `mactex-no-gui` がインストールされます。
インストール後にパッケージを更新し、デフォルト用紙サイズを A4 に設定します。

```bash
sudo tlmgr update --self --all
sudo tlmgr paper a4
```

**日本語組版はデフォルトを LuaLaTeX-ja とします。** `mactex-no-gui` は TeX Live full scheme のため、LuaTeX-ja・原ノ味フォント等は追加インストールは不要です。

**動作確認**

```bash
which lualatex
kpsewhich haranoaji-mincho.otf
```

全体の既定の設定は [.latexmkrc](.latexmkrc) にあり、`deploy` で `~/.latexmkrc` に配置します。変えるときは、リポジトリ側のファイルを直します。

**最小構成テンプレート**

```tex
\documentclass[ja=standard]{ltjsarticle}
\begin{document}
日本語組版のテスト。
\end{document}
```

```bash
latexmk foo.tex
```

> **Note — 旧 pLaTeX(dvipdfmx)構成について**
> グローバルデフォルトは LuaLaTeX-ja に統一しました。既存資産等で pLaTeX が必要な文書は、`.tex` ファイル先頭に以下の magic comment を入れることで latexmk がエンジンを切り替えます。
>
> ```tex
> % !TEX program = platex
> ```
>
> この場合の変換コマンド(`platex %O %S -halt-on-error` → `dvipdfmx %O -o %D %S`)はグローバル `~/.latexmkrc` には含めていないため、文書側の個別 `.latexmkrc` または `latexmk -pdfdvi -e '$latex=...'` 等でそのつど指定してください。

---

### Emacs

```bash
build-emacs-macos.sh
```

> **Note** Emacs の長文解説(Org)を置いていた `.docs/` は private 扱いのため、このリポジトリでは管理していません(`dotfiles.zsh` の配置の対象にも含めません)。

### gen-commit-msg.sh(コミットメッセージ生成)

[.local/bin/gen-commit-msg.sh](.local/bin/gen-commit-msg.sh) は、ステージ済みの diff から Conventional Commits 形式(`type(scope): 要約`)のコミットメッセージを Claude Code(`claude -p --bare`)で生成します。推論エンジンは既定でローカルの Magnitude(`MAGNITUDE_BASE_URL` / `MAGNITUDE_API_KEY` / `MAGNITUDE_MODEL_ID` で上書き可)、`--api` で Anthropic API、`--oauth` で OAuth ログインに切り替えられます。Magnitude を使うときは、サービスが起動していなければ Magnitude アプリを起動し、モデルがロードされていなければロードします。応答の上限は、Magnitude が 200 秒(`GEN_COMMIT_MSG_TIMEOUT` で上書き可)、`--api` と `--oauth` が 90 秒です。

Magnitude から外部(Anthropic API)への切り替えは、既定では行いません。切り替えるのは、`--api` / `--oauth` / `--model` を指定せず、Magnitude の応答が 200 秒を超え、かつ `GEN_COMMIT_MSG_ALLOW_FALLBACK=1` を付けたときだけです(未設定のときは `0` として扱います)。切り替え先は `--api` と同じ動き(モデルは Sonnet 5.5)で、それもタイムアウトした場合は `--oauth` と同じ動き(モデルは haiku)でもう 1 回やり直します。`ANTHROPIC_API_KEY` がなければ、最初から `--oauth` と同じ動きにします。**切り替わると、diff は Anthropic API へ送信されます。** `0` のままタイムアウトした場合は、付ける環境変数の案内を表示してエラー終了します。

```bash
git add -A
gen-commit-msg.sh                  # メッセージを表示するだけ
gen-commit-msg.sh --commit         # 生成したメッセージでそのままコミット
gen-commit-msg.sh --commit --edit  # エディタで確認・編集してからコミット
gen-commit-msg.sh --api            # Anthropic API で実行(ANTHROPIC_API_KEY が未設定なら OAuth)
```

Claude の Haiku 5.5(`claude-haiku-5-5`)で実行するコマンド:

```bash
gen-commit-msg.sh --api --model claude-haiku-5-5     # API キー認証(--bare。キーが未設定なら OAuth)
```

```bash
gen-commit-msg.sh --oauth --model claude-haiku-5-5   # OAuth ログイン(API キー不要)
```

`--model` だけを指定すると既定の Magnitude(ローカル)へ `claude-haiku-5-5` を要求して失敗します(`--model` 指定時は切り替えません)。必ず `--api` か `--oauth` と組み合わせてください。どちらも diff は Anthropic API へ送信されます。

> **Note — 事前準備** `claude` コマンドが必要です。`--api` を API キーで実行するには、環境変数 `ANTHROPIC_API_KEY` を設定します。`--bare` は通常の OAuth/キーチェーンログインを使えず API キー認証に限られるため、実行時にキーが未設定なら `--oauth` の動き(モデルは haiku、`--model` 指定時はそのモデル)に切り替えます。API キーはこのリポジトリには含めず、`private/` アーカイブ側の秘匿情報として用意し、シェルに環境変数として読み込まれる状態にしておきます。

> **Note — `--oauth` の長期トークン** `claude setup-token` で作ったトークン(有効期限1年)を `~/.claude/oauth-token`(権限 600)に置くと、`--oauth` の動きのときだけ読み込んで使います。環境変数 `CLAUDE_CODE_OAUTH_TOKEN` が設定されていれば、そちらを使います。ファイルがなければ、通常のログイン情報を使います。`~/.claude` は `dotfiles.zsh` の対象外で、このリポジトリには含めません。

> **Note — `--api` / `--oauth` では diff は Anthropic API へ送信されます**(既定の Magnitude はローカルだが、`GEN_COMMIT_MSG_ALLOW_FALLBACK=1` を付け、タイムアウトで切り替わった場合は送信されます)。以前はローカルの Ollama を使い完全にオフラインで完結していましたが、メモリ不足による空応答などの不安定さから Claude Code に置き換えました。そのため、コミット対象の diff(最大8000文字に切り詰め)が外部へ送信されます。機密を含む変更をステージしている場合は使わないでください。生成結果の1行目が規約形式でない場合は、`--commit` を付けてもコミットせずエラー終了します。

#### 長期トークンの作成・バックアップ・更新

トークンはチャットやリポジトリに書きません。作成して表示されたトークンを、次のコマンドの入力に貼り付けて保存します(入力は画面に表示されません)。

```bash
claude setup-token
(umask 077; read -rs 't?token: '; print -r -- "$t" > ~/.claude/oauth-token)
chmod 600 ~/.claude/oauth-token
```

保存後は、`private/` に取り込んで再アーカイブします。`private/dotfiles.zsh` の `HOME_FILES` は `.claude` をフォルダごと登録しているため、行の追加は不要です。`private/dotfiles.zsh reverse` はほかのファイルも `$HOME` の内容で上書きするので、トークンだけを更新する場合は直接コピーします。`private-archive.zsh` はパスフレーズの入力が必要で、成功すると最も古い世代が消えます。

```bash
cd ~/Projects
cp -p ~/.claude/oauth-token private/.claude/oauth-token
private-archive.zsh
decrypt private.tar.xz.enc | tar -tJf - private/.claude/oauth-token   # ファイル名が出れば取り込み済み
```

- 復元は `cd private && zsh dotfiles.zsh deploy`、または `bootstrap.zsh --with-private` で行います。
- 有効期限は 1 年です。期限の前に、同じ手順で作り直して再アーカイブします(2026-12-31 に作成したトークンは、2027-12-31 ごろに期限切れになります)。
- 使わなくなったトークンは <https://claude.ai/settings/claude-code> で無効にします。

### git-bundle-create.zsh(Git bundle の作成)

[.local/bin/git-bundle-create.zsh](.local/bin/git-bundle-create.zsh) は、指定した Git リポジトリ(複数可)の全ブランチ・全タグを 1 つの `.bundle` ファイルにまとめるバックアップ用スクリプトです。作成直後に `git bundle verify` で検証し、失敗したファイルは削除します。

```bash
git-bundle-create.zsh ~/Projects/dotfiles                       # カレントディレクトリへ出力
git-bundle-create.zsh -o ~/Backups/bundles ~/Projects/dotfiles ~/Projects/blog/mysite
git-bundle-create.zsh -n ~/Projects/dotfiles                    # 作成せず対象と出力先だけ確認
```

- 出力ファイル名は `<リポジトリ名>-YYYYMMDD-HHMMSS.bundle` です。出力先は `-o DIR`、省略時は環境変数 `BUNDLE_DIR`、それも未設定ならカレントディレクトリです。`.zshenv` が `BUNDLE_DIR` の既定値を iCloud Drive 配下(`~/Library/Mobile Documents/com~apple~CloudDocs/bundles`)にしているので、引数なしなら iCloud に出力され、新しい Mac へ同期されます。履歴を含む大きなバイナリで private アーカイブには向かないため、別の経路で運びます。
- 復元は `git clone <file>.bundle <dir>` です。
- 複数指定時は、1 件失敗しても残りを処理し、失敗があれば終了コード 1 で終わります。コミットが無いリポジトリや Git リポジトリでないパスはスキップします(失敗扱い)。
- `-h` は使い方を表示して終了コード 99 で終わります(他のスクリプトと同じです)。

### proj-archive(Git プロジェクトの安全な削除と復元)

[.local/bin/proj-archive](.local/bin/proj-archive) は、`~/Projects` 直下の Git プロジェクトを、復元に必要な情報を残してから削除し、後で復元するスクリプトです。履歴はリモートに任せ、リモートに無い無視ファイル(`.env` など)だけを手元に保存します。

```bash
proj-archive delete -n               # 全プロジェクトを検査し、削除できるものだけ表示(削除しない)
proj-archive delete dotfiles         # 検査 → 記録 → ディレクトリ削除(名前は前方一致・大文字小文字無視)
proj-archive delete -y               # 名前省略時の確認プロンプトを省略
proj-archive restore dotfiles        # 記録から clone し、保存した無視ファイルを展開
proj-archive list                    # 記録の一覧(削除済 / 復元済)
```

- `delete` は、リモートと完全に一致している場合だけ削除します。次のいずれかなら理由を表示して `SKIP` し、何も削除しません。理由は、 `origin` が無い / fetch に失敗 / 未コミット・未追跡の変更 / stash / サブモジュール / detached HEAD / upstream 未設定 / リモートと不一致のブランチです。
- 名前を省略すると `~/Projects` 内の Git リポジトリをすべて走査します。実削除は確認プロンプトを経ます(`-y` で省略、`-n` は確認のみ)。`private` と `blog`、および `$ARCHIVE_DIR/exclude`(1行1名、`#` 以降はコメント)に書いた名前は対象外です。
- 保存する無視ファイルは、再生成できるもの(`node_modules`、`.venv`、`build`、`dist`、各種キャッシュなど)を除いて `extras.tar.xz` にまとめます。記録は `manifest`(clone 元・ブランチ・HEAD)、`extras.tar.xz`、`extras.list` で、保存先は `$ARCHIVE_DIR`(既定は iCloud Drive 配下の `~/Library/Mobile Documents/com~apple~CloudDocs/proj-archive`。`.zshenv` で設定)です。`.env` など秘密が含まれうるため、権限は所有者のみにしています。
- `restore` は `manifest` の clone 元・ブランチから `git clone` し、無視ファイルを展開します。リモートが記録より進んでいれば最新のまま残して注意を表示し、記録した HEAD がリモートから消えていれば警告します。記録は復元後も残ります。
- `PROJECTS_DIR`(対象の親ディレクトリ、既定 `~/Projects`)と `ARCHIVE_DIR` は環境変数で変更できます。

> **Note — 新しい Mac への引き継ぎ** 記録(`$ARCHIVE_DIR`)は iCloud Drive 配下にあるので、新しい Mac には iCloud の同期で届きます。同期が終わったら、そのまま `proj-archive restore <名前>` で復元します。`.env` など秘密を含みうるため、iCloud 側でもディレクトリの権限は所有者のみ(700)にしてあります。記録は約 500MB あるので、不要な記録は `$ARCHIVE_DIR/<名前>` を消して整理してください。旧保存先 `~/.local/share/proj-archive` は 2026-12-18 に iCloud へ移しました(private アーカイブの `HOME_FILES` に同パスが残っていれば、取り除いてください)。
>
> [git-bundle-create.zsh](#git-bundle-createzshgit-bundle-の作成) は履歴ごとの完全バックアップ(リモート不要)で、こちらは「リモートがある前提の安全な削除と復元」。用途が違うため統合していません。

### star-sort.sh(GitHub の star の整理)

[.local/bin/star-sort.sh](.local/bin/star-sort.sh) は、GitHub で star したリポジトリをカテゴリ別に整理し、お気に入りを管理するスクリプトです。管理先は `.local/share/favorite-repos.json` で、`clone-favorite-repos.sh` と同じ形式(`{category, repos:[{owner,repo,url}]}`)のため、整理した結果をそのまま一括 clone に使えます。要 `gh`(`gh auth login` 済み)と `jq` が必要です。

```bash
star-sort.sh sync                      # 未登録の star をカテゴリ判定して表示(dry-run)
star-sort.sh sync --llm --ask --apply  # misc を LLM で再分類 → 残りを fzf で選択 → 書き込み
star-sort.sh list -f                   # お気に入り(★)だけをカテゴリ別に表示
star-sort.sh fav rapid7/metasploit-framework          # お気に入りに設定(--off で解除)
star-sort.sh stale                     # archived / 2 年以上更新のない star を表示
star-sort.sh stale --unstar --apply    # 全件一括または 1 件ずつ確認して star を解除
```

- `sync` の既定は dry-run です。`--apply` を付けたときだけ `favorite-repos.json` を更新し、更新前に `.bak` を残します。
- カテゴリ判定は、topics / 言語 / 名前 / description に対するスクリプト内の正規表現ルール(`CATEGORY_RULES`)を上から順に評価し、最初に一致したものを採用します。どれにも当たらなければ `misc` です。
- `--llm` は `misc` だけをローカルの Magnitude(`claude -p --bare`、接続先は `MAGNITUDE_BASE_URL`)で再分類します。接続先がループバック以外なら中止するので、description などは外部へ送られません。LLM が返したカテゴリは許可リストにあるものだけ採用し、それ以外は `misc` のまま残します。
- `--ask` は、それでも `misc` に残ったものを `fzf` で 1 件ずつ選びます(`(skip)` で取り込みません)。
- お気に入りは `favorite-repos.json` の各リポジトリに付ける任意の `"favorite": true` です。既存のキーは変えません。
- `stale --unstar --apply` は GitHub 上の star を解除します。最初に `[a]全件 / [i]1 件ずつ / [q]中止` を選び、`i` では 1 件ごとに `y/N/a/q` を聞きます。`--apply` なしでは何も解除しません。
- `-j PATH` で `favorite-repos.json` を指定できます。`-h` は使い方を表示して終了コード 99 で終わります。

---

### pdf2org.sh(PDF を Org に変換)

[.local/bin/pdf2org.sh](.local/bin/pdf2org.sh) は、テキスト埋め込み型の PDF を Org-mode ファイルに変換するスクリプトです。`pdftohtml -xml`(位置とフォント付きのテキスト)を整形して `<リポジトリ>/.docs/`(無ければカレントディレクトリ)に出力します。`.docs/` は git 管理外です。要 `pdftohtml`(`brew install poppler`)が必要です。スキャン画像の PDF(テキスト層なし)は対象外で、その場合はエラーで止まります。

```bash
pdf2org.sh INPUT.pdf                  # .docs/<入力名>.org へ出力
pdf2org.sh INPUT.pdf -o out.org -t "タイトル" -s https://example.com/x.pdf --note "出典やライセンスの注記"
pdf2org.sh INPUT.pdf -n               # 書き込まず統計(ページ数・見出し数)だけ表示
```

- 全ページの先頭に繰り返し出るランニングヘッダ、ページ末尾の単独ページ番号、ページごとの共通インデントを除去します。
- 見出し行(既定: `Part` / `Lesson` / `Chapter` + 番号 + `:` `-` `.` など。`--heading-re` で変更可)を `* ` 見出しに変換します。先頭 15 ページ内の目次ページは見出しにせず、`- ` のリストにします。
- 等幅フォント(Mono / Courier / Consolas / Menlo / Monaco)だけで組まれた行は `#+begin_src` ブロックにします。言語は `sh` / `c` / `asm` を簡易判定し、判定できなければ `text` です。文中の等幅部分は `=...=` にします。ページをまたぐコードは別ブロックになります。
- 本文の行の折り返しはそのまま残します。表の判別や画像の取り込みはしません。行頭の `*` と `#+` は Org の構文と衝突するため `,` を前置します。
- 他人の著作物を変換する場合は、`--note` に出典とライセンスの扱いを書いておきます(変換結果の冒頭に出典・ライセンス注記を入れます)。
- `-h` は使い方を表示して終了コード 99 で終わります。

---

### md2org.sh(Markdown を Org に変換)

[.local/bin/md2org.sh](.local/bin/md2org.sh) は、Markdown(GFM)を Org-mode ファイルに変換するスクリプトです。`pandoc` で変換して、Org として扱いやすいように整え、`<リポジトリ>/.docs/`(無ければカレントディレクトリ)に出力します。`.docs/` は git 管理外です。複数ファイルは、入力順に 1 つの Org にまとめます。要 `pandoc`(`brew install pandoc`)と `perl` が必要です。

```bash
md2org.sh README.md                                    # .docs/README.org へ出力
md2org.sh README.md lessons/*/lesson.md -t Assembler -s https://github.com/OWNER/REPO --license LICENSE -o assembler.org
md2org.sh page.md --note "出典やライセンスの注記"       # 冒頭に引用ブロックで注記を入れる
md2org.sh page.md -n                                   # 書き込まず統計(見出し数・コードブロック数)だけ表示
```

- HTML の `<pre>...</pre>` は、エンティティを戻してコードブロックにします。GitBook 由来の `<div><img></div>` は画像リンクにし、`<br>` は取り除きます。
- コードブロックの言語名は、Org の babel 名に寄せます(`assembly` → `asm`、`bash` / `shell` → `sh`)。言語指定のないコードは `text` にします。
- pandoc が付ける `:PROPERTIES:` ドロワーを取り除き、見出しとコードブロックの前後に空行を入れます。
- `--license FILE` で、末尾に「License」節としてライセンス全文を載せます(MIT のように、複製にライセンス表示を求めるものに使います)。
- 翻訳はしません。`assembler-avr-tutorial.org` は、この変換のあとに、散文を日本語にしたものです。
- `-h` は使い方を表示して終了コード 99 で終わります。

---

## プライベートファイルの管理

個人情報は AES-256-CBC(PBKDF2, 21万イテレーション)で暗号化した `private.tar.xz.enc` として管理します。

> **Note — アーカイブは git 管理外・リポジトリのディレクトリツリーにも置かない**
> `private.tar.xz.enc` は暗号化済みとはいえ86MB超のバイナリで、更新のたびに差分圧縮がほぼ効かず履歴が肥大化するため、**リポジトリには含めません**(`.gitignore` で除外済み)。加えて、`git clone` のやり直しなどで `dotfiles/` ディレクトリ自体を作り直す操作から独立させておくため、実体はリポジトリの**外**(`dotfiles/` の親ディレクトリなど)に置きます。実体は iCloud Drive / NAS など別チャネルで同期し、`dotfiles` リポジトリと同じ階層(親ディレクトリ)に配置してから、そのディレクトリで下記コマンドを実行する運用にします。

グローバルの `dotfiles.zsh` と対称的に、private 側にも `deploy`(archive→HOME)/ `reverse`(HOME→archive)の両モードを持つ **`private/dotfiles.zsh`** を用意しています。従来の `private/setup.sh`(deployのみの片方向スクリプト)は廃止しました。

- `-n`(`--dry-run`)を付けると、何も書き込まずに、内容が変わるファイルを表示します。知らないオプションはエラーになります。
- アーカイブ側は、常にスクリプトのあるフォルダ(`private/`)です。どこから実行しても同じ結果になります。
- 上書きする前のファイルは `~/.local/state/dotfiles/private-backup/<日時>/` に残します。秘密情報を含むので、不要になったら削除してください。
- `deploy` は、`~/.ssh`・`~/.gnupg`・`~/.authinfo.gpg` の権限を所有者だけに絞ります。
- どちらの向きでも、ファイルは削除しません。
- `.p10k.zsh` などの Zsh の設定は扱いません。公開側の `dotfiles.zsh` で配置します。

> **Note — `.gnupg` のランタイムファイル除外について**
> `.gnupg` ディレクトリは、鍵本体や信頼データベースなどの永続設定と、DBロックファイル(`.#lk*`)・エージェントソケット(`S.gpg-agent*`)・エントロピーシード(`random_seed`)といったプロセス生存期間限定のランタイム成果物が混在しています。後者をアーカイブに含めたまま `deploy` すると、既に終了したプロセスのPIDを指す stale ロックが実行環境に復元され、`gpg` コマンド全般がロック待ちでタイムアウトする障害を引き起こします(2026-07-05 に実際に発生・特定済み)。`private/dotfiles.zsh` はこれを防ぐため、`.gnupg` に対する `rsync` にのみ以下の除外パターンを **deploy/reverse 両方向に** 適用します。
>
> ```
> --exclude='.#lk*'
> --exclude='*.lock'
> --exclude='S.gpg-agent*'
> --exclude='S.dirmngr*'
> --exclude='random_seed'
> ```
>
> 万一 `gpg --list-keys` 等が原因不明のタイムアウトを起こした場合は、まず `~/.gnupg/public-keys.d/` 配下に `.#lk*` や `*.lock` が残っていないか確認してください。

> **Note — クリーンインストール後の初回復号について**
> `decrypt` のパスフレーズは macOS Keychain 管理(後述)のため、クリーンインストール直後の新しいMacにはまだ登録されていません。`private.tar.xz.enc` をiCloud Drive / NAS等から配置しただけでは復号できず、`bootstrap.zsh` を実行しても該当ステップ(4・5)は中断せずスキップされます(他のステップは続行します)。**復号する前に**、当時使ったパスフレーズを次のコマンドで登録してください。
>
> ```bash
> zsh .local/bin/keychain_store.sh private-archive
> ```
>
> 登録後、`bootstrap.zsh --with-private --skip-brew --skip-dotfiles --skip-emacs` のように該当ステップだけ再実行するか、下記コマンドを直接実行します。

**復号して展開 → 配置**

`dotfiles` リポジトリの親ディレクトリ(`private.tar.xz.enc` を置いた場所)で実行します。

```bash
decrypt private.tar.xz.enc | tar -xvJ
cd private && zsh dotfiles.zsh deploy
```

> **Note** `tar -xvJ` は `private/` ディレクトリを展開するだけで、`$HOME`/`$ZDOTDIR` への配置は行いません。必ず `private/dotfiles.zsh deploy` を実行して反映してください。古いアーカイブに含まれる `private/dotfiles.zsh` は、実行した場所を基準にするので、`cd private` してから実行してください。

**現在の `$HOME`/`$ZDOTDIR` の状態をアーカイブへ取り込む(reverse)**

```bash
zsh .local/bin/defaults.zsh backup-all   # macOS システム環境設定を先にエクスポート(後述)
cd private
zsh dotfiles.zsh reverse
```

> **Note** `reverse` はランタイムファイル除外込みで `$HOME`/`$ZDOTDIR` → `private/` へ同期します。手動で `cp`/`rsync` を直接実行して `private/.gnupg` を作り直すと、稼働中の `gpg-agent`/`gpg` プロセスのロックファイルごとコピーしてしまう恐れがあるため、スナップショット取得は必ずこのコマンド経由で行ってください。

> **Note** `defaults.zsh backup-all` は `~/.local/state/mac-defaults-backup/` に現在の設定値をエクスポートします。`reverse` はこのディレクトリも(`HOME_FILES` に含まれるため)まとめて `private/` へ取り込むので、**`reverse` の前に** `backup-all` を実行しておかないと、アーカイブ内の macOS 設定バックアップが古いままになります。

---

### macOS システム環境設定(defaults)の永続化

Dock・Finder・トラックパッド等の `defaults` domain は [.local/bin/defaults.zsh](.local/bin/defaults.zsh) の `backup-all`/`restore-all` で一括管理します。

- 対象ドメインの**名前**は公開リポジトリの [.config/macos-defaults/domains.txt](.config/macos-defaults/domains.txt) に列挙します(ドメイン名のみで実データは含みません。追加と削除は自由です)。
- 実データ(plist)は `~/.local/state/mac-defaults-backup/` にエクスポートされ、`private/dotfiles.zsh` の `HOME_FILES` 経由で private アーカイブに取り込まれます。Finder のサイドバーパスなど個人情報が混ざりうるため、公開リポジトリには置きません。

**バックアップから復元までの流れ**

1. `defaults.zsh backup-all` で、設定を `~/.local/state/mac-defaults-backup/` に plist として出力します。
2. `cd private && zsh dotfiles.zsh reverse` で、`$HOME` から `private/` へ取り込みます(このディレクトリは `HOME_FILES` に含まれるため一緒に取り込まれます)。
3. `private-archive.zsh` で `private/` を `tar` → `xz` → `encrypt` で暗号化し、`private.tar.xz.enc` にします(3 世代管理。下の「アーカイブして暗号化」参照)。
4. 新しい Mac で `private.tar.xz.enc` を復号し、`cd private && zsh dotfiles.zsh deploy` で `$HOME` の同じ場所へ plist を戻します。
5. `defaults.zsh restore-all` で設定に反映します(`bootstrap.zsh` ではステップ5として自動実行します)。

```bash
# バックアップ(private アーカイブを作り直す前に実行)
zsh .local/bin/defaults.zsh backup-all

# リストア(private アーカイブ配置後。bootstrap.zsh のステップ5として自動実行される)
zsh .local/bin/defaults.zsh restore-all
```

> **Note** `restore-all` はリストア後、反映のため `Dock`/`Finder`/`SystemUIServer`/`cfprefsd` を `killall` します。実行中のウィンドウ配置等が一瞬リセットされる点に注意してください。

**アーカイブして暗号化(3 世代管理)**

[.local/bin/private-archive.zsh](.local/bin/private-archive.zsh) が、`private/` の `tar` → `xz` → `encrypt` と世代の入れ替えを行います。`private/` のある親ディレクトリ(`private.tar.xz.enc` を置く場所)で実行します。

```bash
cd ~/Projects
private-archive.zsh          # 3 世代で管理(最新 + 旧 2 世代)
private-archive.zsh -g 5     # 5 世代にする
private-archive.zsh -n       # 何も変更せず、現在の世代と実行内容だけ表示
```

```
private.tar.xz.enc     最新
private.tar.xz.enc.1   1 つ前
private.tar.xz.enc.2   2 つ前
```

- 作成のたびに `.enc.1` → `.enc.2`、`.enc` → `.enc.1` とずらし、最古の世代は暗号化に成功してから消します。`encrypt` が失敗したら世代を元へ戻します(平文の `private.tar.xz` は残るので、確認して手で消してください)。
- 古い世代は、ファイル名をそのまま `decrypt` に渡して復号します: `decrypt private.tar.xz.enc.1 | tar -xvJ`
- 平文の `private.tar.xz` が残っていると実行を拒否します。`-g 1` は世代管理なしで、既存の `.enc.N` は消しません。
- 実体は次のコマンドと同じです(`pv`・`gdu` が必要です)。

```bash
COPYFILE_DISABLE=1 tar --exclude='private/.ssh/agent' -cf - private \
  | pv -s $(gdu -sb private | awk '{print $1}') \
  | xz -9 > private.tar.xz
encrypt private.tar.xz
```

> **Note — プログレスバー表示について**
> macOS 標準の `tar` にはプログレスバー機能がないため、[`pv`](https://linux.die.net/man/1/pv)(`brew install pv`)をパイプに挟んで進捗表示しています。`pv -s` に渡すサイズ計算には GNU coreutils 版の `du`(`brew install coreutils` で `gdu` として導入)が必要です。macOS 標準の BSD `du` には `-b`(バイト単位出力)オプションが存在しないため `gdu -sb` を使います。なお `tar` はヘッダー・パディングのオーバーヘッドを持つため、ファイル数が多い構成では進捗が100%を超えて表示されることがあるが、実害はありません。
>
> **Note — `.ssh/agent` の除外について**
> `private/.ssh/agent/` 配下には稼働中の `ssh-agent` が生成する Unix ドメインソケットが含まれる場合があり、`tar` は `pax format cannot archive sockets` エラーで停止します。ソケットは `ssh-agent` 再起動時に再生成される一時ファイルでバックアップ対象外のため `--exclude` で除外します。
>
> **Note — 拡張属性(xattr)警告について**
> `Could not pack extended attributes: Operation not supported` という警告が出ることがあるが、`com.apple.quarantine` 等の xattr を pax 形式でパックできない旨の警告にとどまり、アーカイブ自体は正常に生成されます。`COPYFILE_DISABLE=1` を指定することで AppleDouble 形式のリソースフォーク/xattr 処理自体をスキップさせ、警告の発生を抑制できます。

`encrypt` は成功後、`shred`(macOS では `gshred`、無ければ `rm`)で平文の `private.tar.xz` を削除するため、手動での後始末は不要です。

**実装** ([.local/bin/encrypt](.local/bin/encrypt) / [.local/bin/decrypt](.local/bin/decrypt) / [.local/bin/keychain_store.sh](.local/bin/keychain_store.sh))

パスフレーズの生成・保存・読み出しは macOS Keychain(service: `com.encrypt.aes256gcm`, account: `$KEYCHAIN_ACCOUNT` または `private-archive`)を、`security` コマンド経由で行います。

- **暗号化**: AES-256-CBC + PBKDF2(既定21万回、`ITER`環境変数で変更可)。出力パーミッションは `umask 077` で絞り、成功後に平文を `gshred`/`shred`/`rm` の優先順で安全削除します。
- **改ざん検知(Encrypt-then-MAC)**: 暗号化後、同じパスフレーズから固定salt(非秘匿の分離用定数)でPBKDF2導出した別鍵でHMAC-SHA256を計算し、`.enc`ファイル末尾に32バイト連結します。`decrypt`は復号前にこのタグを検証し、不一致なら復号を試みずに即エラー終了します。この形式変更より前に作られた `.enc` ファイルはタグが無いため復号できず、現行の `encrypt` での再暗号化が必要です。

> **Note — 「呼び出し元スクリプト限定」のKeychainアクセス制限は撤回しました**
> 一時期、`security` CLIはどのスクリプトから呼んでも同じプロセス(`/usr/bin/security`)として扱われる問題を回避するため、専用のSwiftヘルパー(`SecKeychainItemCreateFromContent` + `SecAccessCreate` で「このヘルパー自身だけ」を信頼アプリとして登録)を使っていました。しかし `SecTrustedApplicationCreateFromPath` はアイテム作成時点の**コンパイル済みバイナリの実体**を信頼登録するため、ヘルパーのソースを編集して再ビルドするたびに信頼関係が壊れ、Keychainの確認ダイアログ(パスワード入力)が復活してしまうことが判明しました。`decrypt`/`encrypt` は無人実行(バックアップの自動化等)を想定しているため、これは致命的な回帰であり撤回しました。現在は素の `security` コマンドで作成・参照しており、`security` 自身はOS標準の不変なバイナリのため、この種の破損は起きません。

**初回セットアップ**

Keychain にまだパスフレーズが無い状態で `encrypt` を実行すると、ランダムなパスフレーズが自動生成されてKeychainに保存されます。既存の `.enc` を復号する場合など、特定のパスフレーズを手動で登録しておきたい場合は事前に [keychain_store.sh](.local/bin/keychain_store.sh) を実行します。

```bash
zsh .local/bin/keychain_store.sh          # 対話でパスフレーズ(20文字以上)を入力しKeychainに保存
zsh .local/bin/keychain_store.sh -g       # ランダム生成して自動登録
zsh .local/bin/keychain_store.sh -f ...   # 既存エントリを確認なしで上書き
```

> **Note — このパスフレーズは他のMacに自動では引き継がれません**
> iCloudキーチェーン同期(`kSecAttrSynchronizable`)は、モダンな `SecItemAdd` API 経由でのみ設定でき、署名なしのコマンドラインツールから呼ぶと `errSecMissingEntitlement (-34018)` で失敗します(実機で検証済み)。`security` コマンド自体にもこの属性を設定するオプションはありません。つまり第三者の汎用パスワードをiCloud同期させるには、Apple Developer Programで正式に署名されたアプリが必要で、本リポジトリのようなシェルスクリプト構成では実現できません。
>
> したがって `-g`(自動生成)で登録したパスフレーズは、**このMacのKeychainにしか存在しません**。生成時に一度だけ画面に表示されるので、**その場でパスワードマネージャーに保存**してください(再表示はできません)。手動選択したパスフレーズの場合も同様に、別途パスワードマネージャー等に控えておかないと、クリーンインストール後の `keychain_store.sh` での再登録(前述)ができなくなります。
>
> 登録済みの値を後から確認したい場合(パスワードマネージャーへの控え忘れに気づいた時など)は、次のコマンドで取得できます(`keychain-helper` は撤去済みのため、素の `security` コマンドを使います)。
>
> ```bash
> security find-generic-password -s com.encrypt.aes256gcm -a private-archive -w
> ```

---

## dotfiles の配置と取り込み

`dotfiles.zsh` は、公開リポジトリのファイル(機密でないもの)を扱います。暗号化アーカイブ側は [プライベートファイルの管理](#プライベートファイルの管理) を参照してください。

直すのはリポジトリ側のファイルです。自動で同期する仕組みはなく、反映も取り込みも手で実行します。`dotfiles.zsh` を変更したときは、`zsh tests/dotfiles_test.zsh` でテストします(一時フォルダの中の仮のリポジトリと `$HOME` だけを使います)。

### ふだんの流れ

リポジトリでファイルを直し、違いを確かめてから反映します。

```bash
./dotfiles.zsh deploy -n
```

```bash
./dotfiles.zsh deploy
```

確かめたら、`git commit` と `git push` を手で実行します。ほかの Mac では、`git pull` のあとに `deploy` を実行します。

### `deploy` と `reverse` の使い分け

| 状況 | 使うコマンド |
|---|---|
| リポジトリでファイルを直した、または `git pull` した | `deploy` |
| `$HOME` 側のファイルをアプリや手作業で書き換えた内容を残したい | `reverse` |
| `$HOME` 側の書き換えを捨てて、リポジトリの内容に戻したい | `deploy` |
| どちらを直したか分からない | `status` で確かめ、`diff` で中身を比べる |

どちらのコマンドも、ファイルの新旧は判定しません。内容が違えば、指定した向きに上書きします。両方を直していた場合は、先に `diff` で比べて、残す内容をリポジトリ側にまとめてから `deploy` します。

`status` の行の意味は次のとおりです。違いがあっても、終了コードは 0 です。

| 表示 | 意味 |
|---|---|
| `differ` | 両方にあって、内容が違います。 |
| `missing` | `$HOME` にありません。`deploy` で追加されます。 |
| `new` | `$HOME` にだけあります。`reverse --new` で取り込めます。 |
| `removed` | リポジトリから削除したファイルが `$HOME` に残っています。 |

`differ` と `missing` の行に `(repo に未コミットの変更あり)` が付くことがあります。

### コマンド

| コマンド(省略形) | 内容 |
|---|---|
| `status` | リポジトリと `$HOME` の違いを表示します。何も書き込みません。 |
| `deploy`(`d`) | リポジトリ → `$HOME`。違いのあるファイルだけをコピーします。 |
| `reverse`(`r`) | `$HOME` → リポジトリ。管理しているファイルだけを取り込みます。 |
| `rollback`(`rb`) | 1 つのファイルを過去の版に戻して commit します。 |
| `prune`(`p`) | リポジトリから削除したファイルを、`$HOME` からも削除します。 |
| `list` | 管理しているファイルの一覧を表示します。 |

`deploy`・`reverse`・`rollback`・`prune` は、`-n`(`--dry-run`)を付けると何も書き込まずに対象を表示します。知らないオプションはエラーになります。

対象は、`dotfiles.zsh` の `DOTFILES` 配列の範囲のうち、`.gitignore` の許可リストに合うファイルと、追跡中のファイルです。配列にないもの(`iterm2-colors/`、`reinstall/` など)は、リポジトリにあっても配置しません。どのフォルダから実行しても、`dotfiles.zsh` のあるリポジトリを基準にします。`git` の判定に失敗した場合は、コピーせずに終了します。

### `$HOME` へ反映する(`deploy`)

- コミットしていない変更や、`git add` していない新しいファイル(許可リストに合うもの)も配置します。`-n` で対象を確かめてください。
- `$HOME` 側で直接変えた内容は、確認なしに上書きします(控えは残ります)。残したい場合は、先に `reverse` で取り込みます。
- `$HOME` 側がシンボリックリンクの場合も、リポジトリの内容で置き換えます。リンク先のファイルは変えません。
- `$HOME` のファイルは削除しません。削除には `prune` を使います。
- 一部のコピーに失敗した場合は、残りを続けて、終了コード 1 で終わります。

### 上書き前の控え

`deploy`・`reverse`・`rollback`・`prune` は、ファイルを上書き・削除する前に、今の内容を `~/.local/state/dotfiles/backup/<日時>/` に残します(`reverse` で上書きしたリポジトリ側の分は、その下の `repo/`)。古い控えは自動では消えないので、不要になったら手で削除してください。控えは、ホームやリポジトリの直下からの相対パスで保存しているので、戻すときは `cp -P` で元の場所へコピーします。

### `$HOME` の変更を取り込む(`reverse`)

アプリが設定を書き換えた場合などに使います。

```bash
./dotfiles.zsh reverse -n
```

```bash
./dotfiles.zsh reverse
```

- リポジトリ側に未コミットの変更があるファイルは、上書きせずに保留(`blocked`)します。保留があると、`-n` でも終了コード 1 で終わります。上書きするときは `--force` を付けます。
- `$HOME` に無いファイル(`missing`)は、リポジトリから削除しません。
- `git add -f` で追跡している許可リスト外のファイル(`.local/bin/proj-archive`)は、上書きしません。`status` で `differ` と表示されても、`reverse` の出力には現れません。
- `$HOME` にだけある新しいファイルは、一覧に表示するだけです。取り込むときは `--new` を付けます。このリポジトリは公開しているので、`-n --new` で一覧を確かめてから実行してください。
- `$HOME` 側がシンボリックリンクに置き換わっているファイルは、取り込みません(`link` と表示します)。反対に、リポジトリ側がリンク(`.Brewfile`)で `$HOME` 側が通常のファイルの場合は、リポジトリ側のリンクが通常のファイルに置き換わります。
- リポジトリから削除したファイルと同じ名前のファイルは、`--new` を付けても取り込まず、`removed` と表示します。`prune` を実行すると削除されます。残したいときは、手でリポジトリにコピーしてください。
- `--new` は、表示された新しいファイルをすべて取り込みます。取り込んだファイルは未追跡なので、コミットするときは `git add` してください。
- 取り込んだあと、コミットする前にもう一度 `reverse` を実行すると、そのファイルは保留になります。
- リポジトリ側でコミット済みで、まだ `deploy` していない変更は、`reverse` で `$HOME` の古い内容に戻ります。取り込んだあとは、`git diff` で内容を確かめてください。

### 以前の自動同期を使っていた Mac

以前は `dotfiles-autosync.zsh` が 1 時間ごとに取り込みと push を行っていましたが、廃止しました。登録が残っている Mac では、次を順に実行して解除します。

```bash
launchctl bootout gui/$(id -u)/com.ac1965.dotfiles-autosync
```

```bash
rm ~/Library/LaunchAgents/com.ac1965.dotfiles-autosync.plist ~/.local/bin/dotfiles-autosync.zsh
```

### ロールバック(`dotfiles.zsh rollback`)

特定ファイルを過去のコミット時点の内容に戻し、repo と `$HOME` の両方へ反映した上で commit します。

```bash
./dotfiles.zsh rollback .zshenv        # 1つ前のバージョンに戻す(既定 n=1)
./dotfiles.zsh rollback .zshenv 3      # 3つ前のバージョンに戻す
./dotfiles.zsh rollback .zshenv 1 -n   # dry-run: 戻す対象のコミットを確認するだけ
```

`$HOME` 側で直接変えた内容があっても、過去の版で上書きします(控えは残ります)。

シンボリックリンクは、リンク自体(指し先や、通常のファイルとの違い)を過去の版に戻します。リンク先のファイルの内容は変えません。`.Brewfile` はリンクなので、内容を戻すときは `./dotfiles.zsh rollback Brewfile` を使います。

> **Note** 対象パスは、`$HOME` からでもリポジトリの直下からでも指定できます。`n` は、そのファイルを変更したコミットを何個さかのぼるかです。未コミットの変更があるファイルは戻せません。改名より前の版にも戻せません。push はしないので、必要なら `git push` を実行してください。

### 孤立ファイルの削除(`dotfiles.zsh prune`)

`deploy` はコピーするだけで削除はしないため、リポジトリからファイルを削除しても `$HOME` には残ります。`prune` は、git の履歴で削除されたことのあるパスのうち、今のリポジトリに無く `$HOME` に残っているものを削除します。

```bash
./dotfiles.zsh prune -n   # dry-run: 削除対象を一覧表示するだけ
./dotfiles.zsh prune      # 実際に $HOME から削除する
```

> **Note** 「`$HOME` にあってリポジトリに無い」だけでは、個人のファイルと区別できないため、git の履歴で判定します。また、削除されたパスが今の `.gitignore` の除外に当たる場合は、対象にしません。誤って追跡してから外した実行時のデータ(zsh の履歴、認証情報のキャッシュなど)を消さないためです。そのため、ファイルと一緒に `.gitignore` の許可ルールも消すと、`prune` の対象外になります。許可ルールは、各 Mac で `prune` を実行してから消すか、残ったファイルを手で削除してください。削除をコミットしていないファイルは、対象になりません。

