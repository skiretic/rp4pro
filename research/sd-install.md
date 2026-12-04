# Permanent microSD install (boot without the Mac serving the rootfs)

Status 2026-12-03: designed, prototyped, VM-tested; image 22s built, NOT flashed; card NOT touched.
Goal: ROCKNIX-style split. Kernel in boot_a (our image, LK 26 MiB rule, FINDINGS M18), system on the
microSD, Android untouched on UFS, stock boot on boot_b as the safety net.

## 1. Recommendation (short)
- Keep the existing exFAT partition (mmcblk0p1, 119.1 GiB, UUID 6134-3239, ROMs) exactly as it is. Put the
  system in files under `/rp4pro/` on it (option a), and give Linux write access ONLY to two preallocated,
  contiguous files through their raw byte extent (option c, below). The exFAT is never mounted read-write by
  the handheld: not at boot, not in Debian. Its metadata (FAT, bitmap, directory entries, dirty flag) is
  never written by the handheld, so a battery death or long-press off cannot damage the ROM partition.
- Writable state = `persist.img`, an ext4 filesystem (journaled, label STORAGE) inside a 4 GiB file, used
  through a loop device that points at the file's sectors on /dev/mmcblk0p1 (offset + size limit). The
  mapping is re-derived and verified at every boot (FIBMAP per exFAT cluster + content comparison); a file
  that moved, shrank, fragmented or was rewritten by Android/a PC fails the check and the handheld stops in
  the rescue shell instead of writing anywhere.
- Rootfs = the existing squashfs files, loop-mounted read-only from the exFAT. A/B by file name
  (`ROOTFS=` known good, `TRY=` trial), boot counter in a 4 KiB raw block (`bootstate.bin`).
- Image 22s = image 22 (booted on hardware) + init v7 + rp4-sdboot + rp4-sdmap. Without `/rp4pro/boot.conf`
  on the card it behaves exactly as 22.

## 2. Facts this rests on
- Card (OBS, read on the device today): /dev/mmcblk0, 119.1 GiB, one partition mmcblk0p1 from sector 32768,
  exFAT, 105 GB used, 15 GB free, Android tree + Roms. Busybox mounts it ro at /mnt/sd.
- LK: kernel_size + ramdisk_size <= 25 MiB (M18). 22s: 0x11562d8 + 0x5a = 18178866 B (17.34 MiB), 8.0 MB margin.
- Kernel config of 22/22s (OBS, obj-22s/.config): EXFAT_FS, VFAT_FS, BLK_DEV_LOOP (min 8), SQUASHFS (+XZ, ZSTD,
  LZ4), OVERLAY_FS, EXT4_FS, JBD2, CRC32 (lib crc32c, ext4 metadata_csum ok), MMC_MTK, MMC_BLOCK,
  KEYBOARD_MTK_KPD (VOLUMEUP 115 / VOLUMEDOWN 114 from the keypad map), BLK_DEV_WRITE_MOUNTED, DEVTMPFS all =y.
  exFAT in this tree implements bmap through iomap (fs/exfat/inode.c exfat_aop_bmap); blocks past the exFAT
  valid data length map as holes (0), which rp4-sdmap rejects. **No kernel config gap** for this design.
- Rootfs v11 (OBS, unsquashfs -l): has /sbin/e2fsck, mkfs.ext4, tune2fs, losetup, ssh-keygen; no exfatprogs.
- Busybox 1.37 (initramfs): losetup has -o but no size limit, so the raw-extent loop is set up by rp4-sdmap
  (LOOP_CONFIGURE with lo_offset + lo_sizelimit + direct I/O).

## 3. Layout options
(a) Files on the existing exFAT, nothing repartitioned. Pros: zero risk to the ROM partition at install time,
  Android and the PC keep seeing the same card, updates are file copies, rollback = edit boot.conf. Cons:
  exFAT has no POSIX permissions, no journal: a writable layer cannot live on it as plain files, and an ext4
  image file written through the exFAT driver would make every save touch exFAT metadata (mtime in the
  directory entry, dirty flag) on a filesystem without a journal.
(b) Shrink exFAT, add ext4 partitions. exFAT cannot be shrunk in place with any maintained tool (exfatprogs
  has no resize; GParted lists exFAT as no-shrink; macOS diskutil cannot resize exFAT). In practice it means
  backup 105 GB, repartition, reformat, restore: the full ROM set lives on the owner's PC, only a 9.3 GB
  sample on the Mac. A partition table change also invites Android vold to offer "format/repair". Rejected:
  maximal risk to the thing the owner wants untouched, for no functional gain over (c).
(c) = (a) plus raw-extent access for the writable files (chosen). The files are ordinary exFAT files (copy,
  back up, delete from any OS), but Linux reads/writes their sectors directly. Same robustness as a
  partition for the ext4 inside, same safety as (a) for the exFAT, nothing repartitioned. Cost: one ~420-line
  helper (rp4-sdmap.c) and the rule "do not defragment or rewrite persist.img from another OS" (enforced by
  the boot check, which fails closed).
Other ideas rejected: an extra MBR entry overlapping persist.img (Android/PC tools treat overlapping
partitions as corruption); ext4 through the exFAT driver (metadata writes, see a); FUSE/NTFS-3G style
layers (no gain, slower); SYSTEM on UFS userdata (UFS writes unproven, ufs-ro lock).

## 4. Card layout (/rp4pro/ on the exFAT)
| file | what | written by |
|---|---|---|
| boot.conf | KEY=VALUE, never sourced: ROOTFS, TRY, PREV, PERSIST (persist.img or none), DELAY (15, min 3), VERIFY (first/always/never), TRY_MAX (2), MAX_FAIL (3), PERSIST_DIRS | stage-card.sh |
| rootfs-vNN.squashfs + .sha256 | Debian rootfs (as built, e.g. v11 = 481271808 B) | stage-card.sh |
| rp4pro-mods-<uname -r>.tar.gz + .sha256 | modules + firmware (option B tarball; VENDOR blobs: card only) | stage-card.sh |
| persist.img | ext4 label STORAGE, 4096 MiB default, written in full (exFAT valid length = size) | stage-card.sh once |
| bootstate.bin | 4 KiB: `RP4BS1` line + `<name> <tries> <ok> <verified>` lines | handheld (raw) |
| .nomedia | keeps Android's media scanner out | stage-card.sh |
| nosdboot, hold, netroot, usbnet, nogpu, noaudio, wifi.conf, no-wireless | existing/new flag files | owner |
Space: v11 459 MiB, a trial rootfs the same again, tarball 4 MB each, persist 4 GiB: about 5.5 GiB of the
15 GB free. Persist size: saves and configs are small; states are the bulk (N64 ~16 MB, PSP 30-50 MB each),
thumbnails can reach hundreds of MB. 4 GiB is the default; `--persist-size` takes MiB (min 512). Growing
later = new larger file + copy (resize2fs on the image works, but the exFAT file cannot be extended in place
without breaking contiguity).

## 5. Boot flow (init v7 + /bin/rp4-sdboot)
1. Unchanged v6 part: pseudo filesystems, pstore summary, heartbeat, charger raise, banner, gamepad dump,
   ACM gadget + getty, SD mounted READ-ONLY at /mnt/sd (waits up to 10 s for mmcblk*p1).
2. Auto netroot (SD flag rp4pro/netroot or rp4pro.netroot=1) still wins, as in v6.
3. SD boot is chosen when /mnt/sd/rp4pro/boot.conf exists and none of rp4pro/nosdboot, rp4pro/hold,
   rp4pro.sdboot=0. Otherwise v6 behaviour (module stage at 15 s, busybox).
4. busybox init starts first (ACM console up), `rp4-sdboot --auto` runs in the background:
   - grace window DELAY s (default 15): panel and kmsg say so. `touch /tmp/hold` (ACM) or VOL- held ->
     rescue shell, no module stage. VOL+ held -> usbnet + netroot (Mac http.server) + modules + switch.
     Press the keys only after the panel shows the init banner: LK reads the keypad at power-on
     (kpd-hw-factory-key = 1) and may enter its own modes.
   - boot.conf parsed (values restricted to [A-Za-z0-9._/ -]).
   - bootstate.bin mapped (rp4-sdmap map) and read raw; missing or no RP4BS1 magic -> rescue.
   - selection: TRY while its consecutive unconfirmed boots < TRY_MAX, else ROOTFS while < MAX_FAIL, else
     rescue ("rp4-sdboot reset"). The attempt is counted (raw O_SYNC write) BEFORE anything that can panic.
   - sha256 of the chosen squashfs against its .sha256 on the first boot of that name (VERIFY=first; the
     verified flag lives in bootstate). Mismatch: a trial burns all its tries (next boot takes ROOTFS), and
     this boot stops in rescue.
   - modules tarball rp4pro-mods-$(uname -r).tar.gz + .sha256 must be on the card; rp4-fetch-mods checks sha256
     and content; then rp4-modules auto (GPU + sound, as the netroot auto path). Missing/corrupt -> rescue.
   - squashfs loop-mounted ro from the exFAT file -> /sdroot/lower; tmpfs upper; overlay -> /newroot.
   - persist.img: rp4-sdmap loop (contiguity + content check, then loop on /dev/mmcblk0p1 with offset and
     size limit, direct I/O); e2fsck -p run from the squashfs (chroot, broken_system_clock = 1); rc >= 4 ->
     rescue; mount ext4 noatime,errors=remount-ro,nodiscard at /newroot/storage. PERSIST=none -> tmpfs (no
     saves, said on the panel). Missing/fragmented/moved persist.img -> rescue.
   - per-directory overlays (section 6), modules/firmware/helpers into the tmpfs upper, the boot
     confirmation unit, /etc/rp4pro-sdboot/{env,bootstate.ok,firstboot.txt}.
   - `kill -QUIT 1` -> busybox init ::restart: -> netroot-switch (unchanged) -> switch_root /sbin/init.
5. Debian: rp4-sdboot-ok.service (tmpfs /etc, written each boot) runs 30 s after multi-user.target and writes
   the "ok" block (tries 0, ok 1) to the extent recorded at boot (pwrite refuses unless the bytes there start
   with RP4BS1). A rootfs that panics, hangs or reboots before that is counted as failed.
Failure handling: every failure is logged to kmsg + pmsg + /tmp/firstboot.txt and the panel, the mounts are
undone, and the busybox shell (ACM ttyGS0) stays up. Nothing reboots or retries by itself; a panic loop is cut
after MAX_FAIL (3) boots, then the boot stops in busybox. Rescue paths kept: ACM console, pstore summary,
`touch /tmp/hold`, VOL-/VOL+ override, SD flags, netroot by hand, image 22 / 21a on boot_a, stock boot_b.

## 6. Persistence
- Mechanism: /storage = persist.img (ext4). For each directory in PERSIST_DIRS an overlay is mounted on it:
  lower = the same directory in the squashfs, upper = /storage/rp4debian/overlay/<dir>/upper. Files the user
  changes persist; files never touched keep following new rootfs versions (a whole-root persistent upper would
  freeze /etc and /usr at the first boot's versions and shadow every rootfs update).
- Default PERSIST_DIRS: /root (RetroArch config, saves, states, screenshots, playlists, remaps, system dir with
  the BIOS links), /etc/ssh (host keys: v11's ssh-keygen -A creates them once, then they persist),
  /etc/wpa_supplicant (networks added with `wpa_cli add_network ...; wpa_cli save_config`; update_config=1
  is already set), /etc/rp4pro (kiosk/gpu/wireless settings), /var/lib/bluetooth (pairings), /var/lib/alsa,
  /var/lib/rp4pro (volume memory), /var/lib/systemd (random seed, backlight, timesync clock).
  Not persisted: the rest of /etc, /var/log (journal stays volatile: wear), /tmp.
  Wi-Fi passphrases then live in persist.img on the card (as wpa_supplicant writes them); never in git.
- To reset one area: delete /storage/rp4debian/overlay/<dir> from busybox or Debian netroot.
- Saves: in persist (/root/.local/share/retroarch/saves|states), not next to the ROMs. Writing into the ROM
  tree would need the exFAT read-write with the power-loss exposure this design removes. Export when
  wanted: `scp -r root@<ip>:/root/.local/share/retroarch/{saves,states} ...` (or a later `rp4-saves-export`
  that remounts the card rw for one copy and back).
- Power loss (battery death, long-press PMIC reset): exFAT not mounted rw -> nothing to corrupt there.
  ext4 in persist.img: journal (data=ordered, commit 5 s) replayed at mount; e2fsck -p every boot; loop
  forwards flushes as fsync on the block device, so the card cache is flushed at journal commits. Worst
  case: the last ~5 s of writes (a save being written) lost. errors=remount-ro stops further damage until the
  next boot's e2fsck. bootstate writes are single 4 KiB O_DIRECT|O_SYNC writes; a torn write that kills the
  magic stops the boot in rescue (fix: `stage-card.sh state-reset`); torn lines read as zero counters.
- RAM: the rootfs is no longer copied into tmpfs (netroot used ~460 MB of RAM for it).

## 7. Updates
- Rootfs: `stage-card.sh --ssh root@<ip> try --rootfs .../vNN/rootfs.squashfs --apply` (or `--card
  /Volumes/<card>` with the card in the Mac). Copies rootfs-vNN.squashfs + .sha256 (sha256 checked on the
  Mac and of the copy), sets TRY=. Reboot. TRY gets TRY_MAX (2) boots to be confirmed, else ROOTFS boots
  again by itself. When TRY shows ok (`stage-card.sh ... status`), `promote` sets ROOTFS=TRY, PREV=old.
  Names are versioned; an existing name with other content is refused; the rootfs/persist the handheld
  runs from is never touched (read from /etc/rp4pro-sdboot/env over ssh).
- Kernel: copy the new release's tarball first (`stage-card.sh ... mods --mods .../rp4pro-mods-<rel>.tar.gz`),
  then flash boot_a with fastboot as today. A kernel whose tarball is missing stops in rescue (no silent
  boot without GPU/Wi-Fi). Old tarballs stay so an older boot_a image still works.
  Later (when UFS writes are proven): an rp4-flash-boot in Debian writing boot_a with read-back, like the
  ROCKNIX update.sh plan in rocknix.md 4.4.
- ssh mode remounts /mnt/sd rw only for the copy, then ro (also on error, via trap). Card mode needs no
  device writes at all; macOS ._ files are removed with dot_clean.

## 8. ROCKNIX alignment (MT6893 port)
- Same container idea, so nothing is redone: ROCKNIX wants `boot=` (FAT with SYSTEM) and `disk=` (ext4
  STORAGE). On our card they become two more contiguous files, e.g. /rocknix/flash.img (FAT32 label ROCKNIX
  holding SYSTEM) and /rocknix/storage.img (ext4 label STORAGE). platform_init in the ROCKNIX initramfs (the
  hook rocknix.md 4.4 already plans for our ACM gadget) mounts the exFAT ro, runs `rp4-sdmap loop` on both,
  and ROCKNIX's unmodified init then finds `boot=LABEL=ROCKNIX disk=LABEL=STORAGE` on the loop devices.
  ROMs: ROCKNIX mounts the exFAT for games (rocknix.md 4.5: system.automount=0 + our own ro mount, or rw
  if the owner accepts writes there).
- Our persist.img already uses label STORAGE and keeps everything under /storage/rp4debian/, so it can be
  shared with ROCKNIX or kept separate (recommended: separate files per OS, no cross-contamination).
- SYSTEM vs rootfs-vNN.squashfs: both squashfs; boot counter / TRY logic maps onto ROCKNIX's /storage/.update
  flow only loosely (ROCKNIX replaces SYSTEM in place); for ROCKNIX keep its update flow inside flash.img.
- Choosing Debian vs ROCKNIX = which boot_a image (LK boots only boot_a); a menu kernel is a later topic.

## 9. Kernel needs
All built in already (section 2). Nothing to add for the boot path; size unchanged except the helper
(rp4-sdmap static glibc 663464 B, in the gzip-compressed embedded cpio). Userspace nice-to-have for v12:
exfatprogs (manual fsck.exfat from Debian), and a v12 rp4-wpa-start that keeps working unchanged (it does).

## 10. Files (repo) and build
- kernel/rp4pro-boot/initramfs/init.v7 (= init.v6 + SD boot selection; v6 untouched), rp4-sdboot (new),
  rp4-sdmap.c (new helper).
- kernel/rp4pro-boot/build22s.sh, check22s.sh, run22s.sh (copies in /Volumes/rp4build/out-rp4pro).
  run22s.sh: `cp -cpR obj-22 obj-22s` (APFS clone, keeps mtimes), VM build22s.sh (same tree wt-boot22 @
  10ac23bdb85b, .config = obj-22's except CONFIG_CMDLINE marker firstboot22s and INITRAMFS_SOURCE; checked),
  incremental `make Image` (6 objects + link), pack16.sh 22s obj-22s initramfs-tiny.cpio, check22s.sh.
  Release stays 7.3.4-rp4pro-g10ac23bdb85b, so 22's tarball (sha256 57783a03...) is the one to stage.
- tools/sd-install/stage-card.sh: init / try / mods / promote / status / disable / enable / state-reset,
  dry run unless --apply, --card (Mac) or --ssh (handheld in Debian).
- Image: /Volumes/rp4build/out-rp4pro/boot-rp4pro-22s.img, 18395136 B,
  sha256 3ff8ba412c84d95d8179c5675a34e2b14af0430767f233e1e757a1dafcde86af. check22s PASS: header vs stock
  (only sizes/id), dtb section identical, FLG 0, tiny ramdisk, 17.34 MiB sum, embedded cpio = source, scripts
  byte-identical to the repo, cmdline firstboot22s, 22 tarball sha256 OK, boot-path configs =y.

## 11. Tests done (VM only, no device, no card)
- rp4-sdmap on a 256 MiB exFAT image (VM kernel 7.2, 32 KiB clusters): map = raw bytes equal file; loop with
  offset/sizelimit, dio=1, equal to the file; write through the loop while the exFAT is mounted ro;
  fragmented file rejected; file with valid length < size rejected; missing file rejected; pwrite magic
  guard (bad new data, wrong target) refuses; fsck.exfat clean afterwards.
- rp4-sdboot --prepare in a busybox chroot (initramfs busybox 1.37, real v11 squashfs, 1.2 GiB exFAT image):
  trial with bad sha256 -> rescue, trial burned; next run ROOTFS v11: sha256 ok (481 MB), e2fsck rc 0, ext4
  persist mounted, 8 directory overlays, modules/firmware copied, unit + ok block written; confirmation via
  the unit's command; a file written to /root survives the next "boot"; 3 unconfirmed boots -> MAX_FAIL
  rescue; reset; exFAT image still clean (fsck.exfat -n). --auto with /tmp/hold -> skipped, rc 0.
- stage-card.sh card mode on a 3 GiB exFAT disk image (hdiutil) on the Mac: dry run writes nothing; apply
  init/try/promote/state-reset; refuses re-init and unconfirmed promote; the macOS-written persist.img
  maps contiguously under Linux (rp4-sdmap), e2fsck clean through the raw-extent loop.
- Not tested: ssh mode end to end (needs the handheld), the real card's cluster size and free-space
  fragmentation, VOL key detection on mtk-kpd (EVIOCGKEY), systemd unit on hardware, sha256 speed on the A78.

## 12. First device test (owner present; each step that writes the device needs the owner's go)
Ready before starting: boot-rp4pro-22.img (booted) and 21a as fallbacks; mtkclient recovery recipe
(STATUS.md); acmlogin/acmklog on the Mac; the card's ROM set backed up on the PC (as now).
1. Stage the card (pick one):
   a. ssh (card stays in): boot the current image + netroot v11 as usual (Wi-Fi or USB ECM), then on the Mac
      `tools/sd-install/stage-card.sh --ssh root@<ip> init --rootfs /Volumes/rp4build/rootfs/v11/rootfs.squashfs
      --mods /Volumes/rp4build/out-rp4pro/mods/rp4pro-mods-7.3.4-rp4pro-g10ac23bdb85b.tar.gz` (dry run), read it,
      repeat with `--apply`. Then `... status`.
   b. card in the Mac: `diskutil list` -> identify the 119/128 GB card BY SIZE AND NAME; same command with
      `--card /Volumes/<name>`; `diskutil eject /Volumes/<name>`; card back into the handheld.
2. Flash 22s: `fastboot flash boot_a /Volumes/rp4build/out-rp4pro/boot-rp4pro-22s.img; fastboot reboot`
   (fastboot entry as today: adb reboot bootloader from Android, or mtkclient).
3. First boot, stepwise: connect the ACM console as soon as it enumerates; the panel shows "sdboot: card is
   staged" and "SD boot in 15 s". Within 15 s: `touch /tmp/hold`. Then `rp4-sdboot status` (boot.conf,
   bootstate, persist extent), `cat /tmp/firstboot.txt | tail`. Start it by hand: `rp4-sdboot` (prepare +
   switch). Expect the sha256 line (first boot of v11 on the card), e2fsck rc 0, "persist /root" ... lines,
   "rootfs rootfs-v11.squashfs ready", switch, Debian + kiosk.
4. In Debian (acmlogin or ssh): `findmnt /storage /root /etc/ssh`, `cat /etc/rp4pro-sdboot/env`,
   `grep -c . /etc/rp4pro-sdboot/firstboot.txt`, after 30 s `journalctl -u rp4-sdboot-ok` and
   `rp4-sdboot status` (line `rootfs-v11.squashfs 0 1 1`). GPU/sound/Wi-Fi as on 22.
5. Persistence: change a RetroArch setting, make a save + state, add Wi-Fi with wpa_cli + save_config, note
   `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`; `systemctl reboot`; this time do NOT hold: it must boot
   to the kiosk by itself after 15 s; check all four survived and the host key fingerprint is the same.
6. Rescue checks: reboot, hold VOL- after the banner -> busybox; reboot, VOL+ -> netroot (Mac serving v11).
7. Optional power-loss check: during a game, long-press off; boot; `grep e2fsck /etc/rp4pro-sdboot/firstboot.txt`.
If anything stops: the panel and `cat /tmp/firstboot.txt` say why; `netroot` still works by hand; flashing
22 again restores the old behaviour (v6 ignores boot.conf). To switch SD boot off without reflashing:
`mount -o remount,rw /mnt/sd; touch /mnt/sd/rp4pro/nosdboot; sync; mount -o remount,ro /mnt/sd`.

## 13. Open points
- UNK: real card's exFAT cluster size and whether 4 GiB of contiguous free space exists (15 GB free on a
  105 GB-used card). rp4-sdmap reports the first non-contiguous block; remedy: smaller --persist-size, or
  free space and recreate. Card mode on the Mac and ssh mode both write the file sequentially.
- UNK: busybox sha256 speed on the A78 (first boot of each rootfs only).
- Android booted from boot_b sees /rp4pro (with .nomedia). Do not "optimize"/defragment the card on a PC.
- VM side note: exfatprogs and strace were installed in the OrbStack "debian" VM for these tests.
