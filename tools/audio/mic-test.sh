#!/bin/sh
# RP4 Pro microphone test (research/audio-mic.md s3, s4, s5).  Run as root on
# the handheld (Debian netroot or ACM shell), card "rp4pro" up, alsa-utils
# installed.  Needs a kernel with the rp4pro-mic patches (Capture_1 FE, mic
# types DCC, MTKAIF calibration).
#
#   mic-test.sh            # built-in mic (pinhole next to the D-pad), AIN0
#   mic-test.sh headset    # headset mic of a 4-pole headset, AIN1
#
#   PGA=2 mic-test.sh      # preamp gain index 0..4 = 0/6/12/18/24 dB (default 4: speech needs it, FINDINGS A21)
#   SECS=10 mic-test.sh    # record length in seconds (default 5)
#
# Only ALSA mixer controls are changed (amixer cset), no register writes.  The
# routing stays set afterwards; DAPM powers the mic path only while a capture
# stream runs.  Every control name below was checked against the kernel source
# of branch rp4pro-mic (sound/soc/codecs/mt6359.c, mt8192-afe-pcm.c,
# mt8192-dai-adda.c): DAPM mux controls are named after the widget, mixer
# switches are "<mixer widget> <switch>".
#
# Output: /tmp/m.wav (S16_LE, 48 kHz, 2 ch = the mono mic on both channels),
# then peak / RMS / DC per channel, so a dead capture shows without listening.

set -u
CARD=rp4pro
MIC=${1:-builtin}
PGA=${PGA:-4}
SECS=${SECS:-5}
OUT=/tmp/m.wav

case "$MIC" in
builtin) AIN=AIN0 ;;
headset) AIN=AIN1 ;;
*) echo "usage: $0 [builtin|headset]"; exit 1 ;;
esac
case "$PGA" in
[0-4]) ;;
*) echo "PGA must be 0..4"; exit 1 ;;
esac

command -v arecord >/dev/null || { echo "arecord missing (apt install alsa-utils)"; exit 1; }

echo "== kernel: mic type and MTKAIF calibration"
dmesg | grep -iE 'mic-type|dmic-mode|mtkaif|rp4pro' | tail -n 20
echo "(want: no 'failed to read mic-type', and 'mtkaif calibration done: chosen phase a/b/c' with a,b,c >= 0)"

echo "== capture devices"
arecord -l
DEV=$(arecord -l 2>/dev/null | sed -n "s/^card [0-9]*: $CARD \[.*\], device \([0-9]*\): Capture_1 .*/\1/p" | head -n 1)
if [ -z "$DEV" ]; then
	echo "no Capture_1 PCM on card $CARD: kernel without the mic patches, or the card did not bind"
	exit 1
fi
echo "Capture_1 = hw:$CARD,$DEV"

set_ctl() {
	if amixer -q -c "$CARD" cset name="$1" "$2"; then
		printf '  %-26s = %s\n' "$1" "$2"
	else
		echo "  FAILED: $1 = $2"
		FAIL=1
	fi
}

echo "== routing: $MIC mic ($AIN), PGA1 index $PGA"
FAIL=0
# MT6359 codec (stock builtin_Mic_SingleMic / headset_mic_input)
set_ctl 'PGA_L_Mux' "$AIN"
set_ctl 'ADC_L_Mux' 'Left Preamplifier'
set_ctl 'UL_SRC_MUX' 'AMIC'
set_ctl 'MISO0_MUX' 'UL1_CH1'
set_ctl 'MISO1_MUX' 'UL1_CH1'
set_ctl 'AIF Out Mux' 'Normal Path'
set_ctl 'PGA1 Volume' "$PGA"
# AFE: ADDA UL from MTKAIF (not the AP DMIC), mono mic into both UL1 channels
set_ctl 'ADDA_UL_Mux' 'MTKAIF'
set_ctl 'UL1_CH1 ADDA_UL_CH1' 1
set_ctl 'UL1_CH2 ADDA_UL_CH1' 1
[ "$FAIL" = 0 ] || { echo "some controls failed: list them with  amixer -c $CARD controls"; exit 1; }

if [ "$MIC" = headset ]; then
	echo "headset: plug a 4-pole headset first (ACCDET must report a headset, not headphones)"
fi

echo "== recording $SECS s at 48 kHz to $OUT: speak at the mic now"
rm -f "$OUT"
arecord -D "hw:$CARD,$DEV" -f S16_LE -r 48000 -c 2 -d "$SECS" "$OUT" || { echo "arecord failed (see dmesg)"; exit 1; }
ls -l "$OUT"

echo "== level (16-bit samples after the 44-byte WAV header)"
# od prints little-endian signed 16-bit words on this arm64 host
od -An -v -j 44 -t d2 -w4 "$OUT" | awk '
	NF == 2 {
		for (c = 1; c <= 2; c++) {
			v = $c + 0
			a = v < 0 ? -v : v
			if (a > pk[c]) pk[c] = a
			s[c] += v; ss[c] += v * v
			if (n == 0) first[c] = v
			if (v != first[c]) moved[c] = 1
		}
		n++
	}
	function db(x) { return x > 0 ? 20 * log(x / 32768) / log(10) : -999 }
	END {
		if (n == 0) { print "no samples"; exit 1 }
		printf "frames %d (%.2f s)\n", n, n / 48000
		for (c = 1; c <= 2; c++) {
			mean = s[c] / n
			var = ss[c] / n - mean * mean
			rms = var > 0 ? sqrt(var) : 0
			printf "ch%d: peak %5d (%6.1f dBFS)  rms %8.1f (%6.1f dBFS, DC removed)  dc %8.1f\n", \
				c, pk[c], db(pk[c]), rms, db(rms), mean
			if (!moved[c]) v = "DEAD: every sample is " first[c] " (no data over MTKAIF, or path not powered)"
			else if (rms < 3) v = "near silence (below -80 dBFS): mic not biased / not connected / wrong AIN"
			else if (pk[c] >= 32767) v = "CLIPPING: lower PGA"
			else if (db(rms) < -60) v = "very quiet: speak closer or raise PGA"
			else v = "signal present"
			printf "     -> %s\n", v
		}
	}'

cat <<EOF
== listen (over headphones, NOT the speakers: the mic is next to them)
  plug headphones in (the jack switches the speakers off), keep them away
  from your ears for the first second, then:
    aplay -D hw:$CARD,0 $OUT
  (hw:$CARD,0 = Playback_1, 48 kHz S16_LE 2 ch matches the file; use
   plughw:$CARD,0 if aplay complains.)  Or copy it off the handheld:
    scp root@<handheld>:$OUT .
  Too quiet: PGA=2 (or 3) $0 $MIC.  Clipping or distorted: PGA=0.
EOF
