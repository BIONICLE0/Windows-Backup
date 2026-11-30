# file-backup.bat

外付けSSD等の別ドライブに、ユーザープロファイル(`%USERPROFILE%`)を、robocopyを用いてバックアップするバッチファイルです。

## 機能概要

- コピー元: `%USERPROFILE%`
- コピー先: `D:\backup_files\<PCモデル名>\<ユーザー名>`
- コピー除外対象: 
  - ディレクトリ(`/XD`): ログ出力先、`CrossDevice`、`AppData`
  - ファイル(`/XF`): `NTUSER.DAT`、`ntuser.dat.*`、`*.tmp`、`*.cache`
  > `AppData` を丸ごと除外しているため、アプリ設定等は本スクリプトではバックアップされません。
- ログ: バッチファイルを配置したフォルダ配下の`\log\YYYYMMDD_robocopy.log`
- 1日1回制御: 本番実行が成功した日付を `last_success.txt` に記録し、同じ日の2回目以降はスキップします。
  - スキップ時は `--execute` を付けても何も実行せず、正常終了します。
  - 同日に再実行したい場合は `last_success.txt` を削除してください。
  - dry-run では日付を記録しません。
  - 実行のたびに、ログディレクトリ内の更新日時が3日より古い `.log` を削除します。

## 動作環境

- Windows(cmd / PowerShell が利用可能)
- コピー先の別ドライブ(既定では `D:`)が接続されていること

## セットアップ

```bash
# リポジトリのクローン
git clone https://github.com/BIONICLE0/Windows-Backup.git
cd Windows-Backup/01_file-backup
```

## 使い方

### 手動実行
```bat
rem dry-run(コピーも削除もせず、結果をログに出力するのみ)
file-backup.bat

rem 本番実行
file-backup.bat --execute
```

### タスクスケジューラでの実行
```powershell
# ログインしてから2分後に実施するタスクを作成する
schtasks /create /tn "Backup File" /tr '"C:\path\to\file-backup.bat --execute"' /sc onlogon /delay 0002:00 /rl HIGHEST
```

## ディレクトリ構成
```bash
01_file-backup/
├── file-backup.bat   # 本スクリプト
├── last_success.txt   # 最終成功日(自動生成)
├──log/         # robocopy ログ出力先
└── README.md
```

## 動作仕様

### 処理の流れ

1. 引数を判定(`--execute` なら本番、無指定なら dry-run、それ以外はエラー)
2. 今日の日付を取得(PowerShell 経由でロケール非依存)
3. `last_success.txt` の日付が今日と同じなら、実行済みとして正常終了
4. 設定値(コピー元、コピー先ルート、ログ出力先、除外定義、ログ保持日数、robocopy オプション)を定義
5. コピー先ドライブの存在を確認し、PC モデル名からコピー先 `DST` とログファイル名を組み立てる(取得失敗時は中断)
6. コピー先・ログ出力先ディレクトリが無ければ作成
7. 更新日時が3日より古い `.log` を削除
8. robocopy を実行(dry-run 時は `/L` を付与)
9. 終了コードを判定(8以上ならエラー終了)
10. 本番実行(`--execute`)が成功した場合のみ、`last_success.txt` に今日の日付を記録

### robocopy オプション

| オプション | 意味 |
|---|---|
| `/MIR` | ミラーリング(コピー元に無いファイルはコピー先から削除) |
| `/XJ` | ジャンクションポイントをたどらない |
| `/ZB` | 再開可能モード、失敗時にバックアップモードへフォールバック |
| `/J` | バッファなし I/O(大きいファイル向け) |
| `/COPY:DAT` `/DCOPY:DAT` | データ・属性・タイムスタンプをコピー(ACL・所有者は対象外) |
| `/FFT` | FAT 系のタイムスタンプ精度(2秒)で比較 |
| `/R:1 /W:1` | リトライ1回、待機1秒 |
| `/BYTES` `/NP` | サイズをバイト表示、進捗%を非表示 |
| `/LOG+:` | ログへ追記 |
| `/L` | dry-run 時のみ付与(リスト出力のみ) |

### 終了コード

| コード | 意味 |
|---|---|
| `0` | 正常終了(robocopy の戻り値 0〜7、または本日実行済みでスキップ) |
| `1` | 異常終了(robocopy の戻り値 8 以上、不明な引数、コピー先ドライブ未接続、PCモデル名・日付の取得失敗) |