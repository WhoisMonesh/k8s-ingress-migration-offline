@echo off
REM save-images.bat - Save pulled images to tar files for offline transfer
REM This script works on Windows with Docker Desktop installed

setlocal EnableDelayedExpansion

echo === Saving Container Images to Tar Files ===
echo.

if not exist "saved" mkdir saved

set "IMAGES[0]=envoyproxy/gateway:v1.8.0-rc.0"
set "IMAGES[1]=redis:7.2-alpine"
set "IMAGES[2]=ghcr.io/nginx/nginx-gateway-fabric:nightly"
set "IMAGES[3]=prom/prometheus:v2.45.0"
set "IMAGES[4]=grafana/grafana:10.0.0"

for /L %%i in (0,1,4) do (
    set "image=!IMAGES[%%i]!"
    set "safe_name=!image::=-!"
    set "safe_name=!safe_name:/=-!"
    set "tar_file=saved\!safe_name!.tar"

    echo Saving: !image! -^> !tar_file!
    docker save -o "!tar_file!" "!image!"
    if errorlevel 1 (
        echo ERROR: Failed to save !image!
        exit /b 1
    )
    echo   OK Saved: !tar_file!
    echo.
)

echo === All images saved successfully ===
echo.
echo Image tar files are in: .\saved\
dir saved\

echo.
echo Next steps:
echo   1. Transfer 'saved' folder to air-gapped environment
echo   2. Use load-images.bat in the air-gapped environment

endlocal