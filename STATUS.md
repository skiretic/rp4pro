# STATUS (current state only; overwrite, don't append)

Updated: 2026-12-02

- Device: stock Android 13 (fw V1.0.0.167), bootloader UNLOCKED, ROOTED (Magisk v31.1,
  patched boot_a). Root shell: `adb shell /debug_ramdisk/su -c ...`.
- Backup COMPLETE except userdata:
  - dumps/fw167-adb/: 61 partitions incl. super, lk, preloader (sda/sdb), sha256-verified.
  - dumps/fw167/: mtkclient copies; boot_a.bin there is the ORIGINAL (unpatched).
- Restore paths: fastboot (boot/vbmeta/etc.), mtkclient via BROM ("unprotected", needs
  --preloader; sessions short -> small partitions per session; rm .state first).
- Research running: research/mainline-gap.md (MT6891-Mainline vs RP4 Pro board).

- Constraint: no soldering / no opening the case (owner). Debug via on-screen fb console,
  pstore/ramoops (read back from stock), USB gadget serial once USB works.

## Now
1. Read panel/touch/controller hardware from dtbo_a + gap report.

## Next
2. RE controller path: RsMapping dex (jadx) + librsinput.so (Ghidra). C3/C5.
3. Decide track: mainline Linux (preferred) vs Android GSI.
