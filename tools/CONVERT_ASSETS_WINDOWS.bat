@echo off
setlocal
cd /d "%~dp0\.."
where python >nul 2>&1 || (echo Python is required. & pause & exit /b 2)
where gltf-transform >nul 2>&1 || (echo Install Node.js and run npm install -g @gltf-transform/cli & pause & exit /b 2)
where ktx >nul 2>&1 || echo Warning: KTX-Software may be required for texture conversion.
python tools\batch_prepare_assets.py --apply --limit 1
if errorlevel 1 (echo Pilot failed. Originals remain untouched. & pause & exit /b 1)
echo Pilot output is in asset_library\converted_review. Review before activation.
pause
