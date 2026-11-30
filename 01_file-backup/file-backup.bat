@echo off
chcp 65001 >nul
setlocal

rem ============================================================
rem  Main
rem ============================================================
set "SCRIPT_DIR=%~dp0"
set "SCRIPT_NAME=%~nx0"

call :ParseArgs %*
if errorlevel 1 exit /b 1

call :GetToday
if errorlevel 1 exit /b 1

call :IsAlreadyDone && exit /b 0

call :SetParams
call :ResolveDestination
if errorlevel 1 exit /b 1

call :PrepareDirs
call :CleanOldLogs
call :RunRobocopy
call :CheckResult
if errorlevel 1 exit /b 1

call :RecordSuccess
exit /b 0


rem ============================================================
rem  Subroutines
rem ============================================================

rem --- 引数解析: EXECUTE を設定(不明な引数はエラー)---
:ParseArgs
set "EXECUTE=0"
if /i "%~1"=="--execute" set "EXECUTE=1"
if not "%~1"=="" if /i not "%~1"=="--execute" (
    echo 不明な引数: %~1
    echo 使い方: %SCRIPT_NAME% [--execute]
    exit /b 1
)
exit /b 0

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
set "SRC=%USERPROFILE%"
set "DST_ROOT=D:\backup_files"
set "LOGDIR=%SCRIPT_DIR%log"
set "LOG_KEEP_DAYS=3"

set XD="%LOGDIR%" "%USERPROFILE%\CrossDevice" "%USERPROFILE%\AppData"
set "XF=NTUSER.DAT ntuser.dat.* *.tmp *.cache"

set "ROBO_OPTS=/MIR /XJ /ZB /J /COPY:DAT /DCOPY:DAT /FFT /R:1 /W:1 /BYTES /NP"
exit /b 0

rem --- コピー先ドライブ確認と DST / LOGFILENAME の組み立て ---
:ResolveDestination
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

set "DST=%DST_ROOT%\%MODEL_SAFE%\%USERNAME%"
set "LOGFILENAME=%LOGDIR%\%TODAY%_robocopy.log"
exit /b 0

rem --- コピー先・ログ出力先ディレクトリを作成 ---
:PrepareDirs
if not exist "%DST%" mkdir "%DST%"
if not exist "%LOGDIR%" mkdir "%LOGDIR%"
exit /b 0

rem --- LOG_KEEP_DAYS 日より古い .log を削除 ---
:CleanOldLogs
forfiles /P "%LOGDIR%" /M "*.log" /D -%LOG_KEEP_DAYS% /C "cmd /c del @file" 2>nul
exit /b 0

rem --- robocopy 実行(--execute 無しなら /L で dry-run)---
:RunRobocopy
set "OPTS=%ROBO_OPTS%"
if not "%EXECUTE%"=="1" set "OPTS=/L %OPTS%"

robocopy "%SRC%" "%DST%" %OPTS% /LOG+:"%LOGFILENAME%" /XD %XD% /XF %XF%
set "ROBO_RC=%ERRORLEVEL%"
exit /b 0

rem --- 終了コード 8 以上はエラー ---
:CheckResult
if %ROBO_RC% GEQ 8 (
    echo バックアップに失敗しました。ログを確認してください: %LOGFILENAME%
    exit /b 1
)
exit /b 0

rem --- 本番実行が成功したときだけ日付を記録 ---
:RecordSuccess
if "%EXECUTE%"=="1" >"%STAMP%" echo %TODAY%
exit /b 0