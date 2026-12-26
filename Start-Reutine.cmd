@echo off
setlocal
set "REUTINE_GODOT=C:\ChasPrograms\Godot_v4.8-stable_win64.exe"
if defined GODOT_EXE set "REUTINE_GODOT=%GODOT_EXE%"
if not exist "%REUTINE_GODOT%" (
  echo Godot 4.8 was not found. Import project.godot in Godot,
  echo or set GODOT_EXE to the full path of the Godot executable.
  pause
  exit /b 1
)
start "" "%REUTINE_GODOT%" --path "%~dp0."
