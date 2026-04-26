@echo off
REM pull-images.bat - Pull required container images for offline use
REM This script works on Windows with Docker Desktop installed

setlocal EnableDelayedExpansion

echo === Pulling Container Images for Offline Migration ===
echo.

set "IMAGES[0]=envoyproxy/gateway:v1.8.0-rc.0"
set "IMAGES[1]=redis:7.2-alpine"
set "IMAGES[2]=ghcr.io/nginx/nginx-gateway-fabric:nightly"
set "IMAGES[3]=prom/prometheus:v2.45.0"
set "IMAGES[4]=grafana/grafana:10.0.0"

for /L %%i in (0,1,4) do (
    set "image=!IMAGES[%%i]!"
    echo Pulling: !image!
    docker pull "!image!"
    if errorlevel 1 (
        echo ERROR: Failed to pull !image!
        exit /b 1
    )
    echo   OK Pulled: !image!
    echo.
)

echo === All images pulled successfully ===
echo.
echo Next step: save-images.bat to save images to tar files
echo.

endlocal