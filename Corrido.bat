@echo off
setlocal EnableExtensions
title GISAM - Aplicacion movil
cd /d "%~dp0"

echo ==========================================
echo       INICIANDO SISTEMA GISAM
echo ==========================================

echo [1/5] Iniciando emulador Android...
start "" cmd /c "flutter emulators --launch Pixel_10"

echo [2/5] Buscando un puerto libre para FastAPI...
for /f "usebackq delims=" %%P in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0backend\select_port.ps1"`) do set "GISAM_PORT=%%P"
if not defined GISAM_PORT (
    echo ERROR: No se pudo reservar un puerto dinamico.
    pause
    exit /b 1
)
echo Puerto asignado a esta sesion: %GISAM_PORT%

echo [3/5] Iniciando backend FastAPI...
start "GISAM Backend - puerto %GISAM_PORT%" /D "%~dp0backend" cmd /k "set GISAM_PORT=%GISAM_PORT%&& python -m uvicorn api:app --host 0.0.0.0 --port %GISAM_PORT%"

echo Esperando a que la API responda en el puerto %GISAM_PORT%...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$uri='http://127.0.0.1:%GISAM_PORT%/health'; $deadline=(Get-Date).AddSeconds(60); do { try { $r=Invoke-RestMethod -Uri $uri -TimeoutSec 2; if ($r.ok) { Write-Output ('API_OK version='+$r.version); exit 0 } } catch {}; Start-Sleep -Milliseconds 750 } while ((Get-Date) -lt $deadline); exit 1"
if errorlevel 1 (
    echo ERROR: FastAPI no respondio en 60 segundos en el puerto %GISAM_PORT%.
    echo Revisa la ventana GISAM Backend.
    pause
    exit /b 1
)

echo [4/5] API disponible. Preparando Flutter...
cd /d "%~dp0mobile"
flutter pub get
if errorlevel 1 (
    echo ERROR: No se pudieron instalar las dependencias Flutter.
    pause
    exit /b 1
)

echo [5/5] Conectando Flutter con el puerto dinamico %GISAM_PORT%...
flutter run --dart-define=GISAM_API_URL=http://10.0.2.2:%GISAM_PORT%

endlocal
