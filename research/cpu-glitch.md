# Intermittent compute / crypto failures on image 23 (2026-12-04) - handoff

Status: OPEN. Found during run 23s (image 23s = 23 + SD boot, kernel release 7.3.4-rp4pro-g585117b2665c, schedutil,
mediatek_cpufreq_mcupm.mode=1), netroot Debian 13 (rootfs v11), handheld on USB (ECM 10.55.0.1 <-> Mac 10.55.0.2).
Tags as FINDINGS.md: OBS = seen on the device, INF = inference.

## 1. Symptoms (all OBS, 2026-12-04)
- ssh from the Mac to the handheld fails now and then:
  - "Permission denied (publickey)" in roughly 2-4 % of logins. Client `ssh -v` on a failing login: "Offering public
    key", "Server accepts key", then "Authentications that can continue: publickey" -> the server accepted the key
    query and then rejected the signed request. sshd logs only "Connection closed by authenticating user root
    [preauth]" (failed signatures are logged at VERBOSE). Same key succeeds the other ~97 %.
  - During bulk transfers: sshd "ssh_dispatch_run_fatal: ... message authentication code incorrect" (once, at about
    1.5 GB into a `tar | ssh` stream) and client-side "Connection reset by peer" (several).
  - One 8.9 GB push in 32 MiB chunks (about 480 ssh connections) needed 17 retries.
- NOT the USB link: handheld /proc/net/snmp Tcp InSegs 3.78 M, InCsumErrors 0, InErrs 0, RetransSegs 6; Mac
  `netstat -s -p tcp`: 0 discarded for bad checksum; usb0 / en9 0 errors.
- No kernel oops, no segfault / SIGILL in the journal, no EDAC / SError lines, no squashfs or mmc errors.
- Data integrity held: 200 files (8898.5 MiB) written through ssh and read back from the card after drop_caches
  matched sha256 (hashes computed on the handheld); rootfs and module downloads passed their sha256 checks.

## 2. Tests so far (scripts in tools/stress/, captures in research/captures/run23s/)
All with one pinned process per CPU (8), netroot Debian, python3 3.13.5 hashlib (OpenSSL 3.5), ROM copy running in
parallel for most of it.
| Test | Governor | Result |
|---|---|---|
| cpucheck.py 60 15 (256 KiB sha256/sha512/blake2b/crc32 + 2048-bit modexp per burst, 15 ms sleep) | schedutil | about 5400 bursts, 0 wrong (11-cpucheck-schedutil.txt) |
| same with 8 KiB / 255-bit, 3 ms sleep, 60 s | schedutil | about 105 k bursts, 0 wrong digests, but the cpu4 process died: hashlib `ValueError: no reason supplied` from `hashlib.sha512(buf).digest()` (12-cpucheck-tiny-schedutil.txt) |
| cpucheck2.py 240 2 (16x sha256 + 16x sha512 of 512 B, crc32, modexp per burst, 2 ms sleep) leg 1 | schedutil | 610 k bursts, 0 wrong, 1 exception, again cpu4, again `ValueError: no reason supplied` |
| leg 2 | performance | 764 k bursts, 0 wrong, 0 exceptions |
| leg 3 | schedutil | 588 k bursts, 0 wrong, 0 exceptions |
| ssh login A/B, 250 logins per leg, AFTER the ROM copy had finished (13-login-ab.txt) | performance / schedutil / performance / schedutil | 0 / 0 / 0 / 0 failures (1000 logins) |
`ValueError: no reason supplied` is what CPython raises when an OpenSSL EVP call fails with an empty error queue.
Both python events were on cpu4 (first CPU of policy4 = the L cluster, Cortex-A78 0xd41). cpufreq transition counts
during leg 1: policy0 236228 -> 300387, policy4 61163 -> 119241, policy7 8712 -> 14486. IRQ 301 mcupm-cpu-dvfs lands
on CPU0 only. Hottest zone 55-63 C during the tests.

Timing against the ROM copy (push-files.py: Mac -> ssh -> dd onto the SD card, sshd decrypt + network RX + mmc writes,
page cache full: MemFree 73 MB, buff/cache 7.4 GB): every failure seen so far (all ssh failures, both python
exceptions) happened while the copy was WRITING. Leg 2 (performance) ran while the copy was in its read-back phase,
leg 3 and all 1000 A/B logins ran after it had ended, and none of those failed, under either governor. So the
governor alone does not explain it; concurrent heavy load does (INF). Not yet tested: the bursty test with the copy
load under the performance governor, and under schedutil with L/B pinned.

## 3. Context
- Image 23 is the first image that runs with frequency scaling live under schedutil (->fast_switch()); 21v had the
  same driver fix but the userspace governor. The DVFS driver is ours: kernel/cpufreq/0003..0012 (mtk-mcupm-cpufreq,
  OPP index written per cluster to MCUPM CSRAM; the MCUPM firmware sequences PLL and rails). Source tree:
  /Volumes/rp4build/wt-boot23 (branch rp4pro-boot23, local only, NEVER push). Notes: research/cpufreq-fan.md
  (s3 stock mechanism, s7 the fast-switch bug, s8 run 21v), research/perf-modes.md, FINDINGS P1-P14.
- Earlier oddity in run 23 (captures/run23/04a-LL.txt): one sample "L asked 1740000 hw 2354000".
- Rails as read in run 23: vproc1 650000 / vsram1 750000 uV at the L/B minimum, vproc2 987500 / vsram2 1000000 uV
  with LL at 2000 MHz; CCI 1400 MHz at that moment.
- CPU features: fp asimd aes pmull sha1 sha2 crc32 atomics ... (4x 0xd05 A55, 4x 0xd41 A78; this SKU has no prime
  core, B tops at 2600 MHz, FINDINGS P4).
- Userspace: OpenSSH_10.0p2 Debian-7+deb13u4, OpenSSL 3.5.9, kernel 7.3.4 + vendor Wi-Fi/BT (out of tree) and
  panfrost.

## 4. Open questions for the investigation (no device commands unless the integrator agrees: the handheld is in use)
0. First explain the load correlation above: what does the copy load add (L/B clusters changing OPP while another
   cluster computes on the shared vproc1 rail? softirq / mmc / USB gadget activity? memory pressure and reclaim?).
1. Is it DVFS? What does the stock kernel do around a frequency change that our driver does not (CCI / vsram
   tracking, per-cluster ordering on the shared L/B rail, settle time, "sched_dis", turbo, PPM limits)? Does our
   fast_switch write race with the firmware (two clusters, shared CSRAM words, no lock in the fast path)?
2. Why cpu4? (first CPU of the L policy; where does fast_switch for policy4 run; anything per-CPU in our DT for
   cpu4: capacity, idle states, OPP table, clock?)
3. Non-DVFS candidates: cpuidle / WFI exit, FPSIMD state handling with the out-of-tree vendor drivers (kernel-mode
   NEON without kernel_neon_begin?), a feature mismatch between A55 and A78 seen by userspace, memory (DRAM
   voltage / dvfsrc is not scaled by us), OpenSSL-level explanations for an EVP call failing with no error
   (allocation failure, provider fetch).
4. A discriminating device test plan (what to pin, what to count, how long) and, if useful, a diagnostic image
   (<= 25 MiB kernel+ramdisk, FINDINGS M18) or a userspace reproducer that is faster than ssh logins.
Write results below this line and in FINDINGS.md (new IDs), log actions in LOG.md.

## 5. Results
