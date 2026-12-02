# Log — actions taken on the device and files

Newest last. Record anything that changes device state.

## 2026-12-02
- Inspected stock image `~/Downloads/RP4Pro_2024-06-28` (read-only).
- Installed adb/fastboot, dtc, jadx, libusb via Homebrew; mtkclient in scratchpad venv.
- Read device props over adb (stock, locked, firmware V1.0.0.167).
- `adb reboot bootloader`; `fastboot flashing unlock` ×2 → cancelled (Volume Down pressed).
- `fastboot flashing unlock` ×3 → confirmed → **bootloader unlocked** (`lks = 0`).
- `fastboot reboot` → device wiped userdata, booted stock Android 13 (orange state).
  User data loss accepted by owner (device unused).
- Re-enabled USB debugging.
- Pulled 6 Retroid APKs → `pulled/apk/`; `/vendor/bin/getgameserver` → `pulled/vendor/`.
- No writes to any partition besides the unlock itself.
- Moved working files from session scratchpad to `/Volumes/external2/rp4pro`.
