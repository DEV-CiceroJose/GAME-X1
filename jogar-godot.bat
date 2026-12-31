@echo off
rem Abre a versao Godot do Brecha neste PC
set GODOT=%USERPROFILE%\Ferramentas\godot-4.8\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Nao achei o Godot em %GODOT%
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0godot"
