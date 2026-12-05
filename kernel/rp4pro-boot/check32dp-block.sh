# check32dp-block.sh: the 32dp block of check32dp.sh (sourced inside "if [ $Z32DP = 1 ]"; uses V R P K O X REL BI CL TB and
# simd_count from check32dp.sh).  Pattern and helper code (dt parser, dtmut.py, objs29.py, mods29.py) = check30-block.sh's.
# 32dp = image 30 + U11 (tcpci_mt6360: alert mask restored after a TCPC reset) + the USB-C side of DP alt mode (stages S1 + S2,
# research/dp-altmode.md): connector altmodes (DP 0xff01, VDO 0x1c46) + SS graph port to the crossbar, i2c6 on, the new
# rp4pro-dpxbar typec switch + mux (i2c6 0x50, GPIO112 enable, GPIO113 power), typec_displayport.ko in the tarball, marker
# firstboot32dp.  Base = the 30d build (rp4pro-boot30 built in the same tree wt-32dp and obj dir obj-32dp; ctl-30d-*, saved by
# save-ctl-30d.sh), so objects compare byte for byte.  30d itself is compared with image 30's build (obj-chg, read only).
# Every new test below is also run once on something that must fail it.
B30=rp4pro-boot30; DD=arch/arm64/boot/dts/mediatek; UDTS=$DD/mt6893-retroid-rp4pro-usbc.dtsi; MX=drivers/usb/typec/mux
NEWO=$MX/rp4pro-dpxbar.o; NEWC=$MX/rp4pro-dpxbar.c; TC6=drivers/usb/typec/tcpm/tcpci_mt6360.c
S1="usb: typec: tcpci_mt6360: restore the alert mask after a TCPC reset"
S2="usb: typec: mux: rp4pro-dpxbar: USB-C DP crossbar at i2c6 0x50 (rp4pro local)"
S3="arm64: dts: rp4pro: USB-C DP alt mode, USB-C side (altmodes, i2c6, crossbar) (rp4pro local)"
S4="arm64: configs: rp4pro: marker firstboot32dp (30 + U11 + DP alt mode S1/S2)"
for r in 26 26z 27 27z 28 28e 28w 28a 29 29i 30 31; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 32dp release equals image $r's"; exit 1; }
done
test "$(cat rel-30d.txt)" = "$(cat rel-30.txt)" || { echo "FAIL: the 30d baseline release is not image 30's"; exit 1; }
mkdir $X/tp && tar xzf $R/mods-30d/rp4pro-mods-$(cat rel-30d.txt).tar.gz -C $X/tp && (cd $R/mods-30d && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-30d.txt).tar.gz.sha256) \
	|| { echo "FAIL: 30d tarball"; exit 1; }
test "$(git -C $K branch --show-current)" = rp4pro-boot32dp || { echo "FAIL: $K is not on rp4pro-boot32dp"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "32dp release = HEAD of rp4pro-boot32dp ($H), differs from 26..31's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
# --- branch = 30 + exactly the four named commits, each touching only its files; commit 1 = rp4pro-u11's commit (patch-id)
brchk32() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 4 || { echo "HEAD is $b + $n commits, not + 4"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~4 HEAD~3)" = $TC6 || { echo "commit 1 is not tcpci_mt6360.c alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~3 HEAD~2 | LC_ALL=C sort | tr '\n' ' ')" = "$MX/Kconfig $MX/Makefile $NEWC " || { echo "commit 2 touches $(git -C $K diff --name-only HEAD~3 HEAD~2 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1)" = $UDTS || { echo "commit 3 is not the usbc dtsi alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_32dp.config || { echo "commit 4 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~3)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD~2)" = "$S2" && test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S3" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S4" || { echo "commit subjects differ"; return 1; }
	test "$(git -C $K show HEAD~3 | git patch-id --stable | cut -d' ' -f1)" = "$(git -C $K show rp4pro-u11 | git patch-id --stable | cut -d' ' -f1)" || { echo "commit 1 is not rp4pro-u11's change (patch-id)"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~3) (U11 = rp4pro-u11 $(git -C $K rev-parse --short=9 rp4pro-u11) by patch-id) + $(git -C $K rev-parse --short=9 HEAD~2) (driver: Kconfig, Makefile, rp4pro-dpxbar.c) + $(git -C $K rev-parse --short=9 HEAD~1) (usbc dtsi) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_32dp.config)"
}
BR=$(brchk32 $B30) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B30 HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk32 rp4pro-boot29i) && { echo "FAIL: control: the branch check passes with base rp4pro-boot29i"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot29i fails ($BR)"
# --- Kconfig / Makefile: added lines only
MD=$(git -C $K diff -U0 $B30 HEAD -- $MX/Makefile | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$MD" = "+obj-\$(CONFIG_TYPEC_MUX_RP4PRO_DPXBAR)	+= rp4pro-dpxbar.o" && echo "mux Makefile: one added line ($MD), nothing removed" || { echo "FAIL: Makefile diff: $MD"; exit 1; }
KD=$(git -C $K diff -U0 $B30 HEAD -- $MX/Kconfig | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
echo "$KD" | grep -q '^-' && { echo "FAIL: Kconfig removes lines"; exit 1; }
echo "$KD" | grep -q '^+config TYPEC_MUX_RP4PRO_DPXBAR$' && echo "$KD" | grep -q '^+	depends on I2C && OF && GPIOLIB$' && test "$(echo "$KD" | grep -c '^+config ')" = 1 \
	&& echo "mux Kconfig: $(echo "$KD" | wc -l) added lines (one new symbol TYPEC_MUX_RP4PRO_DPXBAR, depends on I2C && OF && GPIOLIB), nothing removed" || { echo "FAIL: Kconfig diff: $KD"; exit 1; }
# --- U11 in source and in the module: mt6360_tcpc_init() re-applies ALERT_MASK 0x007f once irq_ready; 30's module does not
DU=$(git -C $K diff -U0 $B30 HEAD -- $TC6 | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$(echo "$DU" | grep -c '^-')" = 1 && echo "$DU" | grep -q -x -F -- '-	return regmap_write(regmap, MT6360_REG_MODECTRL2, 0x7A);' \
	&& echo "$DU" | grep -q -x -F -- '+	mti->irq_ready = true;' && echo "$DU" | grep -q -x -F -- '+	ret = mt6360_tcpc_write16(regmap, TCPC_ALERT_MASK, MT6360_ALERT_MASK);' \
	&& echo "tcpci_mt6360.c: U11 (1 line replaced, $(echo "$DU" | grep -c '^+') added: irq_ready, re-applied ALERT_MASK at the end of mt6360_tcpc_init)" || { echo "FAIL: tcpci_mt6360.c diff is not U11: $DU"; exit 1; }
KO=$(find $X/t -name tcpci_mt6360.ko); KO30=$(find $X/tp -name tcpci_mt6360.ko)
cat > $X/u11.py <<'PYU11'
import re, subprocess, sys
# u11.py <ko>: per function, the 2-byte regmap_raw_write(reg, buf, 2) calls (mt6360_tcpc_write16, inlined) with their register and
# the constant stored to the stack buffer (wzr = 0).  Prints "<fn> <reg>=<val> ..." for mt6360_tcpc_init and mt6360_tcpc_probe.
d = subprocess.run(['objdump', '-d', '--no-show-raw-insn', sys.argv[1]], capture_output=True, text=True, check=True).stdout
out = []
for fn in ('mt6360_tcpc_init', 'mt6360_tcpc_probe'):
    m = re.search(r'<%s>:\n(.*?)\n\n' % fn, d + '\n\n', re.S)
    if not m:
        sys.exit('FAIL: no %s in %s' % (fn, sys.argv[1]))
    ins = [l.split('\t', 1)[1].strip() for l in m.group(1).split('\n') if '\t' in l]
    w = []
    for i, l in enumerate(ins):
        if not re.match(r'bl\s+\S+ <regmap_raw_write>', l):
            continue
        win = ins[max(0, i - 10):i]
        reg = [int(x.group(1), 16) for x in (re.match(r'mov\s+w1, #(0x[0-9a-f]+)', y) for y in win) if x]
        if not any(re.match(r'mov\s+x3, #0x2\b', y) for y in win) or not reg:
            continue
        val = None
        for y in win:
            s = re.match(r'strh\s+(w\d+|wzr), \[sp', y)
            if s:
                if s.group(1) == 'wzr':
                    val = 0
                else:
                    c = [int(x.group(1), 16) for x in (re.match(r'mov\s+%s, #(0x[0-9a-f]+)' % s.group(1), z) for z in win) if x]
                    val = c[-1] if c else None
        w.append('%#x=%s' % (reg[-1], '%#x' % val if val is not None else '?'))
    out.append('%s %s' % (fn, ' '.join(w) if w else '-'))
print('; '.join(out))
PYU11
UN=$(python3 -I $X/u11.py $KO) || { echo "$UN"; exit 1; }; UO=$(python3 -I $X/u11.py $KO30) || { echo "$UO"; exit 1; }
echo "$UN" | grep -q -E '^mt6360_tcpc_init [^;]*0x12=0x7f' && echo "$UN" | grep -q -E 'mt6360_tcpc_probe [^;]*0x12=0x7f' \
	&& echo "tcpci_mt6360.ko (tarball) 2-byte register writes: $UN" || { echo "FAIL: 32dp module: $UN"; exit 1; }
echo "$UO" | grep -q -E '^mt6360_tcpc_init [^;]*0x12=0x7f' && { echo "FAIL: control: 30's module already re-applies the mask in init: $UO"; exit 1; }
echo "  control: image 30's (30d) module: $UO (no 0x12=0x7f in mt6360_tcpc_init: the test tells them apart)"
strings -a $KO | grep -q -F 'TCPC re-init: alert mask 0x%04x restored' && ! strings -a $KO30 | grep -q -F 'TCPC re-init' \
	&& echo "tcpci_mt6360.ko carries the U11 log line, 30's does not" || { echo "FAIL: U11 log string"; exit 1; }
# --- the driver, behaviour: compiled against an emulated crossbar (userspace stubs, kernel/rp4pro-boot/xbar-emu); 14 scenarios
# with the exact transfer sequence, GPIO112 history and final bytes expected; controls: eight one-line mutants must each fail.
EM=$X/xemu; mkdir -p $EM/inc/linux/gpio $EM/inc/linux/usb
cp $P/kernel/rp4pro-boot/xbar-emu/emu.c $P/kernel/rp4pro-boot/xbar-emu/expect.txt $EM/
cp $P/kernel/rp4pro-boot/xbar-emu/stub.h $EM/inc/linux/bitfield.h
for h in delay device err i2c jiffies kernel mod_devicetable module mutex string sysfs; do echo '#include "bitfield.h"' > $EM/inc/linux/$h.h; done
echo '#include "../bitfield.h"' > $EM/inc/linux/gpio/consumer.h
for h in typec_dp typec_mux; do echo '#include "../bitfield.h"' > $EM/inc/linux/usb/$h.h; done
git -C $K show HEAD:$NEWC > $EM/drv.c
xemu() { gcc -std=gnu11 -Wall -Werror -I$EM/inc -DDRV="\"$1\"" $EM/emu.c -o $EM/emu.bin && $EM/emu.bin > $EM/got.txt && cmp -s $EM/expect.txt $EM/got.txt; }
xemu $EM/drv.c || { diff $EM/expect.txt $EM/got.txt; echo "FAIL: emulation of the driver"; exit 1; }
echo "driver emulation (gcc, the committed rp4pro-dpxbar.c against an emulated crossbar): $(wc -l < $EM/got.txt) of $(wc -l < $EM/expect.txt) scenarios exact:"
sed 's/^/  /' $EM/got.txt
echo "  (probe: GPIO113 high, GPIO112 low, chip never addressed, probe 0 with the chip NACKing; attach -> GPIO112 high once, PR_Swap re-sets"
echo "   keep it high; USB / safe at power-on defaults -> nothing written; DP pin C normal -> read 13, write bytes 0..9 = 13 12 20 02 06 25 25 25 25 e0"
echo "   then bytes 0..3 = 13 12 20 22, read back = stock 13 12 20 22 06 25 25 25 25 e0 fc fc 71; reverse -> stock 13 12 20 32 06 25 25 25 25 f3 fc fc 71;"
echo "   pin D -> nothing + warning; DP -> USB -> defaults (00 07 07 07 07 e0) written; first access >= 20 ms after"
echo "   GPIO112 high; detach -> GPIO112 low, no access while off; dead chip / ignored writes -> 3 tries, errors logged, 0 returned to the"
echo "   Type-C core; no power GPIO -> probe still 0; every read is the stock I2C-block read at command 0; lock never held on return)"
mi=0
for m in 's/^#define XBAR_CONF_DP4\t\t2\t/#define XBAR_CONF_DP4\t\t3\t/' \
	's/^static const u8 xbar_eq_dp\[XBAR_NEQ\] = { 0x06,/static const u8 xbar_eq_dp[XBAR_NEQ] = { 0x0d,/' \
	's/^static const u8 xbar_eq_dp_flip\[XBAR_NEQ\] = { 0x06, 0x25, 0x25, 0x25, 0x25, 0xf3 };$/static const u8 xbar_eq_dp_flip[XBAR_NEQ] = { 0x06, 0x25, 0x25, 0x25, 0x25, 0xe0 };/' \
	's/^\t\tret = i2c_master_send(x->client, (const char \*)w, XBAR_NCONF);$/\t\tret = XBAR_NCONF;/' \
	's/^#define XBAR_SETTLE_MS\t\t20\t/#define XBAR_SETTLE_MS\t\t0\t/' \
	's/^\t\t\tgpiod_set_value_cansleep(x->enable, 0);$/\t\t\t;/' \
	's/^\tw\[XBAR_B3\] = (conf << XBAR_CONF_SHIFT) | (b\[XBAR_B3\] \& 0x0f);$/\tw[XBAR_B3] = conf << XBAR_CONF_SHIFT;/' \
	's/^#define XBAR_NWRITE\t\t10\t/#define XBAR_NWRITE\t\t13\t/'; do
	mi=$((mi + 1)); sed "$m" $EM/drv.c > $EM/mut$mi.c
	cmp -s $EM/drv.c $EM/mut$mi.c && { echo "FAIL: emulation mutant $mi changed nothing"; exit 1; }
	xemu $EM/mut$mi.c && { echo "FAIL: control: the emulation passes with mutant $mi ($m)"; exit 1; }
	echo "  control: mutant $mi fails ($(echo "$m" | cut -c1-100))"
done
# --- the driver, linkage: undefined symbols on a whitelist (I2C block read + raw send, GPIO consumer, typec switch/mux, sleep,
# log, sysfs); no SMBus write, regulator, IRQ, regmap, pinctrl.  Control: the same list + request_threaded_irq fails.
nm -u $O/$NEWO | awk '{print $2}' | LC_ALL=C sort > $X/und.txt
cat > $X/undok.py <<'PYU'
import sys
ok = {'i2c_smbus_read_i2c_block_data', 'i2c_transfer_buffer_flags', 'devm_gpiod_get', 'gpiod_get_direction', 'gpiod_get_value_cansleep',
      'gpiod_direction_output', 'gpiod_set_value_cansleep', 'typec_switch_register', 'typec_switch_unregister', 'typec_switch_get_drvdata',
      'typec_mux_register', 'typec_mux_unregister', 'typec_mux_get_drvdata', 'msleep', 'jiffies', 'jiffies_to_msecs', '__msecs_to_jiffies',
      '_dev_info', '_dev_err', '_dev_warn', 'dev_err_probe', 'scnprintf', 'sysfs_emit', 'mutex_lock', 'mutex_unlock', '__mutex_init',
      'devm_kmalloc', '__dev_fwnode', 'mutex_init_generic', 'i2c_register_driver', 'i2c_del_driver', 'memcpy', 'memcmp', 'memset', 'dev_fwnode', '__stack_chk_fail', '__stack_chk_guard',
      '__fentry__', '_mcount', '__this_module', '__sanitizer_cov_trace_pc', '__dynamic_dev_dbg', '__x86_return_thunk'}
need = {'i2c_smbus_read_i2c_block_data', 'i2c_transfer_buffer_flags', 'typec_switch_register', 'typec_mux_register', 'gpiod_set_value_cansleep'}
u = open(sys.argv[1]).read().split()
bad = [x for x in u if x not in ok]
if bad or not need <= set(u):
    sys.exit('FAIL: driver object: undefined symbols outside the whitelist: %r, missing %r' % (bad, sorted(need - set(u))))
print('driver object: undefined symbols %s (whitelist: I2C-block read + raw send, GPIO consumer, typec switch/mux, sleep, log, sysfs, mutex); no SMBus write, regulator, IRQ, regmap or pinctrl call' % ' '.join(u))
PYU
python3 -I $X/undok.py $X/und.txt || exit 1
(cat $X/und.txt; echo request_threaded_irq) > $X/undmut.txt
python3 -I $X/undok.py $X/undmut.txt > $X/undc.txt 2>&1 && { echo "FAIL: control: the symbol whitelist passes with request_threaded_irq"; exit 1; }
echo "  control: the same test with request_threaded_irq added fails ($(cut -c1-90 $X/undc.txt))"
for s in 'retroid,rp4pro-dpxbar' 'orientation reverse: CONF 3, B9 0xf3 (stock flip capture)' 'attached, orientation %s: GPIO112 high, crossbar on (power-on defaults)' 'detached: GPIO112 low, crossbar off'; do
	strings -a $O/$NEWO | grep -q -F "$s" && strings -a $O/vmlinux | grep -q -F "$s" || { echo "FAIL: string '$s' not in the object and vmlinux"; exit 1; }
	strings -a $R/ctl-30d-vmlinux | grep -q -F "$s" && { echo "FAIL: control: '$s' already in 30d's vmlinux"; exit 1; }
done
echo "driver strings (compatible, reverse-orientation line, attach / detach lines) in the object and in vmlinux; absent from 30d's vmlinux"
# --- the DT source change: comment lines changed + exactly the expected code lines added; nothing names GPIO110/111
cat > $X/dts32.py <<'PYS'
import re, sys
# dts32.py <unified diff -U0 of the usbc dtsi>: removed lines must all be comment lines; added non-comment lines must be exactly
# the altmodes + ports nodes in the connector and the i2c6 block (pins, bus, crossbar node).
rm, add = [], []
for l in open(sys.argv[1]):
    l = l.rstrip('\n')
    if l.startswith(('+++', '---', '@@', 'diff ', 'index ')):
        continue
    if l.startswith('-'):
        rm.append(l[1:])
    elif l.startswith('+'):
        add.append(l[1:])
com = lambda s: s.strip() == '' or s.strip().startswith(('/*', '*', '*/'))
if [x for x in rm if not com(x)]:
    sys.exit('FAIL: dts: non-comment lines removed: %r' % [x for x in rm if not com(x)])
code = [x.strip() for x in add if not com(x)]
want = ['altmodes {', 'displayport {', 'svid = /bits/ 16 <0xff01>;', 'vdo = <0x00001c46>;', '};', '};',
        'ports {', '#address-cells = <1>;', '#size-cells = <0>;', 'port@1 {', 'reg = <1>;', 'typec_con_ss: endpoint {',
        'remote-endpoint = <&dpxbar_ss>;', '};', '};', '};',
        '&pio {', 'i2c6_pins: i2c6-pins {', 'pins-bus {', 'pinmux = <0xc801>, <0xc901>;', 'bias-pull-up = <MTK_PULL_SET_RSEL_011>;',
        'drive-strength-microamp = <1000>;', '};', '};', '};',
        '&i2c6 {', 'status = "okay";', 'clock-frequency = <400000>;', 'clocks = <&imp_iic_wrap_n CLK_IMP_IIC_WRAP_N_AP_I2C6>,',
        '<&infracfg_ao CLK_INFRA_AO_APDMA>,', '<&infracfg_ao CLK_INFRA_AO_I2C6>;', 'clock-names = "main", "dma", "arb";',
        'pinctrl-names = "default";', 'pinctrl-0 = <&i2c6_pins>;',
        'typec-mux@50 {', 'compatible = "retroid,rp4pro-dpxbar";', 'reg = <0x50>;', 'enable-gpios = <&pio 112 GPIO_ACTIVE_HIGH>;',
        'power-gpios = <&pio 113 GPIO_ACTIVE_HIGH>;', 'orientation-switch;', 'mode-switch;', 'port {', 'dpxbar_ss: endpoint {',
        'remote-endpoint = <&typec_con_ss>;', '};', '};', '};', '};']
nb_ = lambda l: [x for x in l if x != '};']
if nb_(code) != nb_(want) or code.count('};') != want.count('};'):
    # (closing braces compared by count: git diff -U0 may pair the file's last braces with either block)
    import difflib
    sys.exit('FAIL: dts: added code lines differ from the expected list:\n' + '\n'.join(difflib.unified_diff(want, code, lineterm='')))
if any(re.search(r'\b11[01]\b|pdo|sink|source', x, re.I) for x in code):
    sys.exit('FAIL: dts: added code names GPIO110/111 or a PDO')
print('usbc dtsi: %d comment lines replaced by %d; added code = exactly %d lines: connector altmodes/displayport (svid 0xff01, vdo 0x1c46) + ports/port@1 endpoint -> the crossbar; &pio i2c6-pins (GPIO200/201 f1, RSEL 3 pull-up, 1000 uA); &i2c6 okay 400 kHz, clocks imp_iic_wrap_n I2C6 / APDMA / infra_ao I2C6, the pins, one child typec-mux@50 (retroid,rp4pro-dpxbar, enable GPIO112, power GPIO113, orientation-switch, mode-switch, port endpoint); no PDO line, nothing on GPIO110/111' % (len(rm), len([x for x in add if com(x)]), len(code)))
PYS
git -C $K diff -U0 HEAD~2 HEAD~1 -- $UDTS > $X/dts32.diff
python3 -I $X/dts32.py $X/dts32.diff || exit 1
sed 's/^+		enable-gpios = <&pio 112 GPIO_ACTIVE_HIGH>;$/+		enable-gpios = <\&pio 110 GPIO_ACTIVE_HIGH>;/' $X/dts32.diff > $X/dts32m.diff
cmp -s $X/dts32.diff $X/dts32m.diff && { echo "FAIL: dts mutation changed nothing"; exit 1; }
python3 -I $X/dts32.py $X/dts32m.diff > $X/dtsc.txt 2>&1 && { echo "FAIL: control: the dts test passes with the enable GPIO on 110"; exit 1; }
echo "  control: the same dts test with enable-gpios on GPIO110 fails ($(head -1 $X/dtsc.txt | cut -c1-90))"
# --- fragment: 30's CONFIG lines with the marker firstboot32dp + the new symbol, nothing else
fragchk() {
	test "$( (git -C $K show $B30:arch/arm64/configs/rp4pro_30.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot30 /rp4pro=firstboot32dp /'; echo CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y) )" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_32dp.config > $X/frag32
fragchk $X/frag32 && echo "rp4pro_32dp.config: rp4pro_30.config's CONFIG lines with the marker firstboot32dp + CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y, nothing else" || { echo "FAIL: rp4pro_32dp.config"; exit 1; }
sed 's/^CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y$/CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=m/' $X/frag32 > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with =m"; exit 1; }
echo "  control: the same fragment check on a copy with =m fails"
PD=$P/kernel/rp4pro-boot/patches-run23/32dp
test "$(ls $PD/*.patch | wc -l)" = 4 || { echo "FAIL: $PD does not hold 4 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B30..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
cmp -s $P/kernel/rp4pro-boot/rp4pro-dpxbar.c $EM/drv.c || { echo "FAIL: kernel/rp4pro-boot/rp4pro-dpxbar.c is not the committed driver"; exit 1; }
echo "exported series $PD = the 4 commits (patch-id); repo copy kernel/rp4pro-boot/rp4pro-dpxbar.c = the committed file"
# --- controls: 30 (image) and 30d (same-tree baseline)
test "$(sha256sum $R/boot-rp4pro-30.img | cut -d' ' -f1)" = e8f60180a951c23f562ef8753c2f94791912f03a711ee9467be807bf6256d434 || { echo "FAIL: boot-rp4pro-30.img is not e8f60180"; exit 1; }
(cd $R && sha256sum -c --quiet ctl-30d.sha256) || { echo "FAIL: ctl-30d.sha256"; exit 1; }
(cd $R/ctl-30d-builtin && sha256sum -c --quiet ../ctl-30d-builtin.sha256) || { echo "FAIL: ctl-30d-builtin"; exit 1; }
(cd $R/ctl-30d-ko && sha256sum -c --quiet ../ctl-30d-ko.sha256) || { echo "FAIL: ctl-30d-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-30.txt).tar.gz.sha256) || { echo "FAIL: 30 tarball"; exit 1; }
OC=$R/obj-chg
test "$(cat $OC/include/config/kernel.release)" = "$(cat $R/rel-30.txt)" && gzip -dc $R/Image-30.gz | cmp -s - $OC/arch/arm64/boot/Image || { echo "FAIL: obj-chg no longer holds image 30 (read-only reference)"; exit 1; }
cmp $R/ctl-30d-board.dtb $OC/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb && cmp $R/ctl-30d-modules.builtin.modinfo $OC/modules.builtin.modinfo \
	&& test "$(grep -v INITRAMFS_SOURCE $R/ctl-30d.config)" = "$(grep -v INITRAMFS_SOURCE $OC/.config)" \
	&& cmp -s $R/ctl-30d-vmlinux.a.list <(cd $OC && ar t vmlinux.a) || { echo "FAIL: 30d baseline dtb / builtin modinfo / config / member list differ from image 30's (obj-chg)"; exit 1; }
echo "controls: boot-rp4pro-30.img e8f60180, ctl-30d.sha256, ctl-30d-builtin.sha256 ($(wc -l < $R/ctl-30d-builtin.sha256) files), ctl-30d-ko.sha256 ($(wc -l < $R/ctl-30d-ko.sha256) modules), 30's tarball verify; 30d = 30 (obj-chg, read only) in release, board dtb, builtin modinfo, .config (cpio path aside) and member list"
# --- configuration: 30d's + TYPEC_MUX_RP4PRO_DPXBAR=y; cmdline marker; cpio path
cat > $X/cfg32.py <<'PYC'
import re, sys
def rd(p):
    d = {}
    for l in open(p):
        l = l.rstrip('\n')
        m = re.match(r'^(CONFIG_\w+)=', l) or re.match(r'^# (CONFIG_\w+) is not set$', l)
        if m:
            if m.group(1) in d:
                sys.exit('FAIL: %s twice in %s' % (m.group(1), p))
            d[m.group(1)] = l
    return d
a, b = rd(sys.argv[1]), rd(sys.argv[2])
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(k for k in a if k in b and a[k] != b[k])
if gone or new != ['CONFIG_TYPEC_MUX_RP4PRO_DPXBAR'] or b['CONFIG_TYPEC_MUX_RP4PRO_DPXBAR'] != 'CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y' or chg != ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot30 ', 'rp4pro=firstboot32dp ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot32dp ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-30.cpio"', '/initramfs-32dp.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-30 -> -32dp.cpio')
for k in ('CONFIG_TYPEC_DP_ALTMODE=m', 'CONFIG_TYPEC_MT6360=m', 'CONFIG_CHARGER_MT6360=m', 'CONFIG_TYPEC_TCPM=y', 'CONFIG_TYPEC_TCPCI=y', 'CONFIG_TYPEC=y',
          'CONFIG_I2C_MT65XX=y', 'CONFIG_CHARGER_RP4PRO_SGM41513=y', 'CONFIG_SENSORS_PWM_FAN=y', 'CONFIG_COMMON_CLK_MT6893_IMP_IIC_WRAP=y'):
    if b.get(k.split('=')[0]) != k:
        sys.exit('FAIL: config: %s is %r' % (k, b.get(k.split('=')[0])))
print('.config = %s (%d symbols) + CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y, except CONFIG_CMDLINE (marker firstboot30 -> firstboot32dp) and INITRAMFS_SOURCE; TYPEC_DP_ALTMODE =m, MT6360 TCPC / charger =m, TYPEC / TCPM / TCPCI / I2C_MT65XX / SGM41513 guard / IIC_WRAP clocks =y as 30' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg32.py $R/ctl-30d.config $O/.config || exit 1
python3 -I $X/cfg32.py $R/ctl-29is.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 29is's config"; exit 1; }
echo "  control: the same config check against ctl-29is.config fails ($(cut -c1-100 $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot32dp /rp4pro=firstboot30 /')" = "$(gzip -dc $R/Image-30.gz | strings | grep 'rp4pro=firstboot30 ' | head -1)" \
	&& echo "Image cmdline = image 30's (from Image-30.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 30's beyond the marker"; exit 1; }
mkdir $X/cpio30 && (cd $X/cpio30 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-30.cpio)
DC=$(diff -rq $X/cpio30 $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio30/init and $X/cpio/init differ;" && test "$(diff $X/cpio30/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio30/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(30|32dp)' \
	&& echo "embedded cpio = image 30's except /init's two VARIANT lines (30 -> 32dp)" || { echo "FAIL: cpio differs from 30's: $DC"; exit 1; }
# --- device tree: 30d's + exactly the new nodes / i2c6 properties (structured compare)
B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
awk '$0 == "\tcat > $X/dt29i.py <<\047PYDT\047" {f=1; next} f && $0 == "PYDT" {exit} f' $0 | awk '/^def parse/,/^def strs/' | sed '/^def strs/,$d' > $X/dtlib.py
grep -q '^def parse(p):$' $X/dtlib.py && grep -q '^def cells(b):$' $X/dtlib.py || { echo "FAIL: dt parser source not found in this script"; exit 1; }
cat > $X/dt32.py <<'PYDT32'
import struct, sys
exec(open(sys.argv[3]).read())
# dt32.py <old dtb> <new dtb> <dtlib.py>: every node and property equal (phandle cells may differ only when both point to the same
# path) except: the connector gains altmodes/displayport + ports/port@1/endpoint; /pinctrl gains i2c6-pins/pins-bus; i2c6 gets
# status okay, the clocks / names, pins, and exactly one child typec-mux@50 with its port/endpoint.  Endpoints point at each other.
A, B = parse(sys.argv[1]), parse(sys.argv[2])
fails = []
fail = fails.append
if (A['rsv'], A['cpu'], A['ver']) != (B['rsv'], B['cpu'], B['ver']):
    fail('header / memreserve differ')
na, nb = A['nodes'], B['nodes']
CON = '/i2c5@11F00000/pmic@34/tcpc/connector'; I2C6 = '/i2c6@11F01000'; MUX = I2C6 + '/typec-mux@50'
pio = [p for p in nb if 'gpio-controller' in nb[p] and 'pinctrl' in p.split('/')[-1]]
if len(pio) != 1:
    fail('pio node: %r' % pio)
PIO = pio[0] if pio else '/pinctrl'
WANT = {CON + '/altmodes', CON + '/altmodes/displayport', CON + '/ports', CON + '/ports/port@1', CON + '/ports/port@1/endpoint',
        PIO + '/i2c6-pins', PIO + '/i2c6-pins/pins-bus', MUX, MUX + '/port', MUX + '/port/endpoint'}
rm, add = set(na) - set(nb), set(nb) - set(na)
if rm or add != WANT:
    fail('removed nodes %r, added %r (expected %r)' % (sorted(rm), sorted(add), sorted(WANT)))
renum = 0
for p in sorted(set(na) & set(nb)):
    if [c for c in A['order'][p] if c in nb] != [c for c in B['order'][p] if c in na]:
        fail('%s: child order differs' % p)
    pa, pb = na[p], nb[p]
    if p == I2C6:
        exp = dict(pa)
        for k in ('status', 'clocks', 'clock-names', 'pinctrl-names', 'pinctrl-0'):
            exp.pop(k, None)
        got = {k: v for k, v in pb.items() if k not in ('status', 'clocks', 'clock-names', 'pinctrl-names', 'pinctrl-0')}
        if exp != got:
            fail('i2c6: properties beyond status / clocks / clock-names / pinctrl changed: %r' % sorted(set(exp.items()) ^ set(got.items())))
        continue
    if list(pa) != list(pb):
        fail('%s: property names %r -> %r' % (p, list(pa), list(pb)))
        continue
    for n in pa:
        x, y = pa[n], pb[n]
        if n == 'phandle' or x == y:
            continue
        cx, cy = cells(x), cells(y)
        if cx is not None and cy is not None and len(cx) == len(cy) and not [i for i, (u, v) in enumerate(zip(cx, cy)) if u != v and not (u in A['ph'] and v in B['ph'] and A['ph'][u] == B['ph'][v])]:
            renum += 1
            continue
        fail('%s: %s changed' % (p, n))
ph = {v: k for k, v in B['ph'].items()}
def ref(path, prop):
    c = cells(nb[path][prop])
    return [B['ph'].get(x) for x in c] if c else None
def strl(b):
    return [x.decode() for x in b.split(b'\0')[:-1]]
I = nb.get(I2C6, {})
if I.get('status') != b'okay\0' or cells(I.get('clock-frequency', b'')) != [400000] or strl(I.get('clock-names', b'')) != ['main', 'dma', 'arb'] or strl(I.get('pinctrl-names', b'')) != ['default']:
    fail('i2c6: status / clock-frequency / clock-names / pinctrl-names: %r' % {k: I.get(k) for k in ('status', 'clock-frequency', 'clock-names', 'pinctrl-names')})
cl = cells(I.get('clocks', b'')) or []
want_cl = [('imp_iic_wrap_n', 1), ('infracfg_ao', 73), ('infracfg_ao', 63)]
got_cl = [(B['ph'].get(cl[i], '?').split('/')[-1].split('@')[0], cl[i + 1]) for i in range(0, len(cl) - 1, 2)]
if got_cl != want_cl:
    fail('i2c6 clocks %r, expected %r' % (got_cl, want_cl))
if [B['ph'].get(x) for x in cells(I.get('pinctrl-0', b'')) or []] != [PIO + '/i2c6-pins']:
    fail('i2c6 pinctrl-0 is not i2c6-pins')
if B['order'].get(I2C6) != [MUX]:
    fail('i2c6 children %r (only typec-mux@50 allowed: nothing at 0x34 / 0x3e / 0x51 / 0x56)' % B['order'].get(I2C6))
pb_ = nb.get(PIO + '/i2c6-pins/pins-bus', {})
if cells(pb_.get('pinmux', b'')) != [0xc801, 0xc901] or cells(pb_.get('drive-strength-microamp', b'')) != [1000] or sorted(pb_) != ['bias-pull-up', 'drive-strength-microamp', 'pinmux']:
    fail('i2c6 pins: %r' % pb_)
m = nb.get(MUX, {})
if sorted(m) != ['compatible', 'enable-gpios', 'mode-switch', 'orientation-switch', 'power-gpios', 'reg'] or m['compatible'] != b'retroid,rp4pro-dpxbar\0' or cells(m['reg']) != [0x50]:
    fail('typec-mux@50 properties: %r' % sorted(m))
else:
    for prop, pin in (('enable-gpios', 112), ('power-gpios', 113)):
        c = cells(m[prop])
        if len(c) != 3 or B['ph'].get(c[0]) != PIO or c[1:] != [pin, 0]:
            fail('%s = %r' % (prop, c))
dpn = nb.get(CON + '/altmodes/displayport', {})
if sorted(dpn) != ['svid', 'vdo'] or dpn['svid'] != b'\xff\x01' or cells(dpn['vdo']) != [0x1c46]:
    fail('altmodes/displayport: %r' % dpn)
if cells(nb.get(CON + '/ports/port@1', {}).get('reg', b'')) != [1] or B['order'].get(CON + '/ports') != [CON + '/ports/port@1']:
    fail('connector ports: only port@1 (SuperSpeed) expected')
e1, e2 = CON + '/ports/port@1/endpoint', MUX + '/port/endpoint'
if e1 in nb and e2 in nb and (ref(e1, 'remote-endpoint') != [e2] or ref(e2, 'remote-endpoint') != [e1]):
    fail('endpoints do not point at each other')
for k in ('sink-pdos', 'source-pdos', 'op-sink-microwatt', 'data-role', 'power-role', 'try-power-role'):
    if na.get(CON, {}).get(k) != nb.get(CON, {}).get(k):
        fail('connector %s changed' % k)
# relative to the old dtb (chopin leftovers such as the unused xmusb350 pin states, and cells that only look like <&pio n>, exist
# in both): no NEW pinmux of GPIO110..113 / 200 / 201 except i2c6-pins, and the only NEW <&pio 110..113> cells are the crossbar's
def scan(D, pio_path):
    pio_ph = [v for v, p in D['ph'].items() if p == pio_path]
    mux, users = {}, set()
    for p, pr in D['nodes'].items():
        if 'pinmux' in pr:
            pins = set(c_ >> 8 for c_ in cells(pr['pinmux'])) & {110, 111, 112, 113, 200, 201}
            if pins:
                mux[p] = sorted(pins)
        for n, v in pr.items():
            c_ = cells(v)
            if not c_ or n in ('pinmux', 'phandle', 'reg') or 'pinctrl-' in n:
                continue
            for i in range(len(c_) - 1):
                if c_[i] in pio_ph and c_[i + 1] in (110, 111, 112, 113):
                    users.add((c_[i + 1], p, n))
    return mux, users
mo, uo = scan(A, PIO)
mn, un = scan(B, PIO)
newmux = {p: v for p, v in mn.items() if mo.get(p) != v}
if newmux != {PIO + '/i2c6-pins/pins-bus': [200, 201]} or [p for p in mo if p not in mn]:
    fail('pinmux of GPIO110..113 / 200 / 201 changed: %r' % newmux)
if sorted(un - uo) != [(112, MUX, 'enable-gpios'), (113, MUX, 'power-gpios')] or uo - un:
    fail('<&pio 110..113> references changed: added %r, removed %r' % (sorted(un - uo), sorted(uo - un)))
for p in sorted(mo):
    for q, pr in nb.items():
        for n, v in pr.items():
            if n.startswith('pinctrl-') and n != 'pinctrl-names' and any(B['ph'].get(c_) == p.rsplit('/', 1)[0] or B['ph'].get(c_) == p for c_ in (cells(v) or [])):
                fail('old GPIO110..113 pin state %s is used by %s %s' % (p, q, n))
for p in nb:
    if p.lower().startswith(I2C6.lower()) and p != I2C6 and not p.startswith(MUX):
        fail('extra node under i2c6: %s' % p)
if fails:
    for f in fails:
        print('FAIL: dt: ' + f)
    sys.exit(1)
print('dtb: %d nodes -> %d; added exactly the 10 nodes (connector altmodes/displayport svid 0xff01 vdo 0x1c46; connector ports/port@1/endpoint <-> typec-mux@50/port/endpoint; /pinctrl i2c6-pins GPIO200/201 f1 1000 uA; i2c6@11F01000/typec-mux@50 retroid,rp4pro-dpxbar reg 0x50 enable <&pio 112 0> power <&pio 113 0> orientation-switch mode-switch); i2c6: status okay, clock-frequency 400 kHz, clocks imp_iic_wrap_n 1 / infracfg_ao 73 (APDMA) / infracfg_ao 63 (I2C6), names main/dma/arb, pinctrl i2c6-pins, typec-mux@50 the only child; connector PDOs / roles unchanged; every other node and property equal (%d property values differ only by renumbered phandles to the same node path); no new pinmux of GPIO110..113 (old chopin pin states unchanged and unused), the only new <&pio 110..113> users = typec-mux@50 enable 112 / power 113' % (len(na), len(nb), renum))
PYDT32
python3 -I $X/dt32.py $R/ctl-30d-board.dtb $B $X/dtlib.py || exit 1
$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-30d-board.dtb > $X/d30.dts; $O/scripts/dtc/dtc -q -I dtb -O dts $B > $X/d32.dts
diff -u $X/d30.dts $X/d32.dts > $R/dt32dp-raw.diff || true
echo "dtb: raw dtc -O dts diff out-rp4pro/dt32dp-raw.diff ($(grep -c '^[-+][^-+]' $R/dt32dp-raw.diff) lines)"
python3 -I $X/dt32.py $R/ctl-30d-board.dtb $R/ctl-30d-board.dtb $X/dtlib.py > $X/dtc1.txt 2>&1 && { echo "FAIL: control: the dt check passes on 30d's dtb against itself"; exit 1; }
echo "  control: the same dt check with 30d's dtb as the new one fails ($(head -1 $X/dtc1.txt | cut -c1-100))"
awk '$0 == "\tcat > $X/dtmut.py <<\047PYMD\047" {f=1; next} f && $0 == "PYMD" {exit} f' $0 > $X/dtmut.py
grep -q '^d\[hit + off\] = val$' $X/dtmut.py || { echo "FAIL: dtmut.py source not found"; exit 1; }
python3 -I $X/dtmut.py $B $X/mut1.dtb i2c6@11F01000/typec-mux@50 reg 3 0x56 || { echo "FAIL: mutation 1"; exit 1; }
python3 -I $X/dt32.py $R/ctl-30d-board.dtb $X/mut1.dtb $X/dtlib.py > $X/dtc2.txt 2>&1 && { echo "FAIL: control: the dt check passes with reg 0x56"; exit 1; }
echo "  control: the same dt check on a copy of 32dp's dtb with reg 0x50 -> 0x56 fails ($(head -1 $X/dtc2.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut2.dtb i2c6@11F01000/typec-mux@50 enable-gpios 7 0x6e || { echo "FAIL: mutation 2"; exit 1; }
python3 -I $X/dt32.py $R/ctl-30d-board.dtb $X/mut2.dtb $X/dtlib.py > $X/dtc3.txt 2>&1 && { echo "FAIL: control: the dt check passes with the enable GPIO on 110"; exit 1; }
echo "  control: the same dt check on a copy with enable-gpios 112 -> 110 fails ($(head -1 $X/dtc3.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut3.dtb i2c5@11F00000/pmic@34/tcpc/connector/altmodes/displayport vdo 3 0x45 || { echo "FAIL: mutation 3"; exit 1; }
python3 -I $X/dt32.py $R/ctl-30d-board.dtb $X/mut3.dtb $X/dtlib.py > $X/dtc4.txt 2>&1 && { echo "FAIL: control: the dt check passes with vdo 0x1c45"; exit 1; }
echo "  control: the same dt check on a copy with vdo 0x1c46 -> 0x1c45 fails ($(head -1 $X/dtc4.txt | cut -c1-100))"
# --- built-in objects: 30d's members + the new object; every member byte-identical except chopin-dtb.o (= the new dtb),
# .vmlinux.export.o (the new driver's of: alias) and the release / marker / payload ones, each explained (objs29.py adapted)
(cd $O && ar t vmlinux.a) > $X/members.txt
test "$(grep -v -x -F $NEWO $X/members.txt)" = "$(cat $R/ctl-30d-vmlinux.a.list)" && test "$(grep -c -x -F $NEWO $X/members.txt)" = 1 \
	|| { echo "FAIL: vmlinux.a members are not 30d's + $NEWO: $(diff $R/ctl-30d-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
cmp -s $R/ctl-30d-vmlinux.a.list $X/members.txt && { echo "FAIL: control: 30d's list equals 32dp's"; exit 1; }
echo "vmlinux.a: $(wc -l < $X/members.txt) members = 30d's $(wc -l < $R/ctl-30d-vmlinux.a.list) + $NEWO"
awk '$0 == "\tcat > $X/objs29.py <<\047PYO\047" {f=1; next} f && $0 == "PYO" {exit} f' $0 > $X/objs29.py
grep -q "^NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}$" $X/objs29.py && grep -q '^REQ = PAY | {DTO, FANO, EXO}$' $X/objs29.py \
	&& grep -q "^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)$" $X/objs29.py && grep -q 'rb.\^(mt6577_auxadc|ntc_thermistor)\\.alias=(of:N\\\*T\\\*C|platform:)' $X/objs29.py \
	|| { echo "FAIL: objs29.py source not found in this script"; exit 1; }
sed -e "s#^NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}\$#NEWO = {'$NEWO'}#" \
    -e 's/^REQ = PAY | {DTO, FANO, EXO}$/REQ = PAY | {DTO, EXO}/' \
    -e "/^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)\$/d" \
    -e 's/(mt6577_auxadc|ntc_thermistor)\\.alias=(of:N\\\*T\\\*C|platform:)/rp4pro_dpxbar\\.alias=of:N\\*T\\*Cretroid,rp4pro-dpxbar/' \
    -e "s/(len(mem) - 2, len(mem) - len(diff), len(diff))/(len(mem) - 1, len(mem) - len(diff), len(diff))/" \
    -e "s/members (without the 2 new ones)/members (without the new one)/" -e "s/to the 28 build/to the base build/g" \
    -e "s/added mt6577_auxadc \/ ntc_thermistor aliases/added rp4pro_dpxbar aliases/" \
    -e "s/alias strings (of: + platform:) of mt6577_auxadc \/ ntc_thermistor, now built in/alias strings of rp4pro_dpxbar (new, built in)/" $X/objs29.py > $X/objs32.py
grep -q "^NEWO = {'$NEWO'}\$" $X/objs32.py && grep -q '^REQ = PAY | {DTO, EXO}$' $X/objs32.py && ! grep -q 'FANO)$' $X/objs32.py && grep -q 'rp4pro_dpxbar\\.alias=of' $X/objs32.py \
	&& ! grep -q 'mt6577_auxadc|ntc_thermistor' $X/objs32.py || { echo "FAIL: objs32.py derivation"; exit 1; }
OARGS="$R/ctl-30d.config $O/.config $R/initramfs-30.cpio $R/initramfs-32dp.cpio $(cat rel-30d.txt) $REL 30 32dp"
python3 -I $X/objs32.py $R/ctl-30d-builtin $O $X/members.txt $R/ctl-30d-board.dtb $B $OARGS > $X/objs32.txt || { cat $X/objs32.txt; exit 1; }
grep -v '^DIFFERS ' $X/objs32.txt
grep '^DIFFERS ' $X/objs32.txt | cut -d' ' -f2 > $X/differ.txt
mkdir -p $X/mut/kernel && cp -a $O/kernel/sys.o $X/mut/kernel/sys.o
python3 -I - $X/mut/kernel/sys.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT
mkdir -p $X/ob2 && for m in $(cat $X/members.txt) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob2/$(dirname $m); ln -s $O/$m $X/ob2/$m; done
rm $X/ob2/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob2/kernel/sys.o
python3 -I $X/objs32.py $R/ctl-30d-builtin $X/ob2 $X/members.txt $R/ctl-30d-board.dtb $B $OARGS > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs32.py $R/ctl-30d-builtin $O $X/members.txt $R/ctl-30d-board.dtb $R/ctl-30d-board.dtb $OARGS > $X/objdtb.txt 2>&1 && { echo "FAIL: control: the member test passes with 30d's dtb given as 32dp's"; exit 1; }
grep -q '^FAIL: objects: chopin-dtb.o payload is not the dtb' $X/objdtb.txt && echo "  control: the same member test with 30d's dtb named as 32dp's fails ($(tail -1 $X/objdtb.txt))" \
	|| { cat $X/objdtb.txt; echo "FAIL: chopin-dtb control failed in an unexpected way"; exit 1; }
mkdir -p $X/ob3 && cp -a $X/ob2/. $X/ob3/ && rm $X/ob3/kernel/sys.o && ln -s $O/kernel/sys.o $X/ob3/kernel/sys.o
mkdir -p $X/mut2 && cp $O/.vmlinux.export.o $X/mut2/e.o && python3 -I - $X/mut2/e.o <<'PYMUT3'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'__ksymtab_strings'][0]
d[t[4] + 1] ^= 0x01
open(p, 'wb').write(d)
PYMUT3
rm $X/ob3/.vmlinux.export.o && ln -s $X/mut2/e.o $X/ob3/.vmlinux.export.o
python3 -I $X/objs32.py $R/ctl-30d-builtin $X/ob3 $X/members.txt $R/ctl-30d-board.dtb $B $OARGS > $X/objexp.txt 2>&1 && { echo "FAIL: control: the member test passes with a flipped byte in .vmlinux.export.o"; exit 1; }
echo "  control: the same member test with one __ksymtab_strings byte flipped in a copy of .vmlinux.export.o fails ($(tail -1 $X/objexp.txt | cut -c1-110))"
for f in drivers/i2c/busses/i2c-mt65xx.o drivers/i2c/i2c-core-base.o drivers/i2c/i2c-core-of.o drivers/i2c/i2c-core-smbus.o drivers/i2c/i2c-dev.o \
	drivers/usb/typec/class.o drivers/usb/typec/mux.o drivers/usb/typec/bus.o drivers/usb/typec/tcpm/tcpm.o drivers/usb/typec/tcpm/tcpci.o \
	drivers/usb/mtu3/mtu3_dr.o drivers/usb/mtu3/mtu3_core.o drivers/usb/roles/class.o drivers/gpio/gpiolib.o drivers/gpio/gpiolib-of.o \
	drivers/pinctrl/mediatek/pinctrl-paris.o drivers/pinctrl/mediatek/pinctrl-mt6893.o drivers/clk/mediatek/clk-mt6893-imp_iic_wrap.o \
	drivers/power/supply/rp4pro-sgm41513.o drivers/power/supply/power_supply_core.o drivers/hwmon/pwm-fan.o drivers/soc/mediatek/mtk-mcupm-lp.o \
	drivers/cpuidle/cpuidle-psci.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o \
	drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o drivers/base/core.o drivers/of/property.o; do
	test -e $R/ctl-30d-builtin/$f || { echo "FAIL: $f not a 30d member"; exit 1; }
	cmp -s $O/$f $R/ctl-30d-builtin/$f || { echo "FAIL: $f differs from 30d's"; exit 1; }
done
echo "unchanged and byte-identical to 30d's: i2c-mt65xx.o, i2c-core-base/of/smbus.o, i2c-dev.o, typec class.o / mux.o / bus.o, tcpm.o, tcpci.o, mtu3_dr.o, mtu3_core.o, roles/class.o, gpiolib.o, gpiolib-of.o, pinctrl-paris.o, pinctrl-mt6893.o, clk-mt6893-imp_iic_wrap.o, rp4pro-sgm41513.o, power_supply_core.o, pwm-fan.o, mtk-mcupm-lp.o, cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o, mtk_drm_crtc.o, mtk_dsi.o, mediatek-cpufreq-mcupm.o, base/core.o (fw_devlink), of/property.o"
# --- FP/SIMD: 0 in the new object and in both changed modules, every changed object with code = 30d's count; simdscan.py; positive controls
NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: positive controls $NCT / $NS23"; exit 1; }
n=$(simd_count $O/$NEWO); test "$n" = 0 || { echo "FAIL: $NEWO FP/SIMD $n"; exit 1; }
echo "$NEWO: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$NEWO | grep -c -E '^ +[0-9a-f]+:') instructions)"
grep -q -- '-mgeneral-regs-only' $O/$MX/.rp4pro-dpxbar.o.cmd && echo "$NEWO compiled with -mgeneral-regs-only (.cmd)" || { echo "FAIL: $NEWO built without -mgeneral-regs-only"; exit 1; }
DPKO=$(find $X/t -name typec_displayport.ko)
for k in $KO $DPKO; do n=$(simd_count $k); test "$n" = 0 || { echo "FAIL: $k FP/SIMD $n"; exit 1; }; done
echo "tcpci_mt6360.ko and typec_displayport.ko (tarball): 0 FP/SIMD/SVE instructions"
echo $O/$NEWO > $X/simdlist.txt; echo $KO >> $X/simdlist.txt; echo $DPKO >> $X/simdlist.txt
for m in $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || { echo "  $m: no code"; continue; }
	echo $O/$m >> $X/simdlist.txt
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-30d-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 30d's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 30d's $b (encodings)"
done
b=$(simd_count $R/ctl-30d-builtin/drivers/hwmon/pwm-fan.o)
test "$NCT" = "$b" && { echo "FAIL: control: the equality test passes for aes-neonbs-core.o vs pwm-fan.o"; exit 1; }
echo "  control: the same equality test on aes-neonbs-core.o ($NCT) vs 30d's pwm-fan.o ($b) fails; positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed / new object: $BAD"; exit 1; }
# --- vmlinux symbols: 30d's + names defined in the new object (linker veneers aside); control: an empty new-object list fails
cat > $X/sym32.py <<'PYSY'
import re, subprocess, sys
def names(p):
    out = set()
    for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n'):
        f = l.split()
        if len(f) == 3:
            out.add(f[2])
    return out
a, b = names(sys.argv[1]), names(sys.argv[2])
newobj = names(sys.argv[3]) if sys.argv[3] != '-' else set()
ven = r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$'
gone = [x for x in a - b if not re.match(ven, x) and not x.startswith('__UNIQUE_ID_')]
new = [x for x in b - a if not re.match(ven, x) and x not in newobj and not x.startswith('__UNIQUE_ID_')]
if gone or new or 'rp4pro_dpxbar_probe' not in b - a:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (sorted(gone)[:5], sorted(new)[:5]))
print('vmlinux symbol names = 30d\'s + %d defined in rp4pro-dpxbar.o (linker veneers / __UNIQUE_ID aside: %d gone, %d new in all)' % (len((b - a) & newobj), len(a - b), len(b - a)))
PYSY
python3 -I $X/sym32.py $R/ctl-30d-vmlinux $O/vmlinux $O/$NEWO || exit 1
python3 -I $X/sym32.py $R/ctl-30d-vmlinux $O/vmlinux - > $X/symc.txt 2>&1 && { echo "FAIL: control: the symbol test passes without the new object's names"; exit 1; }
echo "  control: the same symbol test without the new object's names fails ($(cut -c1-100 $X/symc.txt))"
# --- modules: 30d's tarball + typec_displayport.ko; every module identical to 30d's except .modinfo release and the build-id,
# except tcpci_mt6360.ko (U11, tested above); typec_displayport.ko = the same tree's 30d install of it (built, not shipped, in 30)
R30=$(cat rel-30d.txt)
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$( (cd $X/tp && find . -type f | sed "s#$R30#REL#"; echo ./lib/modules/REL/kernel/drivers/usb/typec/altmodes/typec_displayport.ko) | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list is not 30d's + typec_displayport.ko"; exit 1; }
echo "tarball file list = 30d's + lib/modules/$REL/kernel/drivers/usb/typec/altmodes/typec_displayport.ko"
cat > $X/mods32.py <<'PYMOD32'
import os, struct, sys
# mods32.py <new tree> <old tree> <rel new> <rel old> <names to skip, comma-separated>: every other .ko in new = old's module
# in every section except .modinfo (release) and the build-id note.
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    return {d[so + s[0]:d.index(b'\0', so + s[0])].decode(): (d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])) for s in sh}
new, old, rn, ro, skip = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], set(sys.argv[5].split(',')) - {''}
n, sk = 0, []
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        if not f.endswith('.ko'):
            continue
        if f in skip:
            sk.append(f); continue
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs' % f)
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from the old module' % (f, bad))
        n += 1
if sorted(sk) != sorted(skip):
    sys.exit('FAIL: skipped %r, expected %r' % (sk, sorted(skip)))
print('modules: %d compared, every section identical except .modinfo (release) and the build-id note; not compared here: %s' % (n, ', '.join(sorted(sk)) or 'none'))
PYMOD32
python3 -I $X/mods32.py $X/t $X/tp $REL $R30 tcpci_mt6360.ko,typec_displayport.ko || exit 1
cp -a $X/t $X/tm
KM=$(find $X/tm -name panfrost.ko)
python3 -I - $KM <<'PYMUT2'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT2
python3 -I $X/mods32.py $X/tm $X/tp $REL $R30 tcpci_mt6360.ko,typec_displayport.ko > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
mkdir -p $X/dpn/x $X/dpo/x && cp $DPKO $X/dpn/x/ && cp $R/modfull-30d/lib/modules/$R30/kernel/drivers/usb/typec/altmodes/typec_displayport.ko $X/dpo/x/
python3 -I $X/mods32.py $X/dpn $X/dpo $REL $R30 '' | sed 's/^modules: 1 compared/typec_displayport.ko: = the 30d build'"'"'s installed (stripped) typec_displayport.ko/' || exit 1
cp $KO $X/dpn/x/typec_displayport.ko
python3 -I $X/mods32.py $X/dpn $X/dpo $REL $R30 '' > $X/dpc.txt 2>&1 && { echo "FAIL: control: the typec_displayport compare passes with tcpci_mt6360.ko in its place"; exit 1; }
echo "  control: the same compare with tcpci_mt6360.ko in typec_displayport.ko's place fails ($(cut -c1-80 $X/dpc.txt))"
/sbin/modinfo -F depends $DPKO | grep -q . && { echo "FAIL: typec_displayport.ko depends on $(/sbin/modinfo -F depends $DPKO)"; exit 1; }
echo "typec_displayport.ko: no module dependencies (typec class and DRM built in); alias $(/sbin/modinfo -F alias $DPKO | tr '\n' ' ')"
for f in modules.dep modules.alias modules.symbols modules.softdep; do
	test -e $X/t/lib/modules/$REL/$f || continue
	D=$(diff $X/tp/lib/modules/$R30/$f $X/t/lib/modules/$REL/$f | grep '^[<>]' || true)
	echo "$D" | grep -q '^<' && { echo "FAIL: $f lost lines vs 30d"; exit 1; }
	test -z "$D" || ! echo "$D" | grep -v -i 'typec_displayport\|typec:idFF01\|typec:idff01' | grep -q . || { echo "FAIL: $f gained lines beyond typec_displayport: $D"; exit 1; }
	echo "$f = 30d's + $(echo "$D" | grep -c '^>') line(s) of typec_displayport"
done
cmp -s $X/t/lib/modules/$REL/modules.order $X/tp/lib/modules/$R30/modules.order && echo "modules.order = 30d's" || { echo "FAIL: modules.order differs"; exit 1; }
D=$(diff $X/tp/lib/modules/$R30/modules.builtin $X/t/lib/modules/$REL/modules.builtin | grep '^[<>]' | tr '\n' ' ')
test "$D" = "> kernel/drivers/usb/typec/mux/rp4pro-dpxbar.ko " || { echo "FAIL: modules.builtin vs 30d: $D"; exit 1; }
diff <(tr '\0' '\n' < $R/ctl-30d-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 30d"; exit 1; }
grep '^>' $X/bi.txt | grep -v -E '^> rp4pro_dpxbar\.' && { echo "FAIL: builtin modinfo gained lines of other modules"; exit 1; }
echo "modules.builtin = 30d's + rp4pro-dpxbar; modules.builtin.modinfo = 30d's + $(grep -c '^>' $X/bi.txt) lines, all rp4pro_dpxbar.*"
# --- the 30d baseline against image 30 itself (obj-chg, read only): built-in objects equal once the debug info (tree / obj paths)
# is stripped, except the vDSO wrapper and the build timestamp; 32dp's other modules equal image 30's tarball's
awk '$0 == "cat > $X/base28.py <<\047PYB\047" {f=1; next} f && $0 == "PYB" {exit} f' $R/check28e-objs.sh | sed "s/28s vs 28/30d vs 30/; s/the 28s build/the 30d build/; s/image 28/image 30/g; s/ctl-28-builtin/obj-chg/" > $X/base30.py
grep -q "^if sorted(lst) != \['arch/arm64/kernel/vdso-wrap.o', 'init/version-timestamp.o'\]:$" $X/base30.py || { echo "FAIL: base28.py source not found in check28e-objs.sh"; exit 1; }
python3 -I $X/base30.py $R/ctl-30d-builtin $OC $R/ctl-30d-vmlinux.a.list || exit 1
mkdir -p $X/ob4 && for m in $(cat $R/ctl-30d-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob4/$(dirname $m); ln -s $R/ctl-30d-builtin/$m $X/ob4/$m; done
rm $X/ob4/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob4/kernel/sys.o
python3 -I $X/base30.py $X/ob4 $OC $R/ctl-30d-vmlinux.a.list > $X/basec.txt 2>&1 && { echo "FAIL: control: the baseline test passes with a changed kernel/sys.o"; exit 1; }
echo "  control: the same baseline test with a changed kernel/sys.o fails ($(tail -1 $X/basec.txt | head -c 120))"
mkdir $X/t30 && tar xzf $R/mods/rp4pro-mods-$R30.tar.gz -C $X/t30
python3 -I $X/mods32.py $X/t $X/t30 $REL $R30 tcpci_mt6360.ko,typec_displayport.ko | sed "s/the old module/image 30's tarball module/; s/^modules:/modules vs image 30's tarball (mods\/rp4pro-mods-$R30.tar.gz, e7fef9c1):/" || exit 1
echo "32dp: image 30 + U11 in tcpci_mt6360.ko + rp4pro-dpxbar (built in) + the usbc DT change + typec_displayport.ko shipped; every other object, the other modules and the rest of the DT = 30's"
