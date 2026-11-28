@echo off
rem Double-click to start Glosslume on Windows: runs the local server in this window and opens the reader in your browser.
rem The first run creates .venv in this folder and installs the app (needs internet once). Press Ctrl+C to stop.
rem It only writes inside this folder, needs no administrator rights, and downloads nothing except the Python packages pip installs.
rem Keep this file ASCII with CRLF line endings. To get a desktop icon, make a shortcut to it; do not copy the file.
setlocal EnableExtensions DisableDelayedExpansion
rem Never run a program just because a file with that name sits in the current folder.
set "NoDefaultCurrentDirectoryInExePath=1"

cd /d "%~dp0"
if errorlevel 1 goto :no_folder
if not exist "pyproject.toml" goto :no_project

set "PORT=8780"
set "URL=http://127.0.0.1:%PORT%"
set "VPY=.venv\Scripts\python.exe"
set "STAMP=.venv\installed-pyproject.toml"

rem Already running? Just open it.
"%SystemRoot%\System32\curl.exe" -fs --max-time 2 "%URL%/api/state" 2>nul | "%SystemRoot%\System32\findstr.exe" /C:"version" >nul
if not errorlevel 1 goto :already_running
"%SystemRoot%\System32\netstat.exe" -ano -p tcp | "%SystemRoot%\System32\findstr.exe" /C:"127.0.0.1:%PORT% " | "%SystemRoot%\System32\findstr.exe" /C:"LISTENING" >nul
if not errorlevel 1 goto :port_busy

if not exist "%VPY%" goto :make_venv
"%VPY%" -c "import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)" >nul 2>&1
if errorlevel 1 goto :make_venv
goto :check_install

:make_venv
set "PY="
call :try_python py -3.13
call :try_python py -3.12
call :try_python py -3.11
call :try_python py -3
call :try_python python
if not defined PY goto :no_python
echo Creating the virtual environment with: %PY%
%PY% -m venv --clear .venv
if errorlevel 1 goto :venv_failed

:check_install
rem Install again only when the project definition changed since the last successful install.
"%SystemRoot%\System32\fc.exe" /b "pyproject.toml" "%STAMP%" >nul 2>&1
if not errorlevel 1 goto :start
echo Installing Glosslume. The first time needs internet and can take a few minutes...
"%VPY%" -m pip install -q --disable-pip-version-check -e ".[all]"
if errorlevel 1 goto :install_failed
copy /y "pyproject.toml" "%STAMP%" >nul

:start
echo Starting Glosslume at %URL%
echo To stop it, press Ctrl+C in this window before closing it, so the local model is shut down too.
"%VPY%" -m glosslume.cli serve --port %PORT% --open
if errorlevel 1 goto :server_failed
exit /b 0

:try_python
if defined PY exit /b 0
%* -c "import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)" >nul 2>&1
if not errorlevel 1 set "PY=%*"
exit /b 0

:already_running
echo Glosslume is already running: %URL%
start "" "%URL%"
exit /b 0

:no_folder
echo Could not open the Glosslume folder. If it is on a network share, copy it to a local drive first.
goto :fail
:no_project
echo pyproject.toml was not found next to this file. Run it from the Glosslume folder, or use a shortcut instead of a copy.
goto :fail
:port_busy
echo Port %PORT% is already used by another program. Close that program and try again.
goto :fail
:no_python
echo Python 3.11 or newer was not found. Install it from https://www.python.org/downloads/windows/ and run this file again.
goto :fail
:venv_failed
echo Could not create the virtual environment.
goto :fail
:install_failed
echo Installation failed. Check your internet connection and the messages above.
goto :fail
:server_failed
echo Glosslume stopped with an error. See the messages above.
goto :fail
:fail
echo.
pause
exit /b 1
