@echo off
setlocal
chcp 65001 >nul

rem ============================================================
rem  Main
rem ============================================================
set "SCRIPT_DIR=%~dp0"

call :GetToday
if errorlevel 1 exit /b 1

call :IsAlreadyDone && exit /b 0

call :SetParams
call :ResolveOutputDir
if errorlevel 1 exit /b 1

call :PrepareDirs
call :CleanOldLogs

call :log "===== START ====="

call :BackupList
if errorlevel 1 exit /b 1

call :BackupExport
if errorlevel 1 exit /b 1

call :PruneOldBackups
call :RecordSuccess

call :log "===== END ====="
exit /b 0


rem ============================================================
rem  Subroutines
rem ============================================================

rem --- 今日の日付を TODAY に設定(ロケール非依存)---
:GetToday
set "TODAY="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd"`) do set "TODAY=%%a"
if not defined TODAY (
    echo 日付を取得できませんでした。
    exit /b 1
)
exit /b 0

rem --- 今日すでに成功済みなら 0、未実行なら 1 を返す ---
:IsAlreadyDone
set "STAMP=%SCRIPT_DIR%last_success.txt"
set "LAST="
if exist "%STAMP%" set /p LAST=<"%STAMP%"
if "%LAST%"=="%TODAY%" exit /b 0
exit /b 1

rem --- 設定値の定義のみ ---
:SetParams
set "DST_ROOT=D:\backup_installed_programs"
set "KEEP=3"
set "LOGDIR=%SCRIPT_DIR%log"
set "LOG_KEEP_DAYS=3"
set "LOGFILE=%LOGDIR%\%TODAY%_winget-backup.log"
exit /b 0

rem --- コピー先ドライブ確認と OUT_DIR の組み立て ---
:ResolveOutputDir
if not exist "%DST_ROOT:~0,3%" (
    echo コピー先ドライブが見つかりません: %DST_ROOT:~0,3%
    exit /b 1
)

set "MODEL="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "(Get-CimInstance Win32_ComputerSystem).Model"`) do set "MODEL=%%a"
if not defined MODEL (
    echo PCモデル名を取得できませんでした。
    exit /b 1
)
set "MODEL_SAFE=%MODEL: =_%"
set "OUT_DIR=%DST_ROOT%\%MODEL_SAFE%\%USERNAME%\"
exit /b 0

rem --- 出力先・ログ出力先ディレクトリを作成 ---
:PrepareDirs
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%LOGDIR%" mkdir "%LOGDIR%"
exit /b 0

rem --- LOG_KEEP_DAYS 日より古い .log を削除 ---
:CleanOldLogs
forfiles /P "%LOGDIR%" /M "*.log" /D -%LOG_KEEP_DAYS% /C "cmd /c del @file" 2>nul
exit /b 0

rem --- winget list(標準出力は txt、標準エラーはログへ)---
:BackupList
winget list --sort name --ascending --no-progress > "%OUT_DIR%%TODAY%_winget-installed.txt" 2>> "%LOGFILE%"
set "RC=%errorlevel%"
call :log "winget list exit code: %RC%"
if not "%RC%"=="0" (
    call :log "[ERROR] winget list failed"
    exit /b 1
)
exit /b 0

rem --- winget export(出力はすべてログへ)---
:BackupExport
winget export -o "%OUT_DIR%%TODAY%_winget-packages.json" --accept-source-agreements >> "%LOGFILE%" 2>&1
set "RC=%errorlevel%"
call :log "winget export exit code: %RC%"
if not "%RC%"=="0" (
    call :log "[ERROR] winget export failed"
    exit /b 1
)
exit /b 0

rem --- 古い世代を削除(新しい順に KEEP 件を残す)---
:PruneOldBackups
call :Prune "winget-installed.txt"
call :Prune "winget-packages.json"
exit /b 0

rem --- 指定サフィックスのファイルについて、KEEP 件より古いものを削除 ---
:Prune
for /f "skip=%KEEP% delims=" %%f in ('dir /b /a-d /o-n "%OUT_DIR%????????_%~1" 2^>nul') do (
    call :log "delete old backup: %%f"
    del "%OUT_DIR%%%f"
)
exit /b 0

rem --- 成功したので今日の日付を記録 ---
:RecordSuccess
>"%STAMP%" echo %TODAY%
exit /b 0

rem --- 画面とログファイルに時刻付きで出力 ---
:log
echo [%date% %time%] %~1
>> "%LOGFILE%" echo [%date% %time%] %~1
exit /b 0