# STATUS (current state only; overwrite, don't append)

Updated: 2026-12-02

- Device: stock Android 13, firmware V1.0.0.167, bootloader UNLOCKED, data wiped.
- Backup (dumps/fw167, mtkclient read-only):
  saved: nvram, nvdata, nvcfg, proinfo, protect1/2, misc, para, expdb, gpt(+backup),
         boot_a (verified = running), vbmeta_a, init_boot_a (empty).
  missing: super, lk_a/b, vbmeta_system/vendor, seccfg, frp, dtbo, preloader, *_b, others.
- mtkclient sessions die after a short timer (D12/D13) -> big partitions need another way.

## Now
1. Root: Magisk-patch boot_a, `fastboot flash boot_a` (device WRITE: needs owner go).
2. With root: dd every remaining partition over adb -> dumps/fw167.

## Next
3. RE controller path: RsMapping dex (jadx) + librsinput.so (Ghidra). C3/C5.
4. Check D6 (Treble/VNDK), S3 (signing). Then Android 15 GSI.
