# ErgoCare AI

### 🎬 [Watch the video demo](https://drive.google.com/file/d/14X7rOB4qwmAodeaaF95S1YOx9dwb4tKK/view?usp=sharing)

**Ergonomic screening that combines what people report with baseline-relative heart-rate and skin-response signals.**

ErgoCare pairs a 40-question ergonomic assessment (typed or spoken, in **English, हिन्दी or ಕನ್ನಡ**) with a low-cost ESP32 wearable that measures **heart rate and skin response** while the person answers. Those signals can be combined with the questionnaire in the **ErgoCare Index**. The band-worn MPU6050 reports movement and orientation changes of the band arm only; it does not measure back posture, the answering-hand wrist, or whole-body activity.

> ErgoCare is a **screening tool, not a medical diagnosis.**

Built for **Hack for Social Cause · VBYLD 2027** — theme *Healthcare, Wellbeing & Service Delivery*.

**Team Upright** — Harshdeep Sharma (Team Lead · Hardware & Firmware) · Alex Jilson (Backend & AI) · Shrayana KS (Frontend, UX & Languages)

| Document | What's in it |
|---|---|
| [Setup](#setup) · [Environment variables](#environment-variables) | Install and run on a laptop, every setting explained |
| [Technical Design Document](docs/TECHNICAL_DESIGN.md) | Architecture diagrams, API, data model, scoring rules, AI matcher, security |
| [Test cases and results](docs/TEST_CASES.md) | 9 automated suites + end-to-end replay, incl. **500-answer** and **500-participant** tests |
| [Sample data](sample_data/README.md) | Simulated wearable session, answer sets, 100 + 500 voice-answer test cases, 500 simulated participants |
| [LICENSE](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) | MIT |

**Tested at a glance** — AI answer matcher: **492 / 500** answers in English, Hindi and Kannada (98.4%; 87.8% on its first, unseen run) · **500 / 500** simulated participants pass every scoring-rule check · 9 automated test suites + an end-to-end replay, all passing ([results](docs/TEST_CASES.md)).

<sub>Older wearable screenshots in `docs/screenshots/` show the superseded collar-based posture prototype and are not representative of current wrist-band readings.</sub>

---

## What it does

| | Feature |
|---|---|
| ⌚ | **Band-wrist motion observations** — orientation change and motion from the wrist wearing the band; never presented as torso posture or sedentary-time measurement |
| 💧 | **Stress from the body** — skin response (GSR) and heart rate (MAX30102) compared with *your own* 60-second resting baseline |
| 📝 | **40-question assessment** across workload, eyes, posture, movement, pain and recovery — typed or spoken |
| 🗣 | **Understands spoken answers** — "my eyes are really tired by evening" → *Very tired*; Hindi or Kannada in their own script or in English letters ("Ek Ghanta" → *1 hour*), shown as "Understood as…" for the person to confirm |
| 🌐 | **English, Hindi, Kannada** — questions, options and voice input |
| ⭐ | **ErgoCare Index** = 60% questionnaire + 40% baseline-relative heart-rate / skin-response score, plus **Hidden stress** insights |
| 📄 | **Report and PDF** with heart-rate, skin-response and band-wrist orientation graphs |
| 🔐 | **Consent, admin login, CSV export** for college health centres / camps |

## How it works

```mermaid
flowchart LR
  subgraph Wearable["ESP32 wearable"]
    P[MAX30102 pulse] --> E[ESP32 firmware]
    G[GSR sensor] --> E
    M[MPU6050 motion] --> E
  end
  E -- "USB, 1 JSON reading/s" --> B[usb_bridge.py]
  E -. "Wi-Fi (optional)" .-> API
  B -- HTTP --> API[FastAPI backend]
  API --> DB[(SQLite)]
  W[Web app] <-- "answers, live readings, warnings" --> API
  API --> R[Report + PDF]
```
Full architecture, sequence and data-model diagrams: [Technical Design Document](docs/TECHNICAL_DESIGN.md) (PNG copies in [`docs/diagrams/`](docs/diagrams/)).

1. **Choose hands and connect** — select the hand you will answer with; wear the band on the opposite wrist. The app checks finger / electrode / sensor contact.
2. **60-second baseline** — resting heart rate and skin response are recorded; the band-wearing wrist's starting orientation is saved as neutral.
3. **Questions** — answers are saved one by one while a live panel shows heart rate, stress level and movement/orientation of the band arm. Stress warnings are based on the heart-rate / skin-response baseline.
4. **Report** — questionnaire scores, body-signal scores, the ErgoCare Index, insights, graphs and a PDF.

### Scoring (transparent rules — every number can be explained)

| Score | Rule |
|---|---|
| Stress | share of time at *high* stress + ½ × share at *elevated* (GSR +15% / +30%, or heart rate +10 / +20 BPM above your baseline) |
| Band-wrist motion | Orientation change and moving/still readings are descriptive only; they are not posture or inactivity scores |
| Body-signal score | Stress score, only when usable heart-rate or skin-response data is available |
| **ErgoCare Index** | **60% questionnaire + 40% body-signal score**; omitted when no usable stress signal is captured |

The questionnaire score and all thresholds are hand-set expert rules (see `ergo_ml_backend/app/domain/`), not a trained model. The machine-learning part is the answer matcher (next section).

### Understanding free-form answers

Spoken answers rarely match an option word-for-word. A layered matcher (`app/domain/answer_matcher.py`) uses rules (numbers, yes/no, quantities, frequency and intensity words, Hindi/Kannada keyword glossary) and a **MiniLM sentence-embedding model** (via FastEmbed/ONNX, runs locally, ~90 MB). Measured with `scripts/eval_matcher.py`:

| Test set | Old exact-match | Rules only | Rules + MiniLM |
|---|---|---|---|
| Development (50 English answers) | 0% | 94% | 96% |
| Held-out (20 English answers) | 0% | 100% | 100% |
| Hindi / Kannada (30 answers, own script and romanised, e.g. "Ek Ghanta") | 0% | 100% | — (rules + glossary only) |
| **500 answers** — English, Hindi, Kannada, script + romanised ([details](docs/TEST_CASES.md#500-sample-tests)) | — | — | **98.4%** (first run before fixes: 87.8%) |

The held-out set scored 70%, then 85%, the first times it was run; the general fixes it prompted brought it to 100%, so it is no longer truly unseen. **70–85% is the honest range** on new phrasing until a fresh test set is collected — which is why the person always confirms the option on screen.

---

## Setup

**Needs:** Python 3.10+, Node.js 22.12+ (Node 24 LTS recommended for Vite 8), Chrome or Edge, and the Arduino IDE only if you flash the ESP32. No hardware? Use demo mode (step 4).

### Windows local launcher

From the repository root, install the frontend and backend dependencies once:

```powershell
npm ci
python -m venv ergo_ml_backend/.venv
./ergo_ml_backend/.venv/Scripts/python.exe -m pip install -r ergo_ml_backend/requirements-dev.txt
./ergo_ml_backend/.venv/Scripts/python.exe ergo_ml_backend/scripts/prepare_voice_model.py
```

Then double-click `Open-ErgoCare.bat`. The launcher generates ignored local
configuration with unique secrets when no backend `.env` exists, starts both
servers on available loopback ports, and opens the app. New local admin
credentials are written to `LOCAL_ACCESS.txt`; never commit or share that file.
Existing `.env` files are preserved, so keep using their configured credentials.
Run `Stop-Local.ps1` to stop only the processes tracked by the launcher.

Voice clips can also be attached. When browser recognition supplies no text,
the backend transcribes locally with multilingual Whisper (`base`, CPU int8).
Prepare its model before the demo (initial download about 145 MB). Review the
transcript and confirm the matched option before saving. Clips are limited to
120 seconds. Errors preserve input for retry; reports require all 40 answers.
Optional backend settings: `WHISPER_MODEL` and `VOICE_MODEL_CACHE`.

Run `./ergo_ml_backend/.venv/Scripts/python.exe ergo_ml_backend/scripts/verify_handoff.py`
for the focused 12-suite verification. Browser recognition can require internet;
local Whisper works after model preparation.

See [local verification notes](docs/LOCAL_HANDOFF.md) and the
[team integration checklist](docs/TEAM_INTEGRATION.md) before integration.

### Manual setup

**1. Get the code**
```bat
git clone https://github.com/Harshxox/VBYLD-2027.git
cd VBYLD-2027
```

**2. Backend (FastAPI)**
```bat
cd ergo_ml_backend
python -m venv .venv
.venv\Scripts\pip install -r requirements.txt pyserial
copy .env.example .env
REM edit .env - at least ADMIN_USERNAME, ADMIN_PASSWORD (long, random) and ADMIN_SECRET
REM optional: DEVICE_INGEST_TOKEN  (python -c "import secrets; print(secrets.token_urlsafe(32))")
cd ..
```
macOS / Linux: `python3 -m venv .venv`, `.venv/bin/pip install -r requirements.txt pyserial`, `cp .env.example .env`.

**3. Web app**
```bat
npm install
```

**4. Run everything (Windows, one click)**
```bat
start_demo.bat          &REM ESP32 plugged in via USB
start_demo.bat demo     &REM DEMO MODE: simulated wearable "DEMO-01", no hardware
start_demo.bat wifi     &REM WI-FI MODE: ESP32 posts straight to the API (no USB bridge/simulator)
```
It opens the backend and app windows (plus a wearable window in USB/demo mode) and then **http://localhost:5173**. Everything runs on the laptop — no Wi-Fi needed except in Wi-Fi mode, where the ESP32 and laptop must share a 2.4 GHz network (the browser's voice recognition does need internet; typing works offline). For the complete Wi-Fi walkthrough, see [docs/WIFI_SETUP.md](docs/WIFI_SETUP.md). On its first start the backend downloads the ~90 MB answer-matcher model in the background (internet needed once; until then matching uses the rules only).

**5. Check it works** — `cd ergo_ml_backend` then `.venv\Scripts\python scripts\verify_scoring.py` (expects `27/27`). Full list: [docs/TEST_CASES.md](docs/TEST_CASES.md).

<details>
<summary>Running the parts by hand</summary>

```bat
REM backend (must run inside ergo_ml_backend)
cd ergo_ml_backend && .venv\Scripts\python -m uvicorn app.main:app --port 8000
REM web app
npm run dev
REM wearable over USB (or demo_simulator.py instead)
ergo_ml_backend\.venv\Scripts\python firmware\usb_bridge.py
```
API docs: http://127.0.0.1:8000/docs
</details>

## Environment variables

**Backend** — `ergo_ml_backend/.env` (copy from [`.env.example`](ergo_ml_backend/.env.example)). Real environment variables win over the file, so on Render the dashboard values are used.

| Variable | Required? | Default | What it does |
|---|---|---|---|
| `ADMIN_USERNAME` | yes | `admin` | Admin login name |
| `ADMIN_PASSWORD` | yes* | — (admin login disabled) | Admin password. *Or set `ADMIN_PASSWORD_HASH` instead |
| `ADMIN_PASSWORD_HASH` | no | — | PBKDF2 hash `pbkdf2_sha256$<iterations>$<salt_hex>$<hash_hex>`; takes precedence over `ADMIN_PASSWORD` |
| `ADMIN_SECRET` | recommended | random at each start (logins reset on restart) | Signs admin login tokens |
| `ADMIN_TOKEN_HOURS` | no | `8` | How long an admin login stays valid |
| `ADMIN_API_TOKEN` | no | — (disabled) | Static token for scripts (`X-Admin-Token` header) |
| `DEVICE_INGEST_TOKEN` | **yes on any network** | — (ingest open) | Secret the wearable sends as `X-Device-Token`; must equal `DEVICE_TOKEN` in the firmware's `secrets.h`. `usb_bridge.py` and `demo_simulator.py` read it from `.env` automatically |
| `ALLOWED_ORIGINS` | **yes in production** | local dev origins (`localhost:5173`, `:4173`, `:8000`) | Comma-separated web app origins allowed by CORS; `*` is refused; the server will not start on Render without it |
| `DATABASE_URL` | no | `sqlite:///./ergocare.db` | Database (Postgres needs a driver, e.g. `psycopg2-binary`) |
| `AUDIO_UPLOAD_DIR` | no | `./uploads/audio` | Where voice clips are stored |
| `MAX_AUDIO_MB` | no | `10` | Largest voice clip accepted |
| `MIN_FREE_MB` | no | `500` | Uploads refused when free disk space is below this |
| `SENSOR_RETENTION_S` | no | `21600` (6 h) | Wearable readings older than this are deleted; `0` keeps everything |
| `MATCHER_MODEL` | no | `sentence-transformers/all-MiniLM-L6-v2` | Sentence-embedding model for the answer matcher |
| `MATCHER_CACHE_DIR` | no | `ergo_ml_backend/models_cache` | Where the model is downloaded |
| `RENDER` / `PRODUCTION` | set by host | — | When set, `ALLOWED_ORIGINS` becomes mandatory |

**Web app** — `.env` in the project root (copy from [`.env.example`](.env.example)), or the Vercel dashboard:

| Variable | Default | What it does |
|---|---|---|
| `VITE_API_BASE` | `http://127.0.0.1:8000` | URL of the backend, baked in at build time |

**Wearable** — `firmware/ergocare_wearable/secrets.h` (copy from `secrets.example.h`, git-ignored; only needed for Wi-Fi or a device token):

| Setting | What it does |
|---|---|
| `WIFI_SSID`, `WIFI_PASSWORD` | 2.4 GHz network (leave empty for USB-only) |
| `BACKEND_URL` | Laptop/backend address, e.g. `http://192.168.1.20:8000` |
| `DEVICE_ID` | Device name shown in the app (default `ERGO-01`) |
| `DEVICE_TOKEN` | Same value as the backend's `DEVICE_INGEST_TOKEN` |

### Flashing the ESP32

1. Arduino IDE → board **ESP32 Dev Module**; library **SparkFun MAX3010x Pulse and Proximity Sensor**.
2. Open `firmware/ergocare_wearable/ergocare_wearable.ino` and upload.
3. Check the sensors: `ergo_ml_backend\.venv\Scripts\python firmware\serial_monitor.py`

Wi-Fi is optional: copy `secrets.example.h` to `secrets.h` (git-ignored) and fill in a 2.4 GHz network and the laptop's address.

## Hardware

| Part | Purpose | Approx. cost* |
|---|---|---|
| ESP32 DevKit (CP2102 USB) | microcontroller | ₹350–450 |
| MAX30102 / HW-058 | pulse (heart rate) | ₹150–250 |
| MPU6050 | band-wrist orientation change + movement | ₹150–200 |
| GSR module + finger electrodes | skin response (stress) | ₹300–600 |
| Wires, band, clip | mounting | ₹100–200 |
| **Total** | | **≈ ₹1,000–1,700** |

*Approximate Indian retail prices — replace with your actual bill of materials.

| Sensor pin | ESP32 pin |
|---|---|
| MAX30102 VIN / GND / SDA / SCL | 3V3 / GND / GPIO21 / GPIO22 (I²C 0x57) |
| MPU6050 VCC / GND / SDA / SCL | 3V3 / GND / GPIO21 / GPIO22 (I²C 0x68, shared bus) |
| GSR VCC / GND / SIG | 3V3 / GND / GPIO34 (ADC1 — works with Wi-Fi on) |

Power the GSR module from **3.3 V** so its output never exceeds the ESP32's 3.3 V input. Mount the MPU6050 securely inside the wrist band and wear the band on the wrist opposite the hand used to answer. At setup, choose the answering hand; for example, right-hand answers mean the band goes on the left wrist. Keep the band arm relaxed during the baseline. This sensor only measures that wrist's orientation and movement; it cannot measure torso posture or the answering wrist. Place a fingertip gently on the MAX30102 and touch both GSR electrodes as instructed by the connect screen.

## Testing

Latest results (26 Oct 2026, re-run on a fresh copy of this repository) — details and how to run each one in [docs/TEST_CASES.md](docs/TEST_CASES.md):

| Suite | Result |
|---|---|
| `verify_scoring.py` — scoring rules | 27 / 27 |
| `verify_frontend_parity.py` — web app scores = server scores | 206 / 206 values match |
| `verify_sensor_security.py` — wearable security, data integrity | 36 / 36 |
| `verify_pdf_indic.py` — Hindi + Kannada in the PDF | pass |
| `smoke_wearable.py` — full wearable session over HTTP | 30 / 30 |
| `eval_matcher.py` — AI answer matcher | 48/50 English · 20/20 held-out · 30/30 Hindi/Kannada |
| `eval_matcher_500.py` — **500** answers in 3 languages | 492/500 (98.4%) · first run 439/500 (87.8%) |
| `eval_500_participants.py` — **500** simulated participants through the scoring engine | 500/500 pass all rule checks · detection 100% on clear cases |
| `verify_wearable.py` — live band checks | 22 / 23 without the band (only "band is sending" fails) |
| `sample_data/run_sample_session.py` — end-to-end replay of the sample data | 16 / 16 |

## Privacy and security

- **Consent is required** (enforced by the server) and recorded with its version and time; the form explains what is stored and why.
- **Admin access** uses a server-side login (`ADMIN_USERNAME` / `ADMIN_PASSWORD` in `.env` or the hosting dashboard) with expiring tokens and lock-out after 5 failed attempts. No passwords or tokens are in the web page.
- Admins can delete a person's data (answers, audio, sensor readings, consent) on request.
- `.env`, the database, audio uploads, Wi-Fi secrets and downloaded models are git-ignored.

## Deploying

- **Backend (Render):** `render.yaml` — set `ADMIN_USERNAME`, `ADMIN_PASSWORD` and `DEVICE_INGEST_TOKEN` in the dashboard (`ADMIN_SECRET` is generated); set `ALLOWED_ORIGINS` to the web app's URL.
- **Web app (Vercel):** `npm run build`; set `VITE_API_BASE` to the backend URL.

## Project structure

```
index.html                 web app (screens, live panel, report, admin)
public/i18n.js             Hindi + Kannada text
public/vendor/             Chart.js, Three.js (served locally - works offline)
start_demo.bat             one-click start (add "demo" for the simulator)
firmware/                  ESP32 firmware, USB bridge, demo simulator, serial monitor
ergo_ml_backend/app/
  api/routes/              sessions, answers, reports (PDF), sensors, questions, admin
  domain/                  scoring, wearable scoring, answer matcher, Hindi/Kannada glossary
  models/                  database tables
ergo_ml_backend/scripts/   test suites (verify_*.py, smoke_wearable.py, eval_matcher*.py, eval_500_participants.py)
sample_data/               sample session, answer sets, 100 + 500 voice answers, 500 participants, replay test
docs/                      TECHNICAL_DESIGN.md, TEST_CASES.md, diagrams/, screenshots/, submission kit
```

## Limitations and next steps

- Low-cost sensors, not medical devices; thresholds are sensible defaults, **not yet validated** against clinical measurements. Next: a pilot comparing ErgoCare with physiotherapist assessments.
- Scoring rules are hand-set; a trained model needs labelled outcome data from a larger pilot.
- Hindi/Kannada translations and voice matching need native-speaker review (all 500-answer tests are synthetic); the PDF prints Hindi/Kannada answers, but report headings are in English.
- Voice recognition uses the browser (needs internet); on-device speech recognition is future work.

## License

ErgoCare's code is released under the [MIT License](LICENSE) © 2026 Team Upright. Bundled libraries and fonts keep their own licenses — see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
