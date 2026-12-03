@echo off
cd /d "%~dp0"
echo.
echo  ============================================
echo    SOLZEN DELTA - elegir modo de prueba
echo  ============================================
echo.
echo   1. Abrir en la PC (navegador)
echo   2. Instalar y abrir en Android (ADB)
echo   3. Salir
echo.
set /p opcion=Elige 1, 2 o 3: 
if "%opcion%"=="1" call "%~dp0run_pc.bat"
if "%opcion%"=="2" call "%~dp0run_android.bat"
if "%opcion%"=="3" exit /b 0
