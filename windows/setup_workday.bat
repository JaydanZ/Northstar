@echo off
setlocal EnableDelayedExpansion
title Job watcher - career sites setup
rem Sets up a Windows scheduled task that checks the Workday and Phenom career sites every hour.
rem Only needed if config.json has "career_sites_run_on": "local" (otherwise GitHub does it).
rem Double-click to run. Safe to run again (it just updates the task).

cd /d "%~dp0.."
if not exist job_watcher.py (
  echo Couldn't find job_watcher.py. Keep this "windows" folder inside your job watcher folder.
  pause
  exit /b 1
)

rem --- Find Python. The windowless version is used, so nothing pops up every hour.
set "PYW="
for /f "delims=" %%P in ('where pythonw.exe 2^>nul') do if not defined PYW set "PYW=%%P"
if not defined PYW for /f "delims=" %%P in ('where pyw.exe 2^>nul') do if not defined PYW set "PYW=%%P"
if not defined PYW (
  echo Python isn't installed, or isn't on your PATH.
  echo Install it from https://www.python.org/downloads/ and tick "Add python.exe to PATH"
  echo on the first screen of the installer, then run this file again.
  pause
  exit /b 1
)
echo Using Python: !PYW!

rem --- Certificate fix: lets Python check secure (HTTPS) connections the way your browser does.
rem     Without it, Python on Windows can wrongly report 'certificate has expired'.
set "PYC="
for /f "delims=" %%P in ('where py.exe 2^>nul') do if not defined PYC set "PYC=%%P"
if not defined PYC for /f "delims=" %%P in ('where python.exe 2^>nul') do if not defined PYC set "PYC=%%P"
if not defined PYC set "PYC=!PYW!"
echo Installing the certificate fix...
"!PYC!" -m pip install --user --upgrade --quiet --disable-pip-version-check truststore
if errorlevel 1 (
  echo Couldn't install it automatically. Open Command Prompt and run:
  echo     py -m pip install --user truststore
  echo It needs Python 3.10 or newer.
) else (
  echo Certificate fix installed.
)

rem --- Your ntfy topic (same as the NTFY_TOPIC secret on GitHub). Saved only on this computer.
if exist ntfy_topic.txt (
  echo Using your saved ntfy topic from ntfy_topic.txt
) else (
  set "TOPIC="
  set /p "TOPIC=Paste your ntfy topic name and press Enter: "
  if "!TOPIC!"=="" (
    echo No topic entered.
    pause
    exit /b 1
  )
  > ntfy_topic.txt echo !TOPIC!
)

rem --- Where to fetch your latest settings and company list from
if not exist sync_url.txt (
  > sync_url.txt echo https://raw.githubusercontent.com/JaydanZ/northstar/main/
)
rem The repo was renamed from Job-Watcher to northstar: update an old saved address
findstr /c:"/Job-Watcher/" sync_url.txt >nul 2>nul && (
  > sync_url.txt echo https://raw.githubusercontent.com/JaydanZ/northstar/main/
)

rem --- Create (or update) the scheduled task
set "TASK=Job Watcher - Workday"
schtasks /Create /F /SC HOURLY /TN "%TASK%" /TR "\"!PYW!\" \"%CD%\job_watcher.py\" --local-workday" >nul
if errorlevel 1 (
  echo Couldn't create the scheduled task.
  pause
  exit /b 1
)
rem Also run on battery power, and catch up after the computer wakes from sleep
powershell -NoProfile -Command "$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 55); Set-ScheduledTask -TaskName '%TASK%' -Settings $s | Out-Null" 2>nul
if errorlevel 1 echo (Note: couldn't change the battery settings. On a laptop it may only run while plugged in.)

schtasks /Run /TN "%TASK%" >nul
echo.
echo Done. Workday and Phenom career sites will be checked every hour while you're signed in,
echo as long as config.json on GitHub has "career_sites_run_on": "local".
echo The first two checks quietly record the jobs already posted. Alerts start after that.
echo Open workday_log.txt in this folder to see what each check did.
echo.
pause
