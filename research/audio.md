# Audio: speakers + 3.5 mm headset jack on mainline (RP4 Pro, MT6893)

Agent report, 2026-12-02. No device commands were run; everything below comes
from the stock snapshot, the fw 167 dumps and the kernel tree.
Tags: OBS = seen in a cited file, DER = derived mechanically from OBS,
INF = inference (with what would confirm it), UNK = open, EXT = outside source.

Kernel work: branch `rp4pro-audio` (worktree /Volumes/rp4build/wt-audio, on
rp4pro-boot a090e0c44; commits 23e5483fa, aab1353da, f0300052d), build in
/Volumes/rp4build/out-audio (Image.gz + modules + dtbs, rc 0, W=1 clean for
the new files; only pre-existing dtsi warnings), patches 0001-0003 in
kernel/audio/.

## 1. Hardware

| ID | Tag | Finding | Source |
|---|---|---|---|
| A1 | OBS | AFE `mt6885-afe-pcm@11210000`, "mediatek,mt6885-sound", 0x2000 regs, audio SRAM @0x11212000 (96 KiB); stock driver mt6885-audio probes, 59 DAIs | device-snapshot/live.dts:5245, dmesg.txt:3903-3929 |
| A2 | OBS | Machine "mediatek,mt6885-mt6359-sound": audio-codec = mt6359_snd, speaker-codec = speaker_amp, mtk_spk_i2s_out = 3, mtk_spk_i2s_in = 0 | live.dts:9345-9358 |
| A3 | OBS | Codec = MT6359 (MT6359P) internal codec ("mediatek,mt6359-sound", over pwrap); stock: dmic 2-wire, mic type DCC (defaults) | live.dts:3322, dmesg.txt:3864-3869 |
| A4 | OBS | Speaker amps: 2x Awinic on i2c7 (0x11d03000, 400 kHz) at 0x58 (dev_index 0) and 0x5a (dev_index 1); chip id 0x76 read back on both, "product is pid_76 class"; no reset GPIO, no supplies in DT | live.dts:7150-7185, dmesg.txt:3870-3900 |
| A5 | DER | 0x76 = AW87390 (mainline aw87390.h AW87390_CHIP_ID); the vendor ACF names every entry "aw87390" | sound/soc/codecs/aw87390.h:149, vendor firmware/aw87xxx_acf.bin |
| A6 | OBS | AW87390 tuning: vendor/firmware/aw87xxx_acf.bin (1596 B, project A2076, author 950): per amp a monitor section, profile 0 Music (33 reg writes ending SYSCTRL=0x07), profile 10 Receiver, profile 11 vendor "Off". Also firmware/awinic_params.bin (13640 B, for the awinic.audio.effect.so HAL effect, not the kernel) | super.img vendor_a (extracted), dmesg.txt:6106-6209 |
| A7 | OBS | `speaker_amp@34` on i2c6 = "mediatek,speaker_amp", the MTK smart-PA probe stub; stock reports `mtk_spk_type 0` and "mtk_spk_i2s_mck no use" | live.dts:7282-7288, dmesg.txt:3902,3935-3936 |
| A8 | DER | type 0 = no smart PA detected -> there is no I2S speaker amp on this board; i2s3/i2s0 settings in the stock card are unused defaults | A7 |
| A9 | OBS | Stock HAL paths (vendor/etc/audio_device.xml): speaker_output = "DAC In Mux"=Normal Path + "LOL Mux"=Playback; headphone_output = HPL/HPR Mux = Audio Playback; ext_speaker_output = "Ext_Speaker_Amp Switch" | audio_device.xml:10-65 |
| A10 | DER | Speaker chain = AFE -> MTKAIF ch3 -> MT6359 DAC_3RD -> LINEOUT L -> AW87390 (analog input) -> speakers. LOL is one channel, and nothing else is switched for the speaker, so both amps sit on LINEOUT L | A9 + mainline mt6359.c routes {"LOL Mux","Playback","DAC_3RD"} |
| A11 | INF | Stock speakers are therefore mono. Confirm: on stock, `tinyplay` a left-only file and listen to both speakers | A10 |
| A12 | OBS | Headset jack = MT6359 ACCDET: mic_vol 8, plugout_deb 1, mic_mode 2, pwm 0x500/0x500 fall 1 rise 0x1f0 (headset-mode-setting), 3-key thresholds 80/220/400, internal EINT resistor; stock hooks PMIC irq 133 (accdet) + 134 (accdet_eint0); input device "ACCDET" | live.dts:7860-7872, dmesg.txt:1681-1698, stock config ACCDET_SUPPORT_EINT0=y |
| A13 | OBS | Retroid GPIO driver lists speaker_en, speaker_pa_power, boost_en with pin -2 (not provided) -> no amp enable GPIOs on this board | dmesg.txt:2910-2920 |
| A14 | OBS | odin_fpga gpio_audio_channel = GPIO11 exists in the tree (FPGA/HDMI sibling design) | live.dts:5702 |
| A15 | UNK | Whether GPIO11 / an audio switch is populated on RP4 Pro. Nothing in the speaker/headphone HAL paths touches it | A14 |
| A16 | OBS | MTKAIF pads (stock pin states = chopin's): clk GPIO214/215, MOSI GPIO216/217, MOSI ch34 GPIO196, MISO GPIO218/219, MISO ch34 GPIO199, mode 1 | live.dts aud_* states (decoded) |
| A17 | OBS | Stock kernel: SND_SOC_MT6885(_MT6359)=y, SND_SOC_AW87XXX=y, MTK_ACCDET=y | research/stock-kernel-4.19.191.config |
| A18 | UNK | Microphone: no built-in mic path was investigated (stock has builtin_Mic_Mic1 = AIN0 + MISO; whether the RP4 Pro has a mic at all is UNK) | audio_device.xml:67-81 |

Summary: AFE (mt6885 family) -> MT6359 codec over MTKAIF; headphones on
MT6359 HPL/HPR; speakers = MT6359 LINEOUT L -> 2x AW87390 analog amps on i2c7
0x58/0x5a (I2C only for enable + tuning). No I2S, no smart PA, no GPIOs.

## 2. Mainline / fork support

| Block | Fork (MT6891-Mainline 7.3.4) | Notes |
|---|---|---|
| AFE | OBS: no mt6885/mt6893 AFE driver; the fork reuses the **mt8192 AFE** (`mediatek,mt6893-audio` in mt8192-afe-pcm.c:2349), with an optional reset and a runtime-resume fix for this SoC | DER: register layout is the same generation (the stock DT clock list is the mt8192 list plus scp_sys_audio and a split div5); EXT: chopin plays through it (I2S3 + CS35L41), docs chopin/linux/05-audio.md |
| Audio MTCMOS | OBS: mt6893-pm-domains.h has the AUDIO domain; mt6893.dtsi describes only that domain under the SPM power-controller | rp4pro first-boot tree disables the power-controller -> audio needs it re-enabled (done in the audio tree) |
| audsys clocks | OBS: clk-mt6893-afe.c (COMMON_CLK_MT6893_AUDSYS=y) | shared regmap with the AFE; see the chopin cache-only bug below |
| MT6359 codec | OBS: mainline mt6359.c (mfd cell "mt6359-sound"); needs a PMIC child `audio-codec`/`mt6359codec`, which mt6893.dtsi lacks (probe -EINVAL otherwise) | added in the audio tree |
| ACCDET | OBS: mainline mt6359-accdet.c, but its driver name "pmic-codec-accdet" never matches the mfd cell "mt6359-accdet" and it has no id/of table -> never binds (chopin-pmic.dtsi:50 notes "no mainline accdet driver") | fixed: id table (patch 0001) |
| AW87390 | OBS: mainline aw87390.c + aw88395 ACF lib, compatible "awinic,aw87390", awinic,audio-channel selects dev_index | vendor ACF is the same container format; needs the profile-11 entries dropped (tools/aw87390-acf.py) |
| Machine driver | OBS: fork has mt6893-mt6359.c for chopin (I2S3 + CS35L41 only, MT6359 not wired, no jack) | new RP4 card (patch 0002) |

MT8192 AFE vs MT6893 (DER/INF): same AFE v3 family the mt8192 upstream
driver was derived from: DL1-DL12 / UL1-UL8 memifs, ADDA + ADDA_CH34 (MTKAIF
2-wire with 3rd DAC), I2S0-I2S9, TDM, PCM, HW gain, the same CONN matrix
names. Proven on MT6893 hardware (EXT, chopin): memif DL1, IRQ, I2S3, clocks,
MTCMOS. Not proven on MT6893: the ADDA/MTKAIF DL path (chopin's mic used ADDA
UL per its doc, but the fork's chopin card has no ADDA link).

chopin lessons that apply (EXT, MT6891-Mainline docs
chopin/linux/archive/AUDIO-HANDOFF.md): (1) the audio MTCMOS must be on via
the SPM power-controller; (2) do not reset audiosys (TOPRGU audio bit took the
display down); (3) the audsys clock gates share the AFE regmap: writes while
cache-only were lost, leaving aud_afe (AUDIO_TOP_CON0 bit 2) closed ->
no memif fetch, no period IRQ. The fork fixed the resume order; the RP4 card
checks the bit on every hw_params and logs if it ever finds it closed.

## 3. What is on branch rp4pro-audio (builds clean)

Patches (kernel/audio/):
1. `ASoC: mt6359-accdet: match the mt6359-accdet MFD cell` - platform id table.
2. `ASoC: mediatek: mt6893: add Retroid Pocket 4 Pro machine driver` -
   sound/soc/mediatek/mt8192/mt6893-rp4pro.c, SND_SOC_MT6893_RP4PRO,
   compatible "retroid,rp4pro-sound". FE Playback_1 (DL1, 1-2 ch, 44.1/48 kHz);
   BE ADDA_BE (MTKAIF ch1/2 -> MT6359 aif1) and ADDA_CH34_BE (ch3/4 -> aif2);
   MTKAIF protocol 2 CLK_P2 (as mt8192/mt8195), no calibration (capture only);
   amps as aux devices from `aux-devs`; widgets/pin switches "Headphones",
   "Speakers"; ACCDET jack via `mediatek,accdet` (defers until ACCDET binds),
   jack pins: HP on plug, speakers off on plug (invert).
3. `arm64: mt6893: rp4pro: audio stage 1 board tree` -
   mt6893-retroid-rp4pro-audio.dts (+ kernel/rp4pro-audio-board.dts,
   MT6893_EMBEDDED_DTB_RP4PRO_AUDIO, configs/rp4pro_audio.config):
   SPM power-controller on (audio domain only), MT6359 `audio-codec` child +
   `#sound-dai-cells`, ACCDET properties from stock, i2c7 on with the two
   AW87390 (prefixes Spk0/Spk1, channels 0/1), the 10 MTKAIF pin states
   (PUPD pins: pulls need MTK_PUPD_SET_R1R0_xx, like msdc1), the sound node
   with routing Headphone L/R -> Headphones, LINEOUT L -> Spk0/Spk1 IN,
   Spk0/Spk1 OUT -> Speakers.

Build: `make O=/Volumes/rp4build/out-audio rp4pro_defconfig rp4pro_audio.config`
then `Image.gz modules dtbs` in the debian VM. All sound parts are modules
(snd-soc-mt8192-afe, snd-soc-mt6359, snd-soc-mt6359-accdet,
snd-soc-aw87390, snd-soc-aw88395-lib, mt6893-rp4pro).

Firmware: `tools/aw87390-acf.py <vendor aw87xxx_acf.bin> aw87390_acf.bin`
drops the two profile-11 entries (mainline rejects dev_profile >= 11 and
would fail the whole load) and rebuilds offsets; every section CRC8 is
re-checked (poly 0x8C lsb, all 8 vendor CRCs match). Result: 6 entries,
1336 B, sha256 d71e5941..., in /Volumes/rp4build/audio-vendor/fw/. Install as
/lib/firmware/aw87390_acf.bin in the rootfs (vendor blob: keep out of git).
Source vendor image: vendor_a from dumps/fw167-adb/super.img (LP metadata
parsed by hand, ext4), extracted to /Volumes/rp4build/audio-vendor/.

## 4. Staged test plan (device steps need the owner's go-ahead)

Stage 0 - boot the audio kernel (Image from out-audio, modules + firmware in
the netboot rootfs). Expect, no sound yet:
- `dmesg | grep -iE 'scpsys|mtk-pm|11210000|mt6359|accdet|aw87390|rp4pro'`
- power domain "audio" registered; AFE probes (no "init clock error");
  `ls /sys/bus/platform/drivers/mt6359-sound/` bound; ACCDET bound
  ("accdet caps=" line); two `aw87390 7-0058/7-005a` (chip id 0x76) and
  firmware loaded at card bind; `cat /proc/asound/cards` shows `rp4pro`.
- If the AFE register access hangs: the audio MTCMOS is not up -> check
  `/sys/kernel/debug/pm_genpd/pm_genpd_summary`.
- If i2c7 NACKs: pins not muxed (preloader gpio_init assumed, INF) -> add
  i2c7 pinctrl (GPIO124/125).

Stage 1 - headphones (no amps involved):
```
amixer -c rp4pro cset name='ADDA_DL_CH1 DL1_CH1' 1
amixer -c rp4pro cset name='ADDA_DL_CH2 DL1_CH2' 1
amixer -c rp4pro cset name='DAC In Mux' 'Normal Path'
amixer -c rp4pro cset name='HP Mux' 'Audio Playback'
amixer -c rp4pro cset name='Headset Volume' 0,0   # check range first; low!
speaker-test -D hw:rp4pro,0 -c 2 -r 48000 -t sine -f 440 -l 1
```
Start with earphones away from the ears. Then plug/unplug: `evtest` on the
"rp4pro Headset Jack" input, and `amixer cget name='Headphones Jack'`.

Stage 2 - speakers:
```
amixer -c rp4pro cset name='ADDA_DL_CH3 DL1_CH1' 1
amixer -c rp4pro cset name='LOL Mux' 'Playback'
amixer -c rp4pro cset name='Lineout Volume' <low>
amixer -c rp4pro cset name='Speakers Switch' on
speaker-test -D hw:rp4pro,0 -c 2 -r 48000 -t sine -f 440 -l 1
```
Expect both AW87390 to get the Music profile at stream start (SYSCTRL 0x07).
Speaker plays the left channel only (ADDA_DL_CH3 offers DL1_CH1 only; A10).
A plughw/route downmix in userspace or "LOL Mux"=Playback_L_DAC are the
alternatives. If silent: `i2cget -y 7 0x58 0x01` (expect 0x07 while
playing); `devmem 0x11210000` bit 2 must be 0 while playing.

Stage 3 - jack switching and buttons; then a UCM profile / boot script with
the controls above (no persistent state is set by the driver).

## 5. Gaps (honest list)

- Nothing here has run on hardware. Every probe/route is INF until stage 0-2.
- ADDA/MTKAIF playback on MT6893 is unproven in this fork (chopin uses I2S3).
- The audio MTCMOS is switched by mtk-pm-domains for the first time on RP4;
  with pd_ignore_unused it stays on after boot (power cost).
- Mono speaker (left channel) until a downmix is set; left/right amp
  placement UNK (A11).
- MT6359 analog gain defaults are unknown; start low. No vendor gain table
  was ported (stock audio_param XMLs hold the tuning).
- No capture: built-in mic (UNK whether fitted), headset mic and MTKAIF
  calibration are not wired.
- No UCM; routes must be set by amixer.
- ACCDET: upstream defaults for eint-level-pol (8), eint-detect-mode (4) and
  eint-trig-mode (0) are used; stock values for those are UNK.
- The audio tree is a separate stage tree (like -gpu/-drm); combining with
  the GPU/DRM trees is not done.
- awinic_params.bin and the HAL effect (awinic.audio.effect.so) are not used.
- i2c7 pinmux relies on the boot chain (INF, as i2c5 works without pinctrl).

## 6. Run 11 result and root cause (2026-12-02)

Run 11 (image 11, kernel 0dc7b4b4e): card up, amps bound on i2c-2 (= i2c7 controller), ACF
loaded, LOL path fully powered (AFE DL1 -> ADDA_CH34 -> DAC_3RD -> LOL Mux -> LINEOUT L -> Spk0/1),
amps 01..04 = 07 0c 08 05 = stock Music profile, DMA running at 48 kHz. Speakers silent.

| ID | Tag | Finding | Source |
|---|---|---|---|
| A19 | OBS | Stock HAL build options: MTK_AUDIO_SPEAKER_PATH = int_hp_buf, SPK_PATH_HP = yes, RCV_PATH_INT = yes (no SPK_PATH_LO) | vendor etc/audio_param/AudioParamOptions.xml (+ _vext) |
| A20 | OBS | speaker_pga uses the HP PGA table (0 = +8 dB .. 18 = -10 dB) under SPK_PATH_HP; stock Music on SPK = index 4 (+4 dB), Ring/Notif SPK 10; HS 9 (-1 dB) | PlaybackVolAna_ParamUnitDesc.xml / _AudioParam.xml |
| A21 | OBS | Vendor card widget Ext_Speaker_Amp (SPK) has inputs LINEOUT L, "Headphone L Ext Spk Amp", "Headphone R Ext Spk Amp"; audio_device.xml ext_speaker_output = "Ext_Speaker_Amp Switch" | vendor mt6885-mt6359.c (Xiaomi cezanne-r-oss, public), audio_device.xml:60-65 |
| A22 | DER | Speakers = HPL/HPR (stereo) -> 2x AW87390, in parallel with the jack. "speaker_output" (LOL) in audio_device.xml is a generic MTK entry, unused here. A10/A11 (mono LOL) are WRONG | A19-A21 |
| A23 | OBS | Vendor AFE ADDA CH34 DL and MT6359 3rd-DAC/LOL sequences equal mainline (same widgets, routes, SRC regs, AUDDEC_ANA_CON7 0x3113/0x311b, AFUNC_AUD_CON9/11); only diff: vendor DL GPIO is a DAPM supply and also writes GPIO_MODE2/3 directly | vendor mt6885-dai-adda.c / mt6359.c vs tree |
| A24 | INF | The LOL path most likely worked electrically and drove an unconnected pin. Confirm: `audio-diag.sh hp` on image 11 gives sound | A22 |

Ranked causes of the run 11 silence:
1. (A22, high) wrong analog output: amps hang off the HP buffer, not LINEOUT L. Fix 0004.
2. (low) MTKAIF ch3 lane (GPIO196 / PMIC dat_mosi2) not carrying data: irrelevant once on ch1/2;
   the dump still shows it (PMIC MTKAIF_MON1 bits 15:12, MON5; AFE 3RD_DAC SRC/SDM MON).
3. (low) PMIC MOSI pads: vendor also writes GPIO_MODE2 = 0x249 directly, mainline only SET/CLR;
   the dump reads GPIO_MODE2 (expect low 12 bits 0x249 while playing).
4. (very low) gain: -20 dBFS at LO -10 dB into the amps is audible; amp regs equal stock.

Fix (branch rp4pro-audio-hp on rp4pro-boot 0dc7b4b4e, commit 0c8cd7016,
kernel/audio/0004-arm64-mt6893-rp4pro-speakers-are-on-the-MT6359-headp.patch): Spk0 IN /
Spk1 IN from "Headphone L/R Ext Spk Amp". User-space path for speakers and jack:
ADDA_DL_CH1 DL1_CH1 = 1, ADDA_DL_CH2 DL1_CH2 = 1, DAC In Mux = Normal Path, HP Mux =
Audio Playback, Headset Volume 18 -> up to 4 (stock speaker), Speakers Switch on. Jack pins
still turn the amps off on plug (stock behaviour: amps share the HP buffer).

Diagnostic (read-only registers; amixer only): tools/audio-diag.sh
- image 11, no rebuild: `W=/tmp tools/audio-diag.sh hp` (keeps the LOL path on so DAPM powers
  the amps; the HP buffer powers through the open "Headphone L/R Ext Spk Amp" outputs).
  Listen during sine / stereo / left / right. Sound = A22 confirmed; left/right file tells which
  amp is HPL.
- `tools/audio-diag.sh lol` = the run 11 path with the same dump, for comparison.
- Fixed tree: `IMG11=0 W=/tmp tools/audio-diag.sh hp`.
- Dumps via /sys/kernel/debug/regmap/<pwrap>/registers (PMIC, one dd read per register, line
  11 B) and <audio-controller>/registers (AFE, line 15 B; non-volatile values are the regmap
  cache), AW87390 regs 0-5 via i2cget, AP pinmux of GPIO196/214-217. Expected values are
  printed next to each line (from the vendor/mainline sequences; no stock live dump exists).
- If silent on hp: check PMIC AUDDEC_ANA_CON0 = 0x3aff, ZCD_CON2, MTKAIF_MON1 sync/data bits
  toggling between the two reads, MON4 changing, FIFO_LOG_MON1 = 0, GPIO_MODE2 & 0xfff = 0x249;
  AFE ADDA_DL_SRC2_CON0 = 0x83001803, AUDIO_TOP_CON0 bit2 = 0.

Open: L/R amp mapping; HP gain for speakers vs jack (shared HP PGA: one control for both);
UCM/asound.state; alsa-utils + i2c-tools in the rootfs (handoff-rootfs.md).

## 7. Run 12: ADDA_DL_GAIN did not hold - fix 0005/0006 (2026-12-02)

Run 12: speakers fine via the HP path; owner: too loud even at Headset Volume 18 (quietest HP PGA
step, -10 dB). Setting ADDA_DL_GAIN (AFE DL digital gain, linear 0..65535) helped, but the value
went back to 63311 when the next stream started.

| ID | Tag | Finding | Source |
|---|---|---|---|
| A25 | OBS | ADDA_DL_GAIN was SOC_SINGLE on AFE_ADDA_DL_SRC2_CON1[31:16]; mtk_dai_adda_hw_params() writes the whole CON1 (and AFE_ADDA_3RD_DAC_DL_SRC2_CON1) with MTK_AFE_ADDA_DL_GAIN_NORMAL 0xf74f = 63311 for every playback stream | mt8192-dai-adda.c (tree 67ebb1be5) |
| A26 | DER | 8000/65535 = -18.3 dB; one ~3 dB step = x1.414 | - |

Fix (branch rp4pro-fix13 in /Volumes/rp4build/wt-fix13, on rp4pro-boot 67ebb1be5):
- kernel/audio/0005 (b519e3d33): the gain lives in mt8192_afe_private.adda_dl_gain. ADDA_DL_GAIN is
  SOC_SINGLE_EXT (same name, range 0..65535): get returns the stored value, put stores it and also
  updates both CON1 gain fields (live for a running stream); hw_params programs the stored value.
  Default 0xf74f unless the AFE node has the new optional `mediatek,adda-dl-gain` (u32, <= 65535;
  added to mt8192-afe-pcm.yaml).
- kernel/audio/0006 (25858884f): rp4pro-audio.dtsi sets `mediatek,adda-dl-gain = <8000>` on
  /syscon@11210000/audio-controller (all audio trees: image 11/12 drm-gpu-audio).
- Rootfs (tools/rootfs-overlay, v6 pending): rp4-audio-defaults sets ADDA_DL_GAIN 8000 (also covers a
  kernel without 0006, until a stream resets it on a kernel without 0005); rp4-volkeys ladder: Headset 18 with
  DL 1000..63311 in 13 ~3 dB rungs, then DL 63311 with Headset 17..4. Boot rung = (18, 8000).
Check on image 13: `amixer -c rp4pro cget name=ADDA_DL_GAIN` = 8000 before and after playing a file;
`amixer -c rp4pro cset name=ADDA_DL_GAIN 4000`, play twice, still 4000. Register check (read-only):
AFE regmap debugfs offset 0x10c bits 31:16 = 0x1f40 (8000) while playing.

## 8. Jack switching status (misc20, 2026-12-03)

Kernel side complete since stage 1: ACCDET binds (caps 0x7d), input "rp4pro Headset Jack", DAPM jack
pins switch Headphones on / Speakers off on plug. misc20 (kernel/misc20/0002) only pins the stock
EINT mode (`mediatek,eint-detect-mode = <4>`, stock e_det_m=0x4, mdet_en=0; = driver default), which
closes the "stock values UNK" gap in section 5 for the detect mode (eint-level-pol / trig-mode stay
driver defaults; stock logs do not print them). Not yet observed on device: plug events, buttons.
Userspace (tools/misc20/overlay): rp4-jack (separate speaker/headphone volumes, re-asserts pin
switches; fixes rp4-audio-defaults forcing 'Speakers Switch' on with a headset plugged at boot) and a
UCM profile for PipeWire. Tests J0-J4 and details: research/misc-hw.md s3, s6.

