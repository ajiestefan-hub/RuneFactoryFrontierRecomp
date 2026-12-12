@echo off
rem Rune Factory: Frontier recomp - one-click build and play.
rem Double-click this file. First run builds everything (a while);
rem later runs go straight to the game.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1" %*
pause
