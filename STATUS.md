# STATUS (current state only; overwrite, don't append)

Updated: 2026-12-02

- Device: stock Android 13, firmware V1.0.0.167, bootloader UNLOCKED, data wiped.
- Backup of device firmware: NONE yet. No restore image exists for 167 (F4).
- Pulled so far: 6 Retroid APKs, /vendor/bin/getgameserver (pulled/).
- Tools ready: adb/fastboot, jadx, Ghidra 12.2, dtc; mtkclient (scratchpad venv).

## Now
1. mtkclient read-only dump of all partitions except userdata -> dumps/.

## Next
2. RE controller path: RsMapping dex (jadx) + librsinput.so (Ghidra). Answers C3/C5.
3. Check D6 (Treble/VNDK), S3 (signing).
4. Android 15 GSI; port or replace controls.
