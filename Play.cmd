@echo off
setlocal
set "engine=%GODOT_CONSOLE_PATH%"
if defined engine if exist "%engine%" goto run
for %%G in (godot_console.exe godot4.exe godot.exe) do (
    if not "%%~$PATH:G"=="" (
        set "engine=%%~$PATH:G"
        goto run
    )
)
set "engine=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
if exist "%engine%" goto run
echo Cannot find Godot 4.8. Set GODOT_CONSOLE_PATH to the Godot console executable.
goto failed

:run
echo Refreshing project assets...
"%engine%" --headless --path "%~dp0." --import
if errorlevel 1 goto failed
"%engine%" --path "%~dp0." %*
if errorlevel 1 goto failed
exit /b 0

:failed
echo Table Tennis could not start. Check the messages above.
if "%~1"=="" pause
exit /b 1
