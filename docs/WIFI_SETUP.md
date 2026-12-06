# Wi-Fi setup — ErgoCare ESP32 wearable

This guide configures the ESP32 band to send readings directly to the ErgoCare
backend over Wi-Fi. The USB bridge (`start_demo.bat`) and the simulator
(`start_demo.bat demo`) keep working; Wi-Fi mode is a third option.

## Requirements

- ESP32 wearable flashed with `firmware/ergocare_wearable/ergocare_wearable.ino`
- A **2.4 GHz** Wi-Fi network (the ESP32 cannot join 5 GHz networks)
- The laptop and the ESP32 on the **same network**
- Python virtualenv and `node_modules` already installed (see the main README)

## 1. Start ErgoCare in Wi-Fi mode

From the repository root:

```bat
start_demo.bat wifi
```

This starts:

- FastAPI on `0.0.0.0:8000` (reachable from other devices on the LAN)
- the website on `http://127.0.0.1:5173`, pointed at `http://127.0.0.1:8000`

It does **not** start the USB bridge or the demo simulator.

Find the laptop's Wi-Fi IPv4 address:

```powershell
ipconfig
```

Use the `IPv4 Address` under `Wireless LAN adapter Wi-Fi` (for example
`192.168.1.20`). If it shows `169.254.x.x`, the laptop is not connected to that
network properly.

Check the API from the laptop:

```powershell
Invoke-RestMethod http://<LAPTOP_WIFI_IP>:8000/health
```

Expected: `status ok`. If another device cannot reach it, allow inbound TCP
port `8000` in Windows Firewall for the current network profile (Private and/or
Public).

## 2. Configure the firmware

Copy the example file if `secrets.h` does not exist yet:

```bat
copy firmware\ergocare_wearable\secrets.example.h firmware\ergocare_wearable\secrets.h
```

Edit `firmware/ergocare_wearable/secrets.h` (this file is git-ignored):

```c
#define WIFI_SSID     "Your-2.4GHz-WiFi-Name"
#define WIFI_PASSWORD "Your-WiFi-Password"
#define BACKEND_URL   "http://<LAPTOP_WIFI_IP>:8000"
#define DEVICE_ID     "ERGO-01"
#define DEVICE_TOKEN  "<same as DEVICE_INGEST_TOKEN>"
```

| Setting | What to use |
|---|---|
| `WIFI_SSID` | Name of the 2.4 GHz network |
| `WIFI_PASSWORD` | Password for that network |
| `BACKEND_URL` | `http://` + laptop Wi-Fi IPv4 + `:8000` |
| `DEVICE_ID` | Device name shown in the app (keep `ERGO-01` unless you need another) |
| `DEVICE_TOKEN` | Must match `DEVICE_INGEST_TOKEN` in `ergo_ml_backend/.env` |

`DEVICE_TOKEN` is required because the backend enforces it. Generate a new one
locally if needed, then put the same value in both `secrets.h` and
`ergo_ml_backend/.env`:

```powershell
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

## 3. Compile and upload

### Arduino IDE

1. Install the **ESP32** board package and the
   **SparkFun MAX3010x Pulse and Proximity Sensor Library**.
2. Open `firmware/ergocare_wearable/ergocare_wearable.ino`.
3. Board: **ESP32 Dev Module**
4. Settings: Upload Speed `921600`, CPU `240 MHz`, Flash `80 MHz`, Flash Mode
   `QIO`, Flash Size `4 MB`, Partition Scheme `Default 4 MB with spiffs`.
5. Select the ESP32's COM port and click **Upload**.

### Arduino CLI

```powershell
arduino-cli compile --fqbn esp32:esp32:esp32 --output-dir build/ergocare_wearable firmware/ergocare_wearable
arduino-cli upload -p COM7 --fqbn esp32:esp32:esp32 --input-dir build/ergocare_wearable
```

Replace `COM7` with the port that appears when the ESP32 is plugged in. If
Arduino CLI stores its packages in a custom location, pass
`--config-file <path-to-arduino-cli.yaml>` to both commands.

After a successful upload the ESP32 reboots and connects to the configured
network. It can be unplugged from the laptop **only if** it has another power
source (power bank, charger, or battery).

## 4. Confirm it works

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/devices/status
```

Expected entry (updates every second):

```json
{ "device_id": "ERGO-01", "age_s": 0.5, "connected": true }
```

Then open `http://127.0.0.1:5173`, start a new assessment, and connect
**ERGO-01** on the connect screen.

## Troubleshooting

| Symptom | Check |
|---|---|
| ESP32 does not join Wi-Fi | SSID/password typo; network is 5 GHz, hidden, or uses a captive portal; router blocks new devices |
| Joins Wi-Fi but app never shows it | `BACKEND_URL` uses the wrong/stale laptop IP; backend not started with `start_demo.bat wifi`; Windows Firewall blocks port 8000 |
| Backend returns 401 | `DEVICE_TOKEN` in `secrets.h` does not match `DEVICE_INGEST_TOKEN` in `ergo_ml_backend/.env` |
| Device disappeared after a laptop restart | Laptop got a new DHCP address — update `BACKEND_URL` and reflash (or reserve the IP in the router) |
| Readings stop when USB is unplugged | The ESP32 is USB-powered; connect it to a power bank/charger |

## Switching to a different Wi-Fi network

1. Connect the laptop to the new 2.4 GHz network.
2. Run `ipconfig` and note the new Wi-Fi IPv4 address.
3. Update `WIFI_SSID`, `WIFI_PASSWORD`, and `BACKEND_URL` in `secrets.h`.
4. Recompile and upload.
5. Start `start_demo.bat wifi` and confirm `http://<new-laptop-ip>:8000/health`.

`secrets.h` and `ergo_ml_backend/.env` contain credentials and are git-ignored —
keep them local and never commit or share them.
