@echo off
chcp 65001 >nul
title PVZ Roguelike - One-Click APK Builder
if "%~1"=="" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build_apk.ps1" -OpenFolder
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build_apk.ps1" %*
)
set "EXITCODE=%ERRORLEVEL%"
echo.
if not "%EXITCODE%"=="0" (
    echo [FAILED] APK build exited with code %EXITCODE%.
)
pause
exit /b %EXITCODE%
