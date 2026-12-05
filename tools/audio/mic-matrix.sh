#!/bin/sh
# record 4 s per input configuration while a 1 kHz tone plays from the speakers
c() { amixer -q -c rp4pro cset name="$1" "$2" || echo "cset failed: $1 $2"; }
sh /root/mic-test.sh >/dev/null 2>&1
rec() { arecord -q -D hw:rp4pro,1 -f S16_LE -r 48000 -c 2 -d 4 /tmp/mm-$1.wav; }
left() { c 'UL1_CH1 ADDA_UL_CH1' 1; c 'UL1_CH2 ADDA_UL_CH1' 1; c 'UL1_CH1 ADDA_UL_CH2' 0; c 'UL1_CH2 ADDA_UL_CH2' 0; c ADC_L_Mux 'Left Preamplifier'; c 'PGA1 Volume' 2; c PGA_L_Mux "$1"; }
right() { c 'UL1_CH1 ADDA_UL_CH1' 0; c 'UL1_CH2 ADDA_UL_CH1' 0; c 'UL1_CH1 ADDA_UL_CH2' 1; c 'UL1_CH2 ADDA_UL_CH2' 1; c PGA_L_Mux None; c ADC_R_Mux 'Right Preamplifier'; c 'PGA2 Volume' 2; c PGA_R_Mux "$1"; c MISO1_MUX UL1_CH2; }
left AIN0; rec quiet-L-AIN0
aplay -q -D plughw:rp4pro,0 /tmp/tone.wav &
sleep 1
left AIN0; rec tone-L-AIN0
left AIN1; rec tone-L-AIN1
right AIN2; rec tone-R-AIN2
right AIN3; rec tone-R-AIN3
right AIN0; rec tone-R-AIN0
pkill aplay
c PGA_R_Mux None; c ADC_R_Mux Idle; c MISO1_MUX UL1_CH1
sh /root/mic-test.sh >/dev/null 2>&1
amixer -c rp4pro sget 'Headphone' 2>/dev/null | tail -2; amixer -c rp4pro scontents 2>/dev/null | grep -A4 -i -e "spk\|speaker\|lineout" | grep -e "Simple\|Playback\|Item0" | head -12
