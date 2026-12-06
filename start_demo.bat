@echo off
REM ============================================================================
REM  ErgoCare - start everything for a demo (Windows). Double-click, or:
REM     start_demo.bat          real wearable (ESP32 on USB)
REM     start_demo.bat demo     DEMO MODE - simulated wearable "DEMO-01"
REM     start_demo.bat wifi     WI-FI MODE - ESP32 posts straight to the API;
REM                             no USB bridge and no simulator are started
REM  Opens the backend and app windows, plus a wearable window for USB/demo
REM  mode, and then the browser. Close those windows to stop. Everything runs
REM  locally - only Wi-Fi mode needs the laptop and ESP32 on the same network
REM  (voice recognition in Chrome still needs internet).
REM ============================================================================
cd /d "%~dp0"
set "ROOT=%~dp0"
set "PY=%ROOT%ergo_ml_backend\.venv\Scripts\python.exe"

if not exist "%PY%" (
  echo [!] Backend is not set up yet. See README.md - "Setup", step 1.
  pause
  exit /b 1
)
if not exist "%ROOT%node_modules" (
  echo [!] App is not set up yet. Run:  npm install   ^(see README.md^)
  pause
  exit /b 1
)

REM /d sets each window's folder - the backend must run inside ergo_ml_backend
REM because its database, uploads and .env live there.
REM
REM --host 0.0.0.0 is required for the ESP32 over Wi-Fi: bound to the default
REM localhost the firmware cannot reach the backend from another device. It does
REM expose the API on the LAN, so only use it on a network you trust.
REM The web app itself still talks to the API over loopback (VITE_API_BASE).
set "VITE_API_BASE=http://127.0.0.1:8000"
echo Starting ErgoCare backend...
start "ErgoCare backend" /d "%ROOT%ergo_ml_backend" cmd /k ""%PY%" -m uvicorn app.main:app --host 0.0.0.0 --port 8000"

echo Starting ErgoCare app...
start "ErgoCare app" /d "%ROOT%" cmd /k "npm run dev -- --host 127.0.0.1 --port 5173"

REM Both device senders read DEVICE_INGEST_TOKEN from ergo_ml_backend\.env
REM themselves, so a configured token is forwarded automatically.
set "LAN_IP="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-NetIPAddress -InterfaceAlias 'Wi-Fi' -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 -ExpandProperty IPAddress"`) do set "LAN_IP=%%i"
if /i "%~1"=="demo" (
  echo Starting DEMO wearable simulator ^(DEMO-01^)...
  start "ErgoCare DEMO wearable" /d "%ROOT%firmware" cmd /k ""%PY%" demo_simulator.py"
) else if /i "%~1"=="wifi" (
  REM The ESP32 sends readings itself, so no USB bridge or simulator here.
  if not exist "%ROOT%firmware\ergocare_wearable\secrets.h" (
    echo [!] firmware\ergocare_wearable\secrets.h is missing.
    echo     Copy secrets.example.h to secrets.h and fill in the 2.4 GHz Wi-Fi
    echo     name/password plus this laptop's address ^(see README.md^).
  )
  echo WI-FI MODE - USB bridge and simulator are NOT started.
  if defined LAN_IP (
    echo Backend reachable from devices on this network at: http://%LAN_IP%:8000
    echo Set BACKEND_URL in secrets.h to that address, then flash the ESP32.
  ) else (
    echo [!] No Wi-Fi IPv4 address found - connect the laptop to the same
    echo     2.4 GHz network the ESP32 will use.
  )
) else (
  echo Starting USB bridge for the ESP32 wearable...
  start "ErgoCare wearable (USB)" /d "%ROOT%firmware" cmd /k ""%PY%" usb_bridge.py"
)

echo Waiting for the servers...
ping -n 9 127.0.0.1 >nul
start "" "http://localhost:5173"
echo Done. ErgoCare is open in your browser.
