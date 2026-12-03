#!/bin/sh
# RP4 Pro audio diagnostic (research/audio.md section 6).  Run as root on the
# device (Debian netroot or ACM shell), card "rp4pro" up, alsa-utils installed.
#
#   audio-diag.sh hp    # speakers via HP buffer (the fix); IMG11=0 on 0004 trees
#   audio-diag.sh lol   # image 11 run-11 path (LOL / DAC_3RD), for reference
#   audio-diag.sh dump  # only the register dump (start playback yourself)
#
# NO RAW REGISTER WRITES.  Registers are only READ, through the regmap debugfs
# "registers" files (one register per dd read) and i2cget.  The only changes
# are ALSA mixer controls (amixer cset), i.e. what the drivers do anyway.
# Register reads happen only while a stream is running (audio MTCMOS on).
# Gains start at the quietest step (index 18 = -10 dB, 0 = +8 dB).

set -u
CARD=rp4pro
MODE=${1:-hp}
RM=/sys/kernel/debug/regmap
mount | grep -q debugfs || mount -t debugfs none /sys/kernel/debug

PMIC=; AFE=
for d in "$RM"/*; do
	n=$(basename "$d")
	case "$n" in
	*pwrap*|*10026000*) PMIC=$d ;;
	*audio-controller*) AFE=$d ;;
	esac
done
[ -z "$AFE" ] && for d in "$RM"/*11210000*; do [ -e "$d/registers" ] && AFE=$d; done
echo "regmaps: pmic=$PMIC afe=$AFE"
ls "$RM"

# one register through debugfs: line = reg_hex(4) ": " val_hex "\n"
pr() { # PMIC: 16-bit regs, stride 2, line 11 bytes
	dd if="$PMIC/registers" bs=11 skip=$(( $1 / 2 )) count=1 2>/dev/null | tr -d '\n'
	echo "   $2"
}
ar() { # AFE: 32-bit regs, stride 4, line 15 bytes
	dd if="$AFE/registers" bs=15 skip=$(( $1 / 4 )) count=1 2>/dev/null | tr -d '\n'
	echo "   $2"
}

dump() {
	echo "== PMIC MT6359 (expect)"
	pr 0x00d8 "GPIO_MODE2: low 12 bits 0x249 (MOSI clk/dat0-2 in aud mode)"
	pr 0x00de "GPIO_MODE3: bits2:0 = 1 (sync mosi)"
	pr 0x0088 "GPIO_DIR0 (info)"
	pr 0x07a8 "DCXO_CW12: RG_XO_AUDIO_EN_M set"
	pr 0x230c "AUD_TOP_CKPDN_CON0: audio clks ungated (info)"
	pr 0x2388 "AFE_UL_DL_CON0: bit0 = 1"
	pr 0x238a "AFE_DL_SRC2_CON0_L: bit0 = 1"
	pr 0x2394 "AFE_TOP_CON0: bit0 = 0 (Normal Path, not sgen)"
	pr 0x2396 "AUDIO_TOP_CON0 (info)"
	pr 0x239a "AFUNC_AUD_CON0: 0xcba1 when ch1/2 SDM on (hp)"
	pr 0x239e "AFUNC_AUD_CON2: 0x000b when ch1/2 SDM on (hp)"
	pr 0x23ac "AFUNC_AUD_CON9: 0xcba1 when 3rd SDM on (lol)"
	pr 0x23b0 "AFUNC_AUD_CON11: 0x000b when 3rd SDM on (lol)"
	pr 0x23b4 "AFUNC_AUD_MON0 (info, moves with data)"
	pr 0x23ba "MTKAIF_FIFO_CFG0 (info)"
	pr 0x23bc "MTKAIF_FIFO_LOG_MON1: 0 (bit1 wr full / bit0 rd empty = bad)"
	pr 0x23c0 "MTKAIF_MON1: bits15..12 (sync,in3,in2,in1) toggle; bit11 search fail = 0; bits10:8 invalid = 0"
	pr 0x23c6 "MTKAIF_MON4: RX out ch2[15:8] ch1[7:0], nonzero + changing (hp)"
	pr 0x23c8 "MTKAIF_MON5: RX out ch3, nonzero + changing (lol)"
	pr 0x23ca "MTKAIF_CFG0: bit8 RX protocol2 (info; 0 = P1 like AP TX)"
	pr 0x23cc "MTKAIF_RX_CFG0 (info)"
	pr 0x23ce "MTKAIF_RX_CFG1 (info)"
	pr 0x23d0 "MTKAIF_RX_CFG2 (info)"
	pr 0x23d2 "MTKAIF_RX_CFG3 (info)"
	pr 0x23e8 "AFE_AUD_PAD_TOP (info)"
	pr 0x2588 "AUDDEC_ANA_CON0: 0x3aff = HP path fully on (hp)"
	pr 0x258a "AUDDEC_ANA_CON1: 0x7703 at end of HP enable (hp)"
	pr 0x2596 "AUDDEC_ANA_CON7: 0x311b = LOL from 3rd DAC (lol), LOL off (hp)"
	pr 0x259a "AUDDEC_ANA_CON9 (low-noise DAC, info)"
	pr 0x25a2 "AUDDEC_ANA_CON13: decoder rstb set (info)"
	pr 0x25a4 "AUDDEC_ANA_CON14: LDO/NVREG (info)"
	pr 0x260a "ZCD_CON1: LO gain L[4:0] (18 = -10 dB)"
	pr 0x260c "ZCD_CON2: HP gain L[4:0] R[11:7] (stock speaker 4 = +4 dB)"
	echo "== AFE (expect)"
	ar 0x0000 "AUDIO_TOP_CON0: bit2 = 0 (aud_afe open)"
	ar 0x0010 "AFE_DAC_CON0: bit0 AFE_ON = 1"
	ar 0x005c "AFE_DL1_CUR: moving"
	ar 0x0108 "ADDA_DL_SRC2_CON0: 0x83001803 @48k (hp)"
	ar 0x010c "ADDA_DL_SRC2_CON1: 0xf74f0000"
	ar 0x0124 "ADDA_UL_DL_CON0: bit0 = 1"
	ar 0x0190 "3RD_DAC_DL_SRC2_CON0: 0x83001803 @48k (lol)"
	ar 0x0194 "3RD_DAC_DL_SRC2_CON1: 0xf74f0000 (lol)"
	ar 0x01c4 "3RD_DAC_DL_SRC_LCH_MON: changing (lol)"
	ar 0x01cc "3RD_DAC_DL_SDM_OUT_MON: changing (lol)"
	ar 0x000c "AUDIO_TOP_CON3 (info)"
	ar 0x0c64 "ADDA_DL_SRC_LCH_MON: changing (hp; cached if not volatile)"
	ar 0x0e00 "ADDA_MTKAIF_CFG0: bit4 TX protocol2 (info)"
	ar 0x0e40 "AUD_PAD_TOP (info)"
	ar 0x0ed0 "AFE_CONN52 (ADDA_DL_CH3): DL1_CH1 bit set (lol)"
	echo "== AW87390 (stock Music: 01=07 02=0c 03=08 04=05 05=0f)"
	for a in 0x58 0x5a; do
		for b in 2 7; do
			[ -e /dev/i2c-$b ] || continue
			v=$(for r in 0 1 2 3 4 5; do i2cget -f -y $b $a $r 2>/dev/null; done | tr '\n' ' ')
			[ -n "$v" ] && echo "i2c-$b $a: $v"
		done
	done
	echo "== AP pinmux (expect GPIO196 AUD_DAT_MOSI2, 214-217 AUD_*_MOSI*)"
	for f in /sys/kernel/debug/pinctrl/*/pinmux-pins; do
		grep -E "^pin (196|214|215|216|217) " "$f" 2>/dev/null
	done
}

play() { # $1 = wav or "sine"
	if [ "$1" = sine ]; then
		speaker-test -D hw:$CARD,0 -c 2 -r 48000 -t sine -f 440 -l 0 >/dev/null 2>&1 &
	else
		( while :; do aplay -q -D hw:$CARD,0 "$1"; done ) &
	fi
	PID=$!
}
stop() { kill $PID 2>/dev/null; pkill -x speaker-test; pkill -x aplay; sleep 1; }

c() { amixer -c $CARD -q cset name="$1" "$2" || echo "cset failed: $1"; }

case "$MODE" in
hp)
	# Stock int_hp_buf path.  On image 11 (amps routed from LINEOUT L in DT)
	# keep the LOL path on as well so DAPM powers the amps; "Headphone L/R
	# Ext Spk Amp" are open outputs there, so the HP buffer powers too.
	# On the fixed tree (0004) the amps follow the HP buffer directly.
	c 'Headset Volume' 18,18
	c 'Lineout Volume' 18,18
	c 'ADDA_DL_CH1 DL1_CH1' 1
	c 'ADDA_DL_CH2 DL1_CH2' 1
	c 'DAC In Mux' 'Normal Path'
	c 'HP Mux' 'Audio Playback'
	c 'Speakers Switch' on
	if [ "${IMG11:-1}" = 1 ]; then
		# image 11 only: amps are DAPM-powered through LINEOUT L
		c 'ADDA_DL_CH3 DL1_CH1' 1
		c 'LOL Mux' 'Playback'
	else
		c 'ADDA_DL_CH3 DL1_CH1' 0
		c 'LOL Mux' 'Open'
	fi
	;;
lol)
	c 'Lineout Volume' 18,18
	c 'ADDA_DL_CH3 DL1_CH1' 1
	c 'DAC In Mux' 'Normal Path'
	c 'LOL Mux' 'Playback'
	c 'Speakers Switch' on
	;;
dump)
	dump; exit 0 ;;
esac

W=${W:-/tmp}
for f in sine "$W/tone440-20dB-stereo.wav" "$W/tone440-20dB-left.wav" "$W/tone440-20dB-right.wav"; do
	[ "$f" = sine ] || [ -e "$f" ] || continue
	echo "### playing $f (listen: none / left speaker / right / both)"
	play "$f"; sleep 2
	[ "$f" = sine ] && { dump; sleep 1; echo "-- MON second read"; pr 0x23c0 MON1; pr 0x23c6 MON4; pr 0x23c8 MON5; ar 0x01c4 3RD_LCH_MON; }
	sleep 3; stop
done
echo "DAPM:"; grep -l ": On" /sys/kernel/debug/asoc/$CARD/*/dapm/* 2>/dev/null | sed 's|.*/dapm/||' | tr '\n' ' '; echo
