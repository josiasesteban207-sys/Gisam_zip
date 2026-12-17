@echo off
title GISAM - PRUEBAS REALES
color 0A
cd /d C:\Users\User\Documents\gisi\mobile
echo ==================================================
echo GISAM - ANALISIS FLUTTER
echo ==================================================
flutter analyze
echo.
echo ==================================================
echo GISAM - PRUEBAS FLUTTER
echo ==================================================
flutter test
echo.
echo ==================================================
echo GISAM - PRUEBAS BACKEND
echo ==================================================
cd /d C:\Users\User\Documents\gisi\backend
python -m pytest -q
echo.
echo FIN DE PRUEBAS. ESTA VENTANA SE MANTIENE ABIERTA.
pause
