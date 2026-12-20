@echo off
where matlab >nul 2>nul
if errorlevel 1 (
  echo Nie znaleziono programu MATLAB. Otworz MATLAB recznie i wpisz: przewodnik
  pause
  exit /b 1
)
echo Uruchamiam MATLAB, to potrwa do minuty...
start "" matlab -sd "%~dp0." -r "przewodnik"
