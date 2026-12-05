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

Offline investigation 2026-12-04 (glitch subagent; no device commands, nothing pushed). Tags as FINDINGS.md.
EXT sources read: werunplugged/UP01-Kernel kernel-4.19 (cpufreq_v1 mtk_cpufreq_hybrid.c / main.c / mach/mt6893,
eem_v2/mt6893, thermal/mt6893), openssl 3.5 (crypto/sha/sha512.c, sha256.c, crypto/evp/digest.c, digestcommon.h),
cpython 3.13 Modules/_hashopenssl.c, openssh-portable V_10_0_P2 (hash.c, ed25519.c). The OrbStack VM runs the
same Debian 13 packages as the handheld (OpenSSL 3.5.9, glibc 2.41, python 3.13.5, OpenSSH 10.0p2), used for the
userspace checks below.

**Verdict: cause NOT determined.** Nothing in the driver, the device tree or the captures singles out DVFS; nothing
clears it either. What changed is the shape of the question (5.1, 5.2) and there are now tools that can answer it in
short device slots (5.5, 5.6).

### 5.1 What the failures are (userspace side)
- DER: both symptoms reduce to one operation, an EVP SHA-512 call that returns 0 without an error.
  - hashlib: `ValueError: no reason supplied` = EVP_DigestInit_ex / Update / MD_CTX_copy / DigestFinal returned 0 with
    an empty error queue (_hashopenssl.c). The traceback of run 12 marks `hashlib.sha512(buf).digest()`.
  - ssh login: the key is ed25519 (push-files.py). OpenSSH verifies with its own ed25519.c, whose hash is
    `crypto_hash_sha512()` = `EVP_Digest(..., EVP_sha512(), ...)` (hash.c); ed25519.c ignores the return value
    (lines 1920-2012), so a failed digest leaves `hram` unset and the signature is "incorrect". Same in the signer.
- DER: for a provided SHA-2 digest the only silent zero returns in OpenSSL 3.5 are: `ctx->digest == NULL` in
  DigestUpdate / DigestFinal_ex, a negative digest size, and SHA512_Final's `switch (c->md_len) default: return 0`
  (SHA-256: md_len > 32). All are "context memory holds the wrong value" or "control flow went wrong". None is an
  arithmetic error: a wrong ALU / NEON result gives a wrong digest, and no wrong digest was ever seen (about 2 M
  bursts). So the events look like a lost or stale store in freshly written heap memory, not like bad math [INF].
- OBS (VM, same OpenSSL build; `glitchprobe -T`): zeroing md_len in the SHA512_CTX copy makes EVP_DigestFinal_ex
  return 0 with an EMPTY error queue; the source context still finalizes correctly. sizeof(SHA512_CTX) = 216, md_len
  at 212, malloc_usable_size(malloc(216)) = 216: num and md_len are the last 8 bytes of the heap chunk.
- DER: this is not a per-call random rate. python: 2 events in about 6e7 EVP calls. ssh: 13 "Permission denied" in
  about 480 logins, each with 1 SHA-512 in the verify and 3 in the host key signature of the same monitor process,
  and 0 "incorrect signature" errors on the client. So the verify step of a login is hit orders of magnitude more
  often than a hash in a long-running loop: process start / wake-up / the data handed between processes matter.
  UNK which. A second sshd with LogLevel DEBUG3 names the failing step (5.6 T0).
- INF: "message authentication code incorrect" on bulk streams (1 per about 2 GB: 4 resets in 8.9 GB, 1 in the 1.5 GB
  tar stream) with TCP InCsumErrors 0 means the bytes were right when the stack checked them and wrong when sshd
  computed the MAC (or the MAC computation failed): a compute/memory event in sshd, or data changed in the socket
  buffers after the checksum. InCsumErrors 0 does not tell these apart.

### 5.2 Section 4 questions
0. Load correlation. OBS: there is no A/B for DVFS at all: ssh was first used on image 23 (LOG), no ssh or hashlib
   test ever ran on a mode=0 image. OBS: policy4 changed OPP 242 times/s in leg 1 (1 event) and 218/s in leg 3
   (0 events); policy7 24/s vs 11/s. DER: 0 failures in 500 schedutil logins after the copy against 13 in 480 during
   it (15 expected) is significant; 0 python events in 1.35 M bursts after the copy against 2 in 0.72 M during it is
   weak (p about 0.02). So the copy matters for logins, and "schedutil transitions per second" does not separate the
   legs. What the copy adds, none of it tested alone yet: network RX + softirq + USB DMA, sshd NEON decrypt on a
   moving CPU, page cache full with steady reclaim (MemFree 73 MB), dirty writeback + mmc IRQs, and many short-lived
   processes started while all that runs.
1. DVFS, driver vs stock.
   - DER: the request path cannot race. One 32-bit word per cluster (+0x37c + 4*cl), written with one writel; the
     firmware polls on its 1 ms tick; no word is shared between clusters; stock writes the same word the same way
     (cpuhvfs_set_dvfs, no lock, no IPI).
   - EXT/DER: everything the stock kernel writes to CSRAM at start and at run time is covered or deliberately absent:
     settle times (+0x33c..0x348) are written only with DT change_flag != 0 (stock live.dts: 0, so the firmware
     defaults apply on stock too); IMAX_ENABLE is commented out for mt6893; turbo is off (turbo_flag 0); sched_dis 1
     is the stock default. Not replicated: EEM (AP side, rewrites the table voltages and sets +0x300), PPM limits,
     cm_mgr CCI mode (+0xf94..0xf9c), SSPM thermal (CPU temperatures at +0x13e0.., zero under mainline).
   - EXT: EEM on mt6893 computes `min(clamp(eem + offsets, 550 mV, 1118.75 mV), table + volt_clamp)`; above 18 C the
     offsets are <= 0 except +3 steps from 85/95 C, and volt_clamp is 0 (live.dts eem-clamp-* = 0), so the stock voltage is
     at or below the table. At <= 18 C stock allows up to 8 steps (50 mV) ABOVE the table on every domain; mainline
     does not (a cold-start risk, not today's 28-63 C).
   - OBS (run 21v, run 23 state): the firmware does not always run the table voltage. LL at OPP 0 (table 1000 mV)
     ran with vproc2 962.5 mV (21v, 142 ms after the request, firmware word) and 987.5 mV (run 23, firmware word and
     MT6315 read-back), 1000 mV with all clusters at OPP 0. All steady L/B samples of run 21v equal the table. UNK why;
     cpu0-3 never failed. It shows the table is not the whole story for a rail: tools/stress/railwatch.py measures it.
   - OBS (21v fwlog decoded): the firmware follows each request within 1-2 ms (opp == wfi in all 125 entries) and
     uses the "perf" half of the CCI map (rows 16-31: LL 0 with L/B 15 -> CCI OPP 2, 1400 MHz) although
     OFFS_CCI_TBL_MODE reads 0; stock switches it through cm_mgr. Higher CCI clock, no risk seen [INF].
   - OBS (firmware rule, 21v): vsram = min(vproc + 100 mV, 1050 mV on rail 1 / 1000 mV on rail 2); at the top L/B
     OPPs vsram1 = vproc1 = 1050 mV. UNK whether stock is the same there (no stock capture at a top OPP).
   - OBS (P1, P2): stock rarely does what schedutil does all the time. Default Performance mode pins every cluster
     (no transition at all), Normal keeps L >= 1335 MHz and B >= 1370 MHz with the screen on; the two lowest OPPs
     (post divider 4, 650 mV) are screen-off only. Mainline swings L between 437 and 2600 MHz 200+ times/s.
   - DER: the "L asked 1740000 hw 2354000" sample is sampling skew (two separate `cat` calls on a policy that
     changes 24 times/s), as are the LL mismatches in the same captures. No evidence of the firmware not following.
2. Why cpu4. Nothing found. fast_switch for policy4 runs on whichever of cpu4-6 updates schedutil; the DT nodes of
   cpu4-6 are identical; no CPU has capacity-dmips-mhz (all 1024, a scheduling quality issue only); all idle states
   are default-off (WFI only); device IRQs sit on CPU0. Two events in the cpu4 process is p = 1/8 by chance for a
   CPU-agnostic cause, 1/4 for "any A78". glitchprobe counts per CPU.
3. Non-DVFS candidates.
   - cpuidle: WFI only unless something enabled a state at run time (check: glitchctl.sh status).
   - FPSIMD: unlikely. The SHA-256 CE code keeps its state in NEON registers far longer than memcpy/memset do, and
     no SHA-256 digest was ever wrong.
   - A55/A78 mismatch: HWCAPs are the common subset; MIDR-dependent choices in glibc/OpenSSL are performance only.
   - Kernel mm: OBS config has TRANSPARENT_HUGEPAGE_ALWAYS, COMPACTION, PREEMPT; stock has THP off. With the page
     cache full every THP fault and khugepaged pass means compaction and page migration of live user pages. OBS:
     the kernel detects "Broken broadcast TLBI completion" on cpu4 (A78 erratum 4193791 class, 4118414) and applies
     the 7.x repeat-TLBI-sync workaround; ARM64_ERRATUM_2441007 (A55) is not set but is covered by the same
     capability. A lost store after a break-before-make is exactly what these errata describe. Untested.
   - I/O path: mtu3 runs with a 36-bit DMA mask and 8 GB RAM; bulk data is intact (3.78 M segments, 8.9 GB), so only
     a rare stale or late write remains possible. Untested.
   - Platform: A78 r1p0 errata fixed only in TF-A (1951500 atomics on write-protected memory, 2395406, ...) depend on
     the stock ATF build; UNK. G60 (PPSSPP exits silently on 16d, before any DVFS) may be the same class or not.
   - OpenSSL itself: ruled out as the origin (5.1), it only shapes the symptom.
4. Tools and plan: 5.5, 5.6.

### 5.3 The RetroArch config event (main session, second SD boot of 23s)
Low weight. One event, and a mundane path exists: RetroArch saves in place (truncate, then write) and the reboot
followed a menu change, so a save cut short at shutdown gives an empty file on the next boot, with no trace left
after RetroArch rewrote it. If it was a glitch-class read or parse failure instead, it happened without the copy
load and with free memory, which would count against the reclaim and network explanations and for DVFS or platform
margin [INF]. To make the next one decidable: keep /run/rp4-retro*.log of the bad boot (--verbose names the config
it loaded and what it did with it) and have the kiosk unit log size + sha256 of retroarch.cfg before RetroArch starts.

### 5.4 Ranked candidates (INF; the numbers are a judgment, not a measurement)
| # | Candidate | For | Against | Confirms | Kills |
|---|---|---|---|---|---|
| 1 (about 40 %) | Electrical event on the A78 rail tied to firmware DVFS: a transition (own cluster or the other one on vproc1/vsram1) or margin at the low OPPs, in a usage pattern stock avoids | first seen on the first schedutil image; cpu4 twice; memory-type failure (cache/SRAM path) rather than ALU; firmware seen below the table on vproc2; stock pins or floors the OPPs | no A/B exists; same transition rate without failures after the copy; protocol equals stock; table >= EEM voltage above 18 C | same load: failures stop with `fix` (mid) or `performance` and return with schedutil; or the hopper reproduces with no I/O | same rate at fixed OPPs, or failures on 22s (mode=0) |
| 2 (about 20 %) | Kernel mm under reclaim/compaction with THP always (migration, collapse, TLBI workaround path): lost stores in user pages | every failure with the page cache full; stock has THP off; stale/zero memory signature; erratum path active | cpu4 twice; read-back leg clean (weak) | vmstat shows migration/collapse during failing runs and `thp never` stops them; probe reports stale data at 4 KiB / 2 MiB granularity | unchanged rate with `thp never` and no migration counters moving |
| 3 (about 15 %) | I/O-path memory corruption (USB RX / mmc DMA, socket buffers) after the TCP checksum | every failure during network RX + SD write; MAC errors fit "changed after checksum" | python heap is not in the I/O path; cpu4 twice; all file data intact | plain `nc` stream to a sink reproduces at fixed OPPs; probe shows foreign data (not stale, not zero) | failures with no network RX at all (selflogin + pagecache) |
| 4 (about 15 %) | Platform margin independent of our DVFS writes (ATF errata set, missing vendor core tuning, rails/DRAM as LK left them) | G60 before DVFS; RetroArch event if it was one | stock Android is stable on the same ATF (with a different kernel) | reproduces on 22s | 22s clean over >= 15 expected events |
| 5 (about 5 %) | FPSIMD / kernel-mode NEON state corruption | sshd decrypt is NEON-heavy during the copy | zero wrong SHA-256 digests | probe `evp-wrong sha256` under `neon` on the same CPU | no digest errors ever |
| 6 (about 5 %) | Something else (cpuidle enabled at run time, DRAM, unknown) | - | - | - | - |

### 5.5 Tools written (tools/stress/, all tested in the VM only, none on the handheld)
- glitchprobe.c -> static binary /Volumes/rp4build/out-rp4pro/glitch/glitchprobe (7209464 B, sha256
  d73740457a13bec6c851f5ea8a247ba619459b6e10cdbcd4ff2cf39f3e8a6320;
  build line in the file header). Pinned bursty workers. Modes: evp (hashlib's exact EVP sequence + the OpenSSH
  one-shot; on a 0 return it dumps the EVP_MD_CTX and the SHA512_CTX), sig (Ed25519 verify), ctx (same heap life
  cycle without OpenSSL, every byte checked), mem (pattern region: stale / zero / foreign, cache-line and page
  offset, PFN), fresh / thp (new pages must be zero and hold a pattern), -x (fresh process per check, the login
  shape). Each EVENT line carries CPU, per-policy MHz and temperature; the log gets hex dumps and the firmware DVFS
  log ring read at detection. -T fakes three faults to show the output. About 5000 evp life cycles/s per CPU at
  2 ms sleep in the VM.
- sigloop.sh: fresh-process `ssh-keygen -Y verify` loop (the real sshkey_verify), pinned workers, no network.
- glitchctl.sh (handheld): status; gov / fix / floors / thp / restore; sshd2 (port 2222, DEBUG3, penalties off,
  own key file); selflogin (logins handheld -> 127.0.0.1); loads rxsink, pagecache, neon, duty, hop.
- loginloop.sh (Mac): N logins, failures classified.
- railwatch.py (handheld): firmware rail voltage vs table per OPP from debugfs csram, no PMIC access.
- mcupm-vmargin-diag.patch: diagnostic module parameter, see T6. Not applied, not built into an image.

### 5.6 Device test plan (main session; H = handheld root shell, M = Mac; each leg about 3 min)
Stop rule as before (hottest zone > 80 C: `sh /tmp/glitchctl.sh gov userspace`). Keep the ACM console open: ssh may
fail during the tests. Expected login failure rate under the bad condition: about 3 %, so 600 logins = 18 expected,
0 seen means the condition is clean (p < 1e-7).
Prep (M): `scp -i ~/.ssh/rp4pro_ed25519 /Volumes/rp4build/out-rp4pro/glitch/glitchprobe tools/stress/glitchctl.sh
tools/stress/sigloop.sh tools/stress/railwatch.py root@10.55.0.1:/tmp/`
Prep (H): `chmod +x /tmp/glitchprobe; sh /tmp/glitchctl.sh status | tee /tmp/glitch-status.txt;
/tmp/glitchprobe -t 5 -T` (3 EVENT lines, exit 1); `sh /tmp/glitchctl.sh sshd2 start`
- T0, reproduce and name the step (needs the known bad condition: a push-files.py copy of 2+ GB to the card, as run
  23s step 10). During the copy, one after the other:
  a. M: `sh tools/stress/loginloop.sh 600 2222`, then H: `sh /tmp/glitchctl.sh sshd2 log`.
     "unverified: incorrect signature" = the verify computation or its data (expected). "key not found" or a file
     error = the authorized_keys lookup: then it is a file / syscall problem, not compute, and the list in 5.4 is wrong.
  b. H: `/tmp/glitchprobe -t 240 -m all -l /tmp/gp-T0.log | tee /tmp/gp-T0.txt`. Read: which type (evp-fail with the
     md_len dump, ctx-bad, mem-bad stale / zero / foreign, fresh-nonzero), which CPUs, transient or persistent.
  c. H: `sh /tmp/sigloop.sh 3000 4-7` and `/tmp/glitchprobe -t 180 -x -c 4-7`; then `sh /tmp/glitchctl.sh selflogin 300`.
  The fastest tool that fires is R below (default: loginloop 600 on 2222 plus `/tmp/glitchprobe -t 200 -c 4-7 &`).
  If nothing but real logins fires, keep loginloop as R.
- T1, which part of the copy is needed (schedutil, R running; one load per leg):
  a. RX + sshd decrypt, no disk: M `dd if=/dev/zero bs=1m count=6000 | ssh -i ~/.ssh/rp4pro_ed25519 root@10.55.0.1 'cat > /dev/null'`
  b. RX only, no crypto: H `sh /tmp/glitchctl.sh rxsink 5001 &`, M `dd if=/dev/zero bs=1m count=6000 | nc 10.55.0.1 5001`
  c. page cache full, no network, no write: H `sh /tmp/glitchctl.sh pagecache 200 /mnt/sd/Roms &` (card read-only)
  d. a + c together (the copy without SD writes)
  e. NEON load only: H `sh /tmp/glitchctl.sh neon 5 200 &`
  f. (writes the card, owner go) SD write only: H `dd if=/dev/zero of=/mnt/sd/glitch.tmp bs=1M count=3000 conv=fsync; rm /mnt/sd/glitch.tmp`
  Reading: fails in b = receive path (candidate 3 up); in c with no network = memory pressure (candidate 2 up, 3
  down); only in a = sshd compute while receiving (1 or 5); only in f = mmc write path; in none but the real copy =
  repeat d and f together.
- T2, DVFS dependence, with the smallest load L that reproduced in T1 (R running each time):
  `sh /tmp/glitchctl.sh gov schedutil` (baseline) | `gov performance` | `fix 1350000 1740000 1632000` (middle, no
  transition) | `fix 500000 437000 659000` (lowest OPPs, 650/750 mV, no transition) | `gov schedutil; floors` (stock
  Normal minimum, no OPP below 1.33 GHz) | `nofloors; for p in /sys/devices/system/cpu/cpufreq/policy*; do echo 20000 >
  $p/schedutil/rate_limit_us; done` (at most 50 changes/s; read the old value first and write it back after). During the baseline leg also
  H: `python3 /tmp/railwatch.py 60 20 | tee /tmp/railwatch.txt`.
  Reading: clean at every fixed setting and failing under schedutil = transitions (candidate 1 confirmed, go to T3).
  Failing at `fix 500000 437000 659000` only = margin at the lowest OPP. Clean with floors = the two lowest OPPs or
  the large swings (cheap mitigation: ship the floors). Same rate everywhere = not DVFS, candidate 1 dead.
  railwatch "below the table" lines for L or B outside transitions = firmware undervolts vproc1: stop and report.
- T3, DVFS alone, no I/O (only if T2 points at transitions; 3 min each, `sh /tmp/glitchctl.sh restore` after):
  a. B swings the shared rail under L: `sh /tmp/glitchctl.sh fix 1350000 1740000 659000; sh /tmp/glitchctl.sh hop 7
     659000 2600000 5 180 & /tmp/glitchprobe -t 180 -c 4-6 -s 0 -m evp,ctx,mem`
  b. L swings it under B: `fix 1350000 437000 1632000; hop 4 437000 2600000 5 180 & glitchprobe -t 180 -c 7 -s 0 -m evp,ctx,mem`
  c. own cluster: `hop 4 437000 2600000 5 180 & glitchprobe -t 180 -c 4-6 -s 0 -m evp,ctx,mem`
  d. control, other rail: `fix 1350000 1740000 1632000; hop 0 500000 2000000 5 180 & glitchprobe -t 180 -c 4-7 -s 0 -m evp,ctx,mem`
  Events in a or b but not d = cross-cluster on vproc1/vsram1 (the handoff hypothesis). Only c = the cluster's own
  transition. None while T2 said "transitions" = it needs the load as well; repeat a with L from T1.
- T4, mm dependence (with L and R): `sh /tmp/glitchctl.sh thp never` vs `thp always`; and in one leg two probes side
  by side, `/tmp/glitchprobe -t 200 -c 4-7 -m mem,fresh,thp -H always -M 64 -l /tmp/gp-hp.log` and the same with
  `-H never` on cpus 0-3. Note the "vmstat delta" line of each run (pgmigrate_success, thp_collapse_alloc,
  compact_stall). Clean with `never` and failing with `always` = candidate 2.
- T5, the missing control (flash, owner go): boot-rp4pro-22s.img (3ff8ba41, mode=0, CPUs at LK clocks, tarball
  g10ac23bdb85b), repeat T0 a. Failures there = not our DVFS at all (candidate 4, or 2/3). Clean = firmware DVFS
  is necessary.
- T6, only if T2 fails at a fixed low or middle L/B OPP: build 23s + tools/stress/mcupm-vmargin-diag.patch with
  `mediatek_cpufreq_mcupm.vmargin=4` (L and B OPPs +25 mV, never above the stock 1050 mV) and repeat that leg.
  Clean = voltage margin; then the real fix is EEM-like calibration or a voltage floor, to be designed.
Save /tmp/gp-*.log, /tmp/glitch/sshd.log, /tmp/railwatch.txt, /tmp/glitch-status.txt to research/captures/.

## 6. Image 23v: the voltage-margin diagnostic (2026-12-04 evening, vmargin agent)
Built and checked in the VM only. NOT flashed, nothing run on the handheld, nothing pushed. Tags as FINDINGS.md.
Image, branch, checks: research/handoff-integrator.md "Image 23v". Replaces tools/stress/mcupm-vmargin-diag.patch
(L and B only, boot time only, never built): today's results put the faults on the other rail.

### 6.1 Why it changed (main session, 23u2, captures/glitch1/T12-progress.txt)
OBS: every load variant fails, also no load; almost all probe events on cpu1-3 (LL, rail vproc2), a few on cpu5 at the
lowest L OPP, none on cpu0/4/6/7; still failing with every cluster pinned (performance: 2 events + 4 login failures;
fix 1350/1740/1632 MHz: 20 events; fix 500/437/659: 5). So transitions are not needed and the question left for
voltage is: does it depend on the vproc of the OPPs below the top one, on the LL/CCI rail first?
OBS (same table): the one `thp never` leg had 0 events and 0 login failures. Keep THP at `always` for this A/B
(`glitchctl.sh restore` does), or the voltage answer is void.

### 6.2 What the diagnostic does (driver commit c86fd6b09 on rp4pro-boot23v)
- vmargin = N steps of 6.25 mV added to the vproc of every OPP of the DVFS domains in a mask (bit 0 LL, 1 L, 2 B,
  3 CCI), each OPP capped at the voltage of its own domain's OPP 0: eff = min(table + N, table[0]). No OPP ever asks
  for more than the stock maximum of its cluster (LL/CCI 1000 mV, L/B 1050 mV), every OPP keeps at least its stock
  voltage, the table stays non-rising. N <= 64; N = 64 ("max") puts every OPP of a selected domain at the top voltage
  (LL 500 MHz 650 -> 1000 mV). OPP 0 never changes. vsram is not ours: the firmware derives it (P20).
- Default N = 0, mask 0xf: the stock table byte for byte. Image 23v has no vmargin on its command line.
- Run time: write "N [MASK] [force]" to debugfs mtk-mcupm-cpufreq/vmargin (glitchctl.sh vmargin). Read it (or
  `state`) for the margin, the mask, the EEM flag words, the update counts and the effective MHz:uV of every OPP,
  with "csram matches / DIFFERS". dmesg: one dev_warn "DIAGNOSTIC vmargin ..." per activation, "vmargin off" when
  back at 0, and a line with the tables rewritten, the flags and the firmware's rail words 20 ms later.
- Boot time (fallback, needs another image): mediatek_cpufreq_mcupm.vmargin=N [.vmargin_mask=M]; the table handed
  to the firmware at start then carries the margin (the path the old patch used).
- Effective steps, all domains (tools/stress/vmargin-ut.sh DRIVER.c -p prints them):
  | N | LL idx 6 (1350) | L idx 6 (1740) | B idx 9 (1632) | LL idx 15 (500) | L idx 15 (437) | B idx 15 (659) |
  |---|---|---|---|---|---|---|
  | 0 | 837.5 mV | 868.75 | 831.25 | 650 | 650 | 650 |
  | 4 | 862.5 | 893.75 | 856.25 | 675 | 675 | 675 |
  | 8 | 887.5 | 918.75 | 881.25 | 700 | 700 | 700 |
  | 64 | 1000 | 1050 | 1050 | 1000 | 1050 | 1050 |
  A rail runs the highest need of its two domains (vproc1 = L + B, vproc2 = LL + CCI; the CCI OPP is the firmware's
  choice, so read vproc2 from railwatch, do not compute it).

### 6.3 The run-time path: what is read from the stock source, what is not
EXT (werunplugged/UP01-Kernel kernel-4.19, read 2026-12-04): the stock AP-side EEM changes table voltages while DVFS
runs through one function chain: eem_v2/mt6893 mtk_eem.c get_volt_table_in_thread() -> mtk_eem_platform.c
set_volt_cpu() (and restore_default_volt_cpu() with the original table) -> cpufreq_v1 mtk_cpufreq_api.c
mt_cpufreq_update_volt(id, tbl, 16) -> mtk_cpufreq_hybrid.c cpuhvfs_update_volt():
```
for (i = 0; i < nr_volt_tbl; i++) {
	index = (cluster_id * 36) + i;
	recordRef[index] = ((volt_tbl[i] & 0xFFF) << 16) | (recordRef[index] & 0xFFFF);
}
csram_write((OFFS_EEM_S + (cluster_id * 4)), 1);      /* OFFS_EEM_S 0x0300, "EEM Update Flag" */
```
- One domain per call (id 0 LL, 1 L, 2 B, 3 CCI -> flag words +0x300, +0x304, +0x308, +0x30c); the voltage field of
  its 16 table words in ascending index, frequency field kept as read; then 1 to the flag word. No IPI, no other
  word (with CONFIG_HYBRID_CPU_DVFS the MT_CPU_DVFS_EEM_UPDATE request only refreshes the AP-side copy).
  The update is skipped if any voltage is 0; EEM hands over PMIC steps (CPU_PMIC_BASE_6315 0, CPU_PMIC_STEP 625 =
  the table's unit) and only non-rising tables ("Check volt" loop).
- mcupm_vmargin_apply() in the driver is that sequence, per domain, with mb() where the vendor has
  mt_reg_sync_writel(). Added around it: refuse unless this driver runs MCUPM DVFS (-ENODEV) and unless every table
  word in CSRAM still has our frequency and clear top bits (-EIO, nothing written); skip a domain whose words already
  hold the wanted values unless `force`; read every word back (-EIO on a mismatch).
- Other driver paths with a changed table: table_sane() (at start and before every change) now also wants each
  effective voltage inside [stock, OPP 0 of the domain] and a non-rising table, besides the vendor 600..1120 mV;
  csram_intact() runs only during start and compares against the boot-time effective table (stock on 23v), so a
  run-time change cannot trip it; the 250 ms monitor compares OPP indexes only; mcupm_get() and the cpufreq tables use
  MHz only; `state` keeps its "ABOVE THE VENDOR MAXIMUM" check (1120 mV) on the PMIC read-back.
- DER: while a table is being lowered the 16 words pass through tables that are not monotonic (ascending write order,
  as the vendor); every word stays inside [stock, OPP 0 voltage] at every step (vmargin-ut: all 4 x 65 x 65
  rewrites). Raising never passes through a rising table.
- UNK (firmware, not in any kernel source): whether the firmware clears the flag, re-reads the table at once or at
  the next OPP change of that domain, and whether having seen the flag changes anything else in its behaviour. Stock
  sets these flags on every boot (EEM init), mainline never has; so "margin 0 after a margin" is not provably the
  same firmware state as a fresh boot. The plan below measures all three instead of assuming them.
- EXT/DER: above 18 C the stock EEM result is at or below the table (P19), so stock does not run these raised voltages
  at these OPPs; each of them is a voltage the stock table itself uses at a faster OPP of the same cluster, and at
  <= 18 C stock goes up to 50 mV above the table.

### 6.4 Device test (main session; flash = device write, owner's go first; fallback boot-rp4pro-23u2.img cafe73bb)
After the flash: modules from rp4pro-mods-7.3.4-rp4pro-gef8c92ad3486.tar.gz (rootfs/v11, as usual), netroot Debian.
M = Mac, H = handheld root shell. Stop rule as 5.6 (hottest zone > 80 C: `sh /tmp/glitchctl.sh restore; sh
/tmp/glitchctl.sh gov userspace`).
Prep (M): `scp -i ~/.ssh/rp4pro_ed25519 /Volumes/rp4build/out-rp4pro/glitch/glitchprobe tools/stress/glitchctl.sh
tools/stress/railwatch.py tools/stress/sigloop.sh root@10.55.0.1:/tmp/` (glitchctl.sh and railwatch.py are NEW versions).
Prep (H): `chmod +x /tmp/glitchprobe; sh /tmp/glitchctl.sh sshd2 start; sh /tmp/glitchctl.sh vmargin`
 -> expected: "vmargin 0 mask 0xf (stock table; ...); eem update flags 0 0 0 0; run-time updates 0 0 0 0" and four
 "vtable ..." lines ending "0 OPPs above stock; csram matches"; `dmesg | grep -i vmargin` -> nothing. Anything
 else (flags not 0 at boot, "csram DIFFERS"): stop and report before any vmargin write.
Whole A/B from the Mac (8 legs of about 2 min: setup, 12 s, glitchprobe 110 s + 600 logins; results in
research/captures/glitch1/T6V-progress.txt and T6V-<leg>-*.txt):
`bash tools/stress/t6v.sh` (no extra load; today's T1-none: 4 events + 5 login failures) or
`bash tools/stress/t6v.sh copy` (the copy load of T12; fix-mid gave 20 events). Single legs: `bash tools/stress/t6v.sh
none mid-max`. Run mid-off FIRST after a boot (before any margin).
The same by hand (H), one leg after the other; ALWAYS margin first, then every cluster through another OPP, then the
rail check, then the probe:
```
# leg mid-off (baseline; margin never touched since boot)
sh /tmp/glitchctl.sh fix 500000 437000 659000; sh /tmp/glitchctl.sh fix 1350000 1740000 1632000
python3 /tmp/railwatch.py 5 20 --all
/tmp/glitchprobe -t 110 -m all -l /tmp/gp-Vmid-off.log | tee /tmp/gp-Vmid-off.txt
# leg mid-4 (+25 mV on every OPP of all four domains)
sh /tmp/glitchctl.sh vmargin 4 all
sh /tmp/glitchctl.sh fix 500000 437000 659000; sh /tmp/glitchctl.sh fix 1350000 1740000 1632000
python3 /tmp/railwatch.py 5 20 --all
/tmp/glitchprobe -t 110 -m all -l /tmp/gp-Vmid-4.log | tee /tmp/gp-Vmid-4.txt
# leg mid-max (every OPP at its cluster's top voltage)
sh /tmp/glitchctl.sh vmargin max all        # then the same three lines, log names gp-Vmid-max
# leg mid-maxlittle (LL + CCI only = rail vproc2; `big` = L + B = vproc1)
sh /tmp/glitchctl.sh vmargin off all; sh /tmp/glitchctl.sh vmargin max little   # then the same three lines
# leg mid-off2 (margin back to 0)
sh /tmp/glitchctl.sh vmargin off all        # then the same three lines
# legs perf-off / perf-max
sh /tmp/glitchctl.sh vmargin off all; sh /tmp/glitchctl.sh fix 500000 437000 659000; sh /tmp/glitchctl.sh gov performance
python3 /tmp/railwatch.py 5 20 --all; /tmp/glitchprobe -t 110 -m all -l /tmp/gp-Vperf-off.log | tee /tmp/gp-Vperf-off.txt
sh /tmp/glitchctl.sh vmargin max all; sh /tmp/glitchctl.sh fix 500000 437000 659000; sh /tmp/glitchctl.sh gov performance
python3 /tmp/railwatch.py 5 20 --all; /tmp/glitchprobe -t 110 -m all -l /tmp/gp-Vperf-max.log | tee /tmp/gp-Vperf-max.txt
# end
sh /tmp/glitchctl.sh restore          # vmargin 0, schedutil, limits, THP always
```
With each probe leg the Mac runs `sh tools/stress/loginloop.sh 600 2222` (t6v.sh does). Save the T6V files,
/tmp/gp-V*.log and `dmesg | grep -i vmargin` under research/captures/glitch1/.

### 6.5 Reading the result
First the rail check of each leg (railwatch, before the probe counts mean anything):
- "table: CSRAM differs from stock ... (vmargin active)" plus steady margins >= +0 on both rails = the firmware runs
  the effective table. Expected at mid: vproc1 868.75 -> 893.75 (N 4) -> 1050 mV (max); LL's own need 837.5 -> 862.5
  -> 1000 mV, vproc2 at least that. At max the firmware's rule gives vsram1 = vproc1 = 1050 and vsram2 = vproc2 =
  1000 mV, the state of the top OPPs.
- steady margin still negative by N steps ("BELOW") after the OPP change, rails as in mid-off = the firmware did not
  take the run-time update (flags that stay 1 point the same way). Then the run-time A/B is void: stop, restore,
  report; the boot-time parameter is the fallback (handoff "Image 23v", two more images).
- flags back at 0 = the firmware consumed the update [INF, the natural handshake; worth a FINDINGS line either way].
Then the counts (probe EVENT lines + login failures per leg; with about 5-20 events expected per leg, 0 is
significant, 1-2 is not: repeat the leg):
| Result | Meaning |
|---|---|
| mid-off fails, mid-4 and mid-max clean, mid-off2 fails again | voltage margin at the OPPs below the top one. mid-maxlittle clean = the LL/CCI rail (vproc2) alone; then the fix to design is an EEM-like floor / calibration for that rail, and the performance-governor failures need their own explanation (LL OPP 0, 6.6) |
| mid-4 fails, mid-max clean | margin is needed but more than 25 mV: bisect with `bash tools/stress/t6v.sh none mid-n8 mid-n16 mid-n32` (leg mid-n<N> = vmargin N all) |
| same rate in mid-off, mid-4, mid-max, with the rails confirmed raised | the vproc of the sub-top OPPs is not the cause at fixed OPPs. Voltage is then left only with what this cannot touch (6.6); the kernel mm line (THP, T4) gains weight |
| mid-off2 clean (or clearly unlike mid-off) although the table is stock again | the EEM flag / table re-read itself changes the firmware's behaviour. Confirm on a fresh boot with `t6v.sh none mid-off mid-flag` (mid-flag = `vmargin 0 all force`, the flag alone); a finding of its own: stock always sets the flag, mainline never did |
| perf-max unlike perf-off | only CCI OPPs below its OPP 0 can have changed there: CCI voltage matters (check the CCI idx and vproc2 in railwatch) |
| more events with a margin | unexpected; restore and report |
railwatch at perf-off also re-measures P20 (vproc2 below the table at LL OPP 0: "BELOW" lines for LL idx 0).

### 6.6 Limits
- It cannot raise OPP 0 of any domain: LL 2000 MHz stays at 1000 mV, L and B 2600 MHz at 1050 mV, CCI rows 0-2 at
  1000 mV. So it says nothing about the failures under the performance governor (except through CCI), and it cannot
  correct the firmware's own 962.5 / 987.5 mV at LL OPP 0 (P20).
- vsram cannot be set: the firmware keeps min(vproc + 100 mV, 1050 / 1000 mV).
- The rails are shared: a margin on LL also lifts CCI's supply and the other way round (same for L and B); the mask
  selects table rows, the rail follows the highest need.
- The firmware side of the run-time update is UNK and untested (6.3); every leg therefore checks the rail first.
- One boot is not a clean A/B in one respect: after the first change the firmware has seen the EEM flag (6.3). Order
  the legs as above and compare mid-off2 with mid-off.
- With `max` the clusters idle at 1.0 / 1.05 V at low frequency: more heat, shorter battery; watch maxT in the
  progress line. A diagnostic for supervised runs, not a setting. `glitchctl.sh restore` or a reboot ends it
  (nothing is stored; Linux writes no PMIC register).
- Not a fix. If margin turns out to matter, the per-OPP voltages have to come from something like the stock EEM
  (efuse calibration + temperature), not from a blanket offset.

## 7. Root cause found: the display driver uses SIMD registers in kernel context (2026-12-04 night, main session)
Status: cause OBS + DER (proved by a direct test and by the disassembly); fix built as image 23f, hardware result
below when it is in.

### 7.1 What ruled the rest out (all on hardware, captures/glitch1/)
- T1/T2/T4 on 23u2 (T12-progress.txt): fails with no load and with every load; fails pinned at top (performance),
  mid and low; one clean `thp never` leg.
- T4 repeat (T4r-progress.txt): THP never fails like THP always, 3 legs each. The clean leg was chance.
- T5 control on image 22 (mediatek_cpufreq_mcupm.mode=0, no cpufreq, LK clocks; T5c-progress.txt): 6 of 6 no-load legs
  fail (3-9 probe events, 0-6 login failures of 600), on cpu2, cpu3, cpu4, cpu5. So not our DVFS, not the rails the
  firmware sets, not transitions. Section 6 (vmargin) is moot for this fault.

### 7.2 The observation that pointed at the registers
glitchprobe ctx-bad events (T5c-all-probe-logs.txt): always exactly 16 bytes, all zero, at offsets 32..47 of a 64-byte
copy, i.e. one q register of glibc's memcpy (ldp q0,q1 / ldp q2,q3 ... stp). `mem` (integer code) never failed.

### 7.3 The direct test: tools/stress/fpcheck.c
One pinned worker per CPU loads a pattern into v0-v31, spins about 1 ms in a register-only loop (no memory access,
no syscall), stores v0-v31 and compares; FPCR/FPSR too. Binary /Volumes/rp4build/out-rp4pro/glitch/fpcheck (static).
Image 22, no load, 60 s, all CPUs (captures/run22c/03-fpcheck-60s.txt):
- cpu2: 3588 events in 101214 windows, every one "v31 got 0000...0000"; all other CPUs 0 events.
- 3588 / 60 s = 59.8 per second = the panel refresh rate.
The CPU is the one the earlier glitchprobe legs of that boot had moved to (ctl5, ctl6: cpu2).

### 7.4 The code
drivers/gpu/drm/mediatek/mediatek_v2/Makefile (as it came with the mt6891-linux tree we forked):
`# one vendor helper uses floating point; arm64 builds are -mgeneral-regs-only` /
`CFLAGS_REMOVE_mtk_drm_crtc.o := -mgeneral-regs-only`.
The helper: mtk_drm_crtc.c Msync code, `if (1000 * 1000 * 1000 / MSYNC_MIN_FPS < time_diff)` with
`#define MSYNC_MIN_FPS 46.1` (2 ucvtf + 2 fcmpe in mtk_drm_crtc_atomic_begin). Without the flag GCC uses SIMD
registers for struct clears and copies anywhere in the file: 26 functions in vmlinux of image 23, among them
mtk_crtc_vblank_irq, mtk_drm_crtc_atomic_begin, mtk_drm_crtc_atomic_flush, mtk_crtc_gce_flush, mostly
`movi v31.4s, #0` + `stp q31, q31` (scan: objdump, every function touching v/q/d registers; the rest of vmlinux
is arch crypto/NEON code inside kernel_neon_begin, and el0_svc's SVE flush). The 42 modules of the 23u2 tarball
(vendor Wi-Fi/BT included): no SIMD use at all.
Mechanism [DER]: the kernel does not save the user FPSIMD state on kernel entry (it is saved lazily, on a context
switch away from the task), so kernel code that writes v31 in IRQ or kthread context changes v31 of the user task
that owns the registers on that CPU. A zeroed v31 gives a zero 16-byte chunk in a memcpy, a wrong SHA-512 /
Ed25519 intermediate, a zero md_len: all the symptoms of section 1. The affected CPU is wherever the display
work runs, which moves over time (the per-leg CPU clustering).

### 7.5 The fix (image 23f)
Branch rp4pro-boot23f (local only) = rp4pro-boot23u2 + e2c3a5ba4 (Makefile: flag removal dropped; MSYNC_MIN_FPS
46.1 -> MSYNC_MIN_FPS_X10 461 and MSYNC_MIN_FPS_FRAME_NS = floor(1e10 / 461) = 21691973 ns; for an integer
time_diff `1e9 / 46.1 < time_diff` and `21691973 < time_diff` are the same condition) + 2603f9029 (firstboot23f).
The rebuilt mtk_drm_crtc.o has no SIMD/FP instruction. Every other branch built from this tree has the bug:
23, 23s, 23u2, 23u3, 23z, 23z2, 23v, 22, and the ROCKNIX boot_a (ada5beaf); cherry-pick e2c3a5ba4 into whatever
is built next.

### 7.6 Acceptance test
`/tmp/fpcheck -t 60` on all CPUs: 0 events (baseline about 3600 per minute on one CPU), repeated on at least two
boots and with the panel busy (RetroArch running); then t5ctl.sh-style legs: 0 probe events and 0 login failures
over at least 6 legs (baseline: every 6-leg set had events in 5-6 legs).
