@echo off
setlocal
set "GODOT_EXE=%~dp0godot_4.7.2\Godot_v4.7.2-stable_win64.exe"
set "PROJECT_DIR=%~dp0..\project"

if not exist "%GODOT_EXE%" (
    echo [ERROR] Godot 4.7.2 not found at: %GODOT_EXE%
    pause
    exit /b 1
)

start "" "%GODOT_EXE%" --editor --path "%PROJECT_DIR%"
