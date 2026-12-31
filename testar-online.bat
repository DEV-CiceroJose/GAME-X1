@echo off
rem Abre o servidor online neste PC e dois jogos, cada um com uma conta so de teste, para testar a partida online
set GODOT=%USERPROFILE%\Ferramentas\godot-4.8\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Nao achei o Godot em %GODOT%
  pause
  exit /b 1
)
where node >nul 2>nul
if errorlevel 1 (
  echo Nao achei o Node.js, que roda o servidor.
  pause
  exit /b 1
)
set BRECHA_SERVIDOR=ws://127.0.0.1:5180/jogo
start "Servidor online do Brecha" /min /d "%~dp0" node online\servidor.js
"%SystemRoot%\System32\timeout.exe" /t 2 /nobreak >nul
start "" "%GODOT%" --path "%~dp0godot" --windowed --resolution 960x540 --position 0,60 -- --conta=1
start "" "%GODOT%" --path "%~dp0godot" --windowed --resolution 960x540 --position 960,60 -- --conta=2
