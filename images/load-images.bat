@echo off
REM load-images.bat - Load container images from tar files (air-gapped environment)
REM This script works on Windows with Docker Desktop installed

setlocal

echo === Loading Container Images from Tar Files ===
echo.

set SAVED_DIR=saved

if not exist "%SAVED_DIR%" (
    echo ERROR: 'saved' directory not found.
    echo Ensure tar files are in .\%SAVED_DIR%\ directory.
    exit /b 1
)

set LOADED=0
set FAILED=0

for %%f in ("%SAVED_DIR%\*.tar") do (
    echo Loading: %%f
    docker load -i "%%f"
    if errorlevel 1 (
        echo ERROR: Failed to load %%f
        set /a FAILED+=1
    ) else (
        echo   OK Loaded: %%f
        set /a LOADED+=1
    )
    echo.
)

echo === Loading Summary ===
echo Loaded: !LOADED! image(s)
if !FAILED! gtr 0 (
    echo Failed: !FAILED!
)

echo.
echo Loaded images:
docker images | findstr /C:"envoy-gateway" /C:"redis" /C:"nginx-gateway" /C:"prometheus" /C:"grafana"

echo.
echo Next steps:
echo   1. Tag images for your private registry (if needed)
echo   2. Update image references in manifests if using private registry

endlocal