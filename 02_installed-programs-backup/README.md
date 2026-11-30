# installed-programs-backup.bat

インストール済みプログラムの一覧を、`winget` を用いて外付けSSD等の別ドライブにバックアップするバッチファイルです。
PC の入れ替えや再セットアップの際に、何を入れていたかの確認と、パッケージの一括再インストールに使えます。

## 機能概要

- バックアップ対象:
  - インストール済みプログラムの全一覧(`winget list`)
  - winget で再インストール可能なパッケージの一覧(`winget export`)
- 出力先: `D:\backup_installed_programs\<PCモデル名>\<ユーザー名>\`
  - PCモデル名の空白は `_` に置換します。
- 出力ファイル:

  | ファイル | 内容 | 用途 |
  |---|---|---|
  | `YYYYMMDD_winget-installed.txt` | `winget list` の出力(名前順) | 目視での確認、棚卸し |
  | `YYYYMMDD_winget-packages.json` | `winget export` の出力 | `winget import` での一括再インストール |

  > `winget list` は winget 管理外のプログラムも含めて表示します。一方、`winget export` が出力するのは、winget のソースで見つかったパッケージのみです。
- 世代管理: 種別ごとに新しい順で3世代を残し、それより古いファイルを削除します。
- ログ: バッチファイルを配置したフォルダ配下の `\log\YYYYMMDD_winget-backup.log`
  - 実行のたびに、ログディレクトリ内の更新日時が3日より古い `.log` を削除します。
- 1日1回制御: 成功した日付を `last_success.txt` に記録し、同じ日の2回目以降はスキップします。
  - スキップ時は何も実行せず、正常終了します。
  - 同日に再実行したい場合は `last_success.txt` を削除してください。同日分のファイルは同名で上書きされます。
  - 失敗した場合は日付を記録しないため、次回起動時に再試行されます。

## 動作環境

- Windows 10 / 11(PowerShell と `winget` が利用可能)
- コピー先の別ドライブ(既定では `D:`)が接続されていること

## セットアップ

```bash
# リポジトリのクローン
git clone https://github.com/BIONICLE0/Windows-Backup.git
cd Windows-Backup/02_installed-programs-backup
```

### 設定値の変更

スクリプト内の `:SetParams` で変更できます。

| 変数 | 既定値 | 意味 |
|---|---|---|
| `DST_ROOT` | `D:\backup_installed_programs` | 出力先のルート |
| `KEEP` | `3` | 残す世代数(ファイル種別ごと) |
| `LOGDIR` | スクリプトと同じ場所の `log` | ログ出力先 |
| `LOG_KEEP_DAYS` | `3` | ログの保持日数 |

## 使い方

### 手動実行

```bat
installed-programs-backup.bat
```

引数はありません。実行すると、そのままバックアップを行います。

### タスクスケジューラでの実行

```bat
rem ログイン2分後に実行するタスクを作成する
schtasks /create /tn "Backup Installed Programs" /tr "\"C:\path\to\installed-programs-backup.bat\"" /sc onlogon /delay 0002:00
```

`winget` はユーザーごとの環境で動作するため、ログオンしているユーザーのタスクとして登録してください。

### バックアップからの復元

`winget export` で出力した JSON から、パッケージを一括インストールできます。

```bat
winget import -i D:\backup_installed_programs\<PCモデル名>\<ユーザー名>\YYYYMMDD_winget-packages.json --accept-package-agreements --accept-source-agreements
```

## ディレクトリ構成

```text
02_installed-programs-backup/
├── installed-programs-backup.bat   # 本スクリプト
├── last_success.txt                # 最終成功日(自動生成)
├── log/                            # ログ出力先(自動生成)
└── README.md
```

出力先(バックアップ本体)は、スクリプトとは別のドライブに作成されます。

```text
D:\backup_installed_programs\
└── <PCモデル名>\
    └── <ユーザー名>\
        ├── 20261129_winget-installed.txt
        ├── 20261129_winget-packages.json
        └── ...(最大3世代)
```

## 動作仕様

### 処理の流れ

1. 今日の日付を取得(PowerShell 経由でロケール非依存)
2. `last_success.txt` の日付が今日と同じなら、実行済みとして正常終了
3. 設定値(出力先ルート、保持世代数、ログ出力先、ログ保持日数)を定義
4. 出力先ドライブの存在を確認し、PC モデル名から出力先ディレクトリを組み立てる(取得失敗時は中断)
5. 出力先・ログ出力先ディレクトリが無ければ作成
6. 更新日時が3日より古い `.log` を削除
7. `winget list` を実行し、標準出力を txt に保存(標準エラーはログへ)
8. `winget export` を実行し、JSON に保存(出力はすべてログへ)
9. 世代数を超えた古いバックアップを削除
10. `last_success.txt` に今日の日付を記録

手順7または8が失敗した場合は、その時点で異常終了し、日付は記録しません。

### 終了コード

| コード | 意味 |
|---|---|
| `0` | 正常終了、または本日実行済みでスキップ |
| `1` | 異常終了(日付・PCモデル名の取得失敗、出力先ドライブ未接続、`winget list` または `winget export` の失敗) |