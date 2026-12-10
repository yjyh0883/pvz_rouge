@echo off
setlocal
set "PROJECT=%~dp0..\.."
set "GODOT=%GODOT_BIN%"
if not defined GODOT set "GODOT=D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=godot_console"
call "%GODOT%" --headless --path "%PROJECT%" --fixed-fps 60 res://tools/tests/test_runner.tscn
exit /b %ERRORLEVEL%
