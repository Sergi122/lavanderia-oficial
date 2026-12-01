@echo off
chcp 65001 >nul
title Actualizar app Lavanderia (codigo completo)
rem Ruta corta (sin espacios) para que Flutter no falle con usuarios tipo "Luis Dorado"
for %%I in ("%USERPROFILE%") do set "UP=%%~sI"
set "DEST=%UP%\lavanderia-v3"
set "ZIP=%TEMP%\app-completa.zip"
set "TMPD=%TEMP%\app-completa"

echo [1/4] Bajando el codigo completo desde GitHub...
curl -L --fail -o "%ZIP%" https://github.com/Sergi122/lavanderia-oficial/archive/refs/heads/app-completa.zip || goto error

echo [2/4] Descomprimiendo...
if exist "%TMPD%" rmdir /s /q "%TMPD%"
mkdir "%TMPD%"
tar -xf "%ZIP%" -C "%TMPD%" || goto error

echo [3/4] Reemplazando %DEST% ...
if exist "%DEST%" rmdir /s /q "%DEST%"
move "%TMPD%\lavanderia-oficial-app-completa" "%DEST%" >nul || goto error

rem Buscar el Flutter que ya tienen instalado (no se vuelve a instalar)
set "F="
if exist "%UP%\flutter-sdk\bin\flutter.bat" set "F=%UP%\flutter-sdk\bin\flutter.bat"
if not defined F if exist "C:\flutter\bin\flutter.bat" set "F=C:\flutter\bin\flutter.bat"
if not defined F set "F=flutter"

echo [4/4] Descargando paquetes (flutter pub get)...
cd /d "%DEST%\laundry_app"
call "%F%" pub get || goto error

rem Boton en el escritorio para abrir la app completa en Chrome
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "ESC=%%D"
(
  echo @echo off
  echo cd /d "%DEST%\laundry_app"
  echo call "%F%" run -d chrome --web-port 8090
  echo pause
) > "%ESC%\CORRER_APP_COMPLETA.bat"

echo.
echo LISTO. El codigo completo esta en %DEST%
echo Para abrir la app: doble clic en CORRER_APP_COMPLETA.bat del escritorio.
pause
exit /b 0

:error
echo.
echo Hubo un error. Manda captura de esta ventana a Sergio.
pause
exit /b 1
