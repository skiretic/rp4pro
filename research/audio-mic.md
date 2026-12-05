# Microphone capture plan (RP4 Pro, MT6893 + MT6359) - 2026-12-03 night, no device test

Status: plan only. Nothing built, nothing run. The owner confirmed that the handheld has a microphone: the pinhole
next to the D-pad (it was taken for an LED). Tags as in FINDINGS (OBS/DER/INF/UNK).

## 1. What stock uses
| ID | Tag | Finding | Source |
|---|---|---|---|
| MIC1 | OBS | One microphone: MTK_AUDIO_NUMBER_OF_MIC 1, MTK_DUAL_MIC_SUPPORT no, MTK_AUDIO_MIC_INVERSE no | vendor_a etc/audio_param/AudioParamOptions.xml (+ _vext) |
| MIC2 | OBS | Single-mic path "builtin_Mic_SingleMic": MISO0_MUX = MISO1_MUX = UL1_CH1, ADC_L_Mux = Left Preamplifier, PGA_L_Mux = AIN0 (DMIC muxes only set to their defaults) | vendor etc/audio_device.xml:194-205 |
| MIC3 | OBS | Headset mic "headset_mic_input": same chain with PGA_L_Mux = AIN1 | audio_device.xml:433-443 |
| MIC4 | OBS | AFE side: "Mic1_ADDA_TO_CAPTURE1_4CH" = UL1_CH1..CH4 <- ADDA_UL_CH1 (UL1 memif fed from the ADDA uplink) | audio_device.xml:846-856 |
| MIC5 | OBS | Stock codec DT has no dmic-mode / mic-type: vendor defaults "2 wire" and "DCC"; at runtime mic_type0 3, mic_type2 3 (3 = DCC) | device-snapshot/dmesg.txt:3865-3867, 4045 |
| MIC6 | OBS | Stock card links AP_DMIC/AP_DMIC_CH34 to the dummy DAI (no digital mic hardware) | dmesg.txt:4013-4014 |
| MIC7 | DER | So the built-in mic is an analog (AMIC) capsule on MT6359 AIN0, biased by MICBIAS0, in DCC mode, digitized by the MT6359 left ADC and sent to the AFE over MTKAIF MISO0 (ADDA UL ch1). Headset mic = AIN1 + MICBIAS1 on the same left ADC. |
| MIC8 | INF | DCC for the headset mic too (stock reads no mic-type at all; ACCDET mic-mode 2 is the DCC headset mode). Confirm by ear. |

## 2. What our tree has (rp4pro-boot21/22/23, mt6893-rp4pro sound card)
- Codec: mainline mt6359.c already has the whole uplink (AIN0/1/2, PGA_L/R Mux, ADC_L/R Mux, UL_SRC_MUX,
  MISO0/1/2_MUX, MIC_BIAS_0/1/2, AIF1 Capture, "PGA1/2/3 Volume") with the same control names as the stock HAL.
- MT6359 DT node `audio-codec` (mt6893-retroid-rp4pro-audio.dtsi:50) has NO mediatek,mic-type-N: the 21v boot logs
  "failed to read mic-type-0/1/2, use default (0)" = MIC_TYPE_MUX_IDLE (research/captures/run21v/21v-dmesg.txt).
  With IDLE the PGA_L/R events skip the DCC precharge and DCCEN of the preamplifier (mt6359.c mt_pga_l_event) and
  mt_dcc_clk_connect() never connects the DCC clock: an AC-coupled (ACC) front end instead of the stock DCC one.
  MICBIAS0 is set to 1.9 V for every type except the two ECM ones.
- AFE: mt8192-afe-pcm has the UL1 memif and the "UL1_CHn ADDA_UL_CH1" mixers; mt8192-dai-adda handles ADDA capture
  (MTKAIF RX config) and mt8192-afe-gpio switches "aud_dat_miso_on/off" (already in our DT, MISO GPIO218/219).
- Machine driver sound/soc/mediatek/mt8192/mt6893-rp4pro.c: playback only. Playback_1 FE (DL1), ADDA_BE and
  ADDA_CH34_BE are `playback_only`; no capture FE; MTKAIF calibration deliberately skipped (comment at line ~113:
  "it only aligns the PMIC->AP (MISO, capture) phase, and this card has no capture link yet").
- Pin config: the 21v dmesg shows "Invalid pull argument / pin_config_group_set op failed for group 216 / 218" when the
  card probes: the *_off states for MOSI dat0 (GPIO216) and MISO dat0 (GPIO218) still fail their R1R0 pull. The *_on
  states use bias-disable and apply, so this does not block capture, but the off state of MISO0 is not what stock sets.

## 3. Missing pieces (in order)
1. DT (mt6893-retroid-rp4pro-audio.dtsi, audio-codec node): `mediatek,mic-type-0 = <3>; mediatek,mic-type-1 = <3>;
   mediatek,mic-type-2 = <3>;` (DCC, as stock). No dmic-mode (no DMIC).
2. Machine driver:
   - FE "Capture_1": `COMP_CPU("UL1")`, dynamic, capture_only, `mtk_soundcard_common_capture_ops` (as
     mt8192-mt6359-rt1015-rt5682.c capture1), 48 kHz, 1-2 channels.
   - ADDA_BE: drop `playback_only` (it becomes the playback and capture BE; AIF1 Capture of the MT6359 DAI 0).
     ADDA_CH34_BE stays playback-only (the 3rd ADC / MISO2 is not used: one mic).
   - MTKAIF calibration in rp4pro_mt6359_init(): port mt8192_mt6359_mtkaif_calibration() (enable calibration on the
     codec, sweep the 0..42 MISO phases, pick the per-lane phase, store afe_priv->mtkaif_chosen_phase /
     mtkaif_phase_cycle, disable). Without it the MISO samples can be shifted or corrupt (protocol 2 CLK_P2 assumes a
     calibrated phase). It powers MISO pins and the ADDA UL briefly at card init; log the chosen phases.
3. Userspace routing (amixer, until a UCM exists), built-in mic:
   `MISO0_MUX UL1_CH1`, `MISO1_MUX UL1_CH1`, `UL_SRC_MUX AMIC`, `ADC_L_Mux 'Left Preamplifier'`, `PGA_L_Mux AIN0`,
   `'UL1_CH1 ADDA_UL_CH1' on`, `'UL1_CH2 ADDA_UL_CH1' on` (mono mic on both channels), `'PGA1 Volume'` low first.
   Headset mic: the same with `PGA_L_Mux AIN1`. A jack script (rp4-jack already switches the output profile) can
   switch AIN0/AIN1 when ACCDET reports a 4-pole plug; check that the card's jack reports SND_JACK_MICROPHONE.
4. Optional: fix the *_off pulls (R1R0 argument accepted by the mt6893 pinctrl table for GPIO216/218), so the off
   states apply fully.

## 4. Test plan for later (owner present; nothing writes outside the audio blocks)
1. Boot an image with 1-2; dmesg: no "failed to read mic-type", the calibration line with the chosen phases.
2. `arecord -l` shows Capture_1. Route as in 3, `arecord -D hw:0,<dev> -f S16_LE -r 48000 -c 2 -d 5 /tmp/m.wav`,
   speak at the pinhole, then `aplay /tmp/m.wav` over the headphones (not the speakers: feedback).
3. Silence/hiss only -> MICBIAS0 voltage (PMIC AUDENC_ANA_CON15/16 via the pwrap regmap dump), mic type, MISO pins
   mux state (debugfs pinctrl GPIO218 mode 1), calibration phase; loud periodic noise -> calibration.
4. Headset: 4-pole headset, `PGA_L_Mux AIN1`, same recording.

UNK: the PGA gain stock uses (stock audio_param Record/VoIP XMLs carry it; RecordVol_AudioParam.xml extracted to
/Volumes/rp4build/audio-vendor/xp/, vendor data, not in git); whether the pinhole capsule needs a different MICBIAS
voltage than the 1.9 V that mainline mt6359 sets.

## 5. Kernel work done (2026-12-04, agent, no device access)

Tags here: BUILT = compiled/linked in obj-mic, VERIFIED = checked at object/DTB level,
ASSUMED = needs the handheld.

Branch `rp4pro-mic` (local only, never pushed) in worktree /Volumes/rp4build/wt-mic, on rp4pro-boot24
(2903472ba). Tip 23be596c2. Patches: kernel/rp4pro-boot/patches-run23/mic/0001-0004.

| # | Commit | File | What |
|---|---|---|---|
| 1 | bc1b626b0 | mt6893-retroid-rp4pro-audio.dtsi | `mediatek,mic-type-0/1/2 = <3>` (DCC) in the MT6359 audio-codec node (s3 item 1) |
| 2 | ebae54930 | mt6893-retroid-rp4pro-audio.dtsi | MTKAIF *_off states: plain `bias-pull-down;` instead of `<MTK_PUPD_SET_R1R0_01>` (s3 item 4) |
| 3 | 18193b9e1 | sound/soc/mediatek/mt8192/mt6893-rp4pro.c | FE "Capture_1" (UL1, dynamic, capture_only, common capture ops, 48 kHz, 1-2 ch); ADDA_BE no longer playback_only; ADDA_CH34_BE unchanged |
| 4 | 23be596c2 | same | MTKAIF calibration port in the ADDA_BE init (rp4pro_mtkaif_calibration), result always logged with dev_info |

Notes on the changes:
- Commit 2 cause (VERIFIED in source): GPIO196-199 and 214-219 are MTK_PULL_PU_PD_TYPE in
  drivers/pinctrl/mediatek/pinctrl-mt6893.c (mt6893_pull_type, lines 795-806), not R1R0 pins (unlike msdc1).
  mtk_pinconf_bias_set_pu_pd() (pinctrl-mtk-common-v2.c:603) only accepts 0/1, so the argument 101 gave the
  run-21v "Invalid pull argument / group 216 / 218". Stock live.dts uses plain `bias-pull-down;` for the same
  states. Optional for capture (the *_on states always applied); drop it if it causes any playback change.
- Commit 4 port check (VERIFIED by reading): the vendor mt6885-mt6359.c calibration (MiCode
  Xiaomi_Kernel_OpenSource cezanne-r-oss, public) is the same sequence as mt8192: AFE_AUD_PAD_TOP 0x38/0x39,
  CKSYS_AUD_TOP_CFG 0x032c / CKSYS_AUD_TOP_MON 0x0330 (vendor mt6885-afe-clk.h = mt8192-afe-clk.h), phases
  0..42, done bits 28-30, cycle nibbles 0-11. The AFE private fields (mtkaif_chosen_phase[4],
  mtkaif_phase_cycle[4], mtkaif_calibration_num_phase, topckgen) exist in mt8192-afe-common.h:144-146 and the
  topckgen regmap is the AFE's `mediatek,topckgen` = topckgen@10000000 (mt6893.dtsi:285, size 0x1000). No
  register-layout difference found, so the port is 1:1. Only changes: pm_runtime_resume_and_get is checked,
  the 3 lanes are a loop, and the result line is dev_info instead of dev_dbg.
- The calibration runs once when the card binds (module load of mt6893-rp4pro). It switches the MOSI/MISO
  pins (both ADDA and ADDA_CH34) on for the sweep and back off after, like mt8192.
- Card build type (VERIFIED in obj-mic/.config): CONFIG_SND_SOC_MT6893_RP4PRO=m, SND_SOC_MT8192=m,
  SND_SOC_MT6359=m, SND_SOC_MT6359_ACCDET=m: the card is a MODULE (mt6893-rp4pro.ko), as in build23.sh WANT.
  The DTB is NOT a module: CONFIG_MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO=y embeds
  arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb in the Image, so commits 1-2 need a new Image, while
  commits 3-4 alone could be tested by swapping mt6893-rp4pro.ko (same kernel release only).

### 5.1 What was built and verified (BUILT / VERIFIED)
- Config = image 24 fragments (rp4pro_defconfig rp4pro_drm_gpu_audio rp4pro_wifi rp4pro_misc rp4pro_usb
  rp4pro_24 rp4pro_ufs_mod), INITRAMFS_SOURCE emptied (no cpio needed for a compile check). Obj dir
  /Volumes/rp4build/obj-mic. `make Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb` rc 0,
  release 7.3.4-rp4pro-g23be596c2556 (not dirty). This Image is NOT packed and not meant to be booted as is
  (empty initramfs); build image 24+mic with the normal flow instead.
- mt6893-rp4pro.o rebuilt with W=1: no warnings. No CFLAGS changed.
- mt6893-rp4pro.ko: strings "Capture_1", "Playback_1", "ADDA_BE", the three "mtkaif calibration ..." messages;
  undefined symbols mt6359_mtkaif_calibration_enable/_disable, mt6359_set_mtkaif_calibration_phase,
  mt8192_afe_gpio_request, mtk_soundcard_common_capture_ops (all exported by the existing modules; modpost
  passed). The calibration function is inlined into rp4pro_mt6359_init (no separate symbol).
- objdump of mt6893-rp4pro.ko: no FP/SIMD register use (0 matches for v/q/d registers, fmov, movi).
- dtc of both mt6893-retroid-rp4pro-drm-gpu-audio.dtb and the embedded rp4pro-drm-gpu-audio-board.dtb:
  audio-codec has mediatek,mic-type-0/1/2 = <0x03>; the six off-state pin groups (0xd600/0xd700, 0xd800/0xd900,
  0xc400, 0xda00, 0xc700) carry `bias-pull-down;` with no argument. The only dtc warning is the old
  audio-controller interrupts one from mt6893-retroid-rp4pro.dts:247 (not from these commits).
- Control names in tools/audio/mic-test.sh checked against the source: mt6359.c widgets PGA_L_Mux (AIN0/AIN1),
  ADC_L_Mux ("Left Preamplifier"), UL_SRC_MUX (AMIC), MISO0_MUX / MISO1_MUX (UL1_CH1), AIF Out Mux
  ("Normal Path"), kcontrol "PGA1 Volume" (0..4 = 0..24 dB, 6 dB steps); AFE "ADDA_UL_Mux" (MTKAIF) and mixers
  "UL1_CH1 ADDA_UL_CH1", "UL1_CH2 ADDA_UL_CH1". DAPM names a mux control after its widget and a mixer
  switch "<widget> <switch>" (soc-dapm.c dapm_create_or_share_kcontrol). The level analysis part of the
  script was run in the Debian VM on synthetic WAVs (sine, all-zero, clipping) and gives the right verdicts.

### 5.2 Not verified (ASSUMED, needs the handheld)
- That the calibration finds phases on MT6893 + MT6359 (the test pulse loop could time out: "FAILED" line).
- That the MTKAIF MISO lanes carry data, that the capsule needs MICBIAS0 = 1.9 V (mainline default), and the
  right PGA gain (stock value still UNK).
- That DCC (type 3) is right for the headset mic (MIC8 is INF), and that ACCDET and the AIN1/MICBIAS1 capture
  path do not fight over MICBIAS1 while a headset is in.
- That the new off-state pulls do not change playback (stock behaviour, but never applied on our kernel).
- Card device number of Capture_1 (expected 1; the script reads it from `arecord -l`).

### 5.3 Test steps
1. Build image 24 + these 4 commits with the normal flow (a new Image is required for the DT commits),
   boot, load the modules as usual.
2. `dmesg | grep -iE 'mic-type|mtkaif'`: expect NO "failed to read mic-type" and one line
   `mtkaif calibration done: chosen phase a/b/c, cycle x/y/z ...` with a, b, c >= 0. No "Invalid pull
   argument" / "pin_config_group_set op failed" lines from the card.
3. Copy tools/audio/mic-test.sh to the handheld, run `sh mic-test.sh` and speak at the pinhole next to the
   D-pad for 5 s. It prints the routing, records /tmp/m.wav (hw:rp4pro,<Capture_1>, S16_LE 48 kHz 2 ch) and
   per channel peak / RMS / DC with a verdict. Then plug headphones and `aplay -D hw:rp4pro,0 /tmp/m.wav`.
4. `PGA=2 sh mic-test.sh` (or 0) to adjust. Headset: plug a 4-pole headset, `sh mic-test.sh headset`.

### 5.4 What each failure would mean
| Symptom | Likely cause | Next check |
|---|---|---|
| no Capture_1 in `arecord -l` | old mt6893-rp4pro.ko loaded, or card bind failed | `modinfo mt6893-rp4pro` vermagic, dmesg rp4pro |
| "mtkaif calibration FAILED ... no test done" | topckgen test pulse not running on MT6893 (clock to CKSYS_AUD_TOP, MTKAIF clk pin) | last monitor value in the line; capture may still work uncalibrated |
| chosen phase -1 on a lane | that lane never changed cycle across 0..42 (no loopback data) | MISO pin states (debugfs pinctrl GPIO218/219 mode 1 during capture) |
| arecord error / I/O error | DPCM route not complete (ADDA BE not started) or AFE UL1 IRQ | dmesg, `cat /sys/kernel/debug/asoc/rp4pro/dapm/*` |
| "DEAD: every sample is 0" | no data over MTKAIF: UL path not powered (PGA/ADC/UL_SRC), MISO pins, AFE ADDA UL | PMIC MTKAIF_MON / AFE ADDA_UL_SRC_CON0 via audio-diag.sh dump while recording |
| "near silence" with moving samples | ADC runs but no mic signal: MICBIAS0 off/wrong, wrong AIN, wrong mic type | PMIC AUDENC_ANA_CON15/16 (MICBIAS), try PGA=4, try `headset` |
| loud periodic noise / garbage | MTKAIF phase wrong (calibration result bad) | compare chosen phases between boots |
| clipping at PGA 0 | gain far too high (unlikely) or DC stuck at rail | DC value printed by the script |
| headset: silence, built-in works | ACCDET holds MICBIAS1 / wrong type for AIN1 | ACCDET state, MIC_BIAS_1 event |
