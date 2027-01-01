@echo off
rem Builds the web version into the folder "app". GitHub Pages serves that folder
rem from the main branch, so it goes live when it is committed and pushed there.
rem First fill in web-settings.json: Part 5 of docs\setup-guide.md.
setlocal
cd /d "%~dp0.."
set PUB_CACHE=C:\dev\pub-cache
set SETTINGS=web-settings.json
if not "%~1"=="" set SETTINGS=%~1

findstr /c:".apps.googleusercontent.com" "%SETTINGS%" >nul
if errorlevel 1 (
  echo Put your Google client ID in %SETTINGS% first. See Part 5 of docs\setup-guide.md.
  exit /b 1
)

call C:\dev\flutter\bin\flutter.bat build web --release --no-web-resources-cdn --no-wasm-dry-run "--dart-define-from-file=%SETTINGS%"
if errorlevel 1 exit /b 1

if exist app rmdir /s /q app
rem Left out: files only for finding faults, and ways of drawing it does not use.
robocopy build\web app /e /njh /njs /ndl /nfl /np /xf *.symbols *.map skwasm* wimp* .last_build_id /xd webparagraph >nul
if errorlevel 8 exit /b 1

echo.
echo Ready: the folder "app". Commit it and push main to put it online.
exit /b 0
