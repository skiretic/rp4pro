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
