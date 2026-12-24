@echo off
chcp 65001 >nul
rem UNIVERSE 360 실행 (Godot 4.7.2 필요). GODOT 환경 변수로 실행 파일 위치를 바꿀 수 있습니다.
if "%GODOT%"=="" set GODOT=C:\dev\_tools\godot.7.2\Godot_v4.7.2-stable_win64.exe
if not exist "%GODOT%" (
  echo Godot 실행 파일을 찾을 수 없습니다: %GODOT%
  echo GODOT 환경 변수에 Godot 4.7.2 실행 파일 경로를 넣어 주세요.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
