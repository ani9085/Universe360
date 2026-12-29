@echo off
rem Dear Universe launcher. Needs Godot 4.7.2. Set the GODOT environment variable to override the engine path.
if "%GODOT%"=="" set "GODOT=C:\dev\_tools\godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found: %GODOT%
  echo Set the GODOT environment variable to your Godot 4.7.2 executable.
  pause
  exit /b 1
)
start "Dear Universe" "%GODOT%" --path "%~dp0."
