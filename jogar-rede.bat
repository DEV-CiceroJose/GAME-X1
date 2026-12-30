@echo off
cd /d "%~dp0"
where node >nul 2>nul || (echo Instale o Node.js em nodejs.org para jogar. & pause & exit /b)
if not exist node_modules\ws call npm install --omit=dev
start "" http://localhost:5173
set HOST=0.0.0.0
node servidor.js
pause
