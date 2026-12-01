@echo off
REM Corre UN modulo de la app en Chrome. Uso: CORRER_MODULO.bat finanzas
REM Modulos: cuentas localizacion lavanderia personal finanzas
REM          pedidos_cliente reparto afiliacion plataforma procesamiento
REM Sin nombre: corre la app completa.
cd /d "%~dp0"
if "%~1"=="" (
  flutter run -d chrome -t lib\main.dart
) else (
  flutter run -d chrome -t lib\main_%~1.dart
)
