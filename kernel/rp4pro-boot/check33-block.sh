# check33-block.sh: the 33 block of check33.sh (sourced inside "if [ $Z33 = 1 ]"; uses V R P K O X REL BI CL TB and simd_count
# from check33.sh).  Made from check32dp-block.sh (copy; that file is not edited): same tests with base 31b instead of 30d, plus
# the PDO commit, the comparison with image 32dp's own build (obj-32dp + its tarball, read only) and the EEM host tests of 31.
# 33 = image 31 (30 + SVS/EEM applied, eem=2) + the code commits of 32dp (cherry-picks: U11 5a660476c, rp4pro-dpxbar b31b49e59,
# usbc dtsi cb0e589a6) + the PR_Swap fix (connector source-pdos + PDO_FIXED_DUAL_ROLE | PDO_FIXED_DATA_SWAP, = stock's
# dpm_caps flags) + marker firstboot33.  Base = the 31b build (rp4pro-boot31 built in the same tree wt-33 and obj dir obj-33;
# ctl-31b-*, saved by save-ctl-31b.sh), so objects compare byte for byte.  31b itself is compared with image 31's build (obj-31,
# read only).  Every new test below is also run once on something that must fail it.
B31=rp4pro-boot31; DD=arch/arm64/boot/dts/mediatek; UDTS=$DD/mt6893-retroid-rp4pro-usbc.dtsi; MX=drivers/usb/typec/mux
NEWO=$MX/rp4pro-dpxbar.o; NEWC=$MX/rp4pro-dpxbar.c; TC6=drivers/usb/typec/tcpm/tcpci_mt6360.c
S1="usb: typec: tcpci_mt6360: restore the alert mask after a TCPC reset"
S2="usb: typec: mux: rp4pro-dpxbar: USB-C DP crossbar at i2c6 0x50 (rp4pro local)"
S3="arm64: dts: rp4pro: USB-C DP alt mode, USB-C side (altmodes, i2c6, crossbar) (rp4pro local)"
S4="arm64: dts: rp4pro: USB-C source PDO with stock's dual-role flags, so a DRP partner can ask for PR_Swap (rp4pro local)"
S5="arm64: configs: rp4pro: marker firstboot33 (31 + U11 + DP alt mode S1/S2 + PR_Swap PDO flags)"
P1=5a660476c; P2=b31b49e59; P3=cb0e589a6
for r in 26 26z 27 27z 28 28e 28w 28a 29 29i 30 31 32dp; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 33 release equals image $r's"; exit 1; }
done
test "$(cat rel-31b.txt)" = "$(cat rel-31.txt)" || { echo "FAIL: the 31b baseline release is not image 31's"; exit 1; }
mkdir $X/tp && tar xzf $R/mods-31b/rp4pro-mods-$(cat rel-31b.txt).tar.gz -C $X/tp && (cd $R/mods-31b && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-31b.txt).tar.gz.sha256) \
	|| { echo "FAIL: 31b tarball"; exit 1; }
test "$(git -C $K branch --show-current)" = rp4pro-boot33 || { echo "FAIL: $K is not on rp4pro-boot33"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "33 release = HEAD of rp4pro-boot33 ($H), differs from 26..32dp's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
# --- branch = 31 + exactly the five named commits, each touching only its files; commits 1-3 = 32dp's code commits (patch-id)
pid() { git -C $K show $1 | git patch-id --stable | cut -d' ' -f1; }
brchk33() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 5 || { echo "HEAD is $b + $n commits, not + 5"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~5 HEAD~4)" = $TC6 || { echo "commit 1 is not tcpci_mt6360.c alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~4 HEAD~3 | LC_ALL=C sort | tr '\n' ' ')" = "$MX/Kconfig $MX/Makefile $NEWC " || { echo "commit 2 touches $(git -C $K diff --name-only HEAD~4 HEAD~3 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~3 HEAD~2)" = $UDTS || { echo "commit 3 is not the usbc dtsi alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1)" = $UDTS || { echo "commit 4 is not the usbc dtsi alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_33.config || { echo "commit 5 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~4)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD~3)" = "$S2" && test "$(git -C $K log -1 --format=%s HEAD~2)" = "$S3" \
		&& test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S4" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S5" || { echo "commit subjects differ"; return 1; }
	test "$(pid HEAD~4)" = "$(pid $P1)" && test "$(pid $P1)" = "$(pid rp4pro-u11)" || { echo "commit 1 is not 32dp's $P1 / rp4pro-u11 (patch-id)"; return 1; }
	test "$(pid HEAD~3)" = "$(pid $P2)" || { echo "commit 2 is not 32dp's $P2 (patch-id)"; return 1; }
	test "$(pid HEAD~2)" = "$(pid $P3)" || { echo "commit 3 is not 32dp's $P3 (patch-id)"; return 1; }
	test "$(git -C $K rev-list --count rp4pro-boot30..rp4pro-boot32dp)" = 4 && test "$(git -C $K rev-parse rp4pro-boot32dp~3)" = "$(git -C $K rev-parse $P1)" \
		&& test "$(git -C $K rev-parse rp4pro-boot32dp~2)" = "$(git -C $K rev-parse $P2)" && test "$(git -C $K rev-parse rp4pro-boot32dp~1)" = "$(git -C $K rev-parse $P3)" \
		|| { echo "$P1 / $P2 / $P3 are not 32dp's three code commits"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~4) (U11 = 32dp $P1 = rp4pro-u11 by patch-id) + $(git -C $K rev-parse --short=9 HEAD~3) (driver = 32dp $P2 by patch-id) + $(git -C $K rev-parse --short=9 HEAD~2) (usbc dtsi = 32dp $P3 by patch-id) + $(git -C $K rev-parse --short=9 HEAD~1) (source PDO flags, usbc dtsi) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_33.config); 32dp's marker commit $(git -C $K rev-parse --short=9 rp4pro-boot32dp) not picked"
}
BR=$(brchk33 $B31) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B31 HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk33 rp4pro-boot30) && { echo "FAIL: control: the branch check passes with base rp4pro-boot30"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot30 fails ($BR)"
# --- Kconfig / Makefile: added lines only
MD=$(git -C $K diff -U0 $B31 HEAD -- $MX/Makefile | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$MD" = "+obj-\$(CONFIG_TYPEC_MUX_RP4PRO_DPXBAR)	+= rp4pro-dpxbar.o" && echo "mux Makefile: one added line ($MD), nothing removed" || { echo "FAIL: Makefile diff: $MD"; exit 1; }
KD=$(git -C $K diff -U0 $B31 HEAD -- $MX/Kconfig | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
echo "$KD" | grep -q '^-' && { echo "FAIL: Kconfig removes lines"; exit 1; }
echo "$KD" | grep -q '^+config TYPEC_MUX_RP4PRO_DPXBAR$' && echo "$KD" | grep -q '^+	depends on I2C && OF && GPIOLIB$' && test "$(echo "$KD" | grep -c '^+config ')" = 1 \
	&& echo "mux Kconfig: $(echo "$KD" | wc -l) added lines (one new symbol TYPEC_MUX_RP4PRO_DPXBAR, depends on I2C && OF && GPIOLIB), nothing removed" || { echo "FAIL: Kconfig diff: $KD"; exit 1; }
# --- U11 in source and in the module: mt6360_tcpc_init() re-applies ALERT_MASK 0x007f once irq_ready; 31's module does not
DU=$(git -C $K diff -U0 $B31 HEAD -- $TC6 | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$(echo "$DU" | grep -c '^-')" = 1 && echo "$DU" | grep -q -x -F -- '-	return regmap_write(regmap, MT6360_REG_MODECTRL2, 0x7A);' \
	&& echo "$DU" | grep -q -x -F -- '+	mti->irq_ready = true;' && echo "$DU" | grep -q -x -F -- '+	ret = mt6360_tcpc_write16(regmap, TCPC_ALERT_MASK, MT6360_ALERT_MASK);' \
	&& echo "tcpci_mt6360.c: U11 (1 line replaced, $(echo "$DU" | grep -c '^+') added: irq_ready, re-applied ALERT_MASK at the end of mt6360_tcpc_init)" || { echo "FAIL: tcpci_mt6360.c diff is not U11: $DU"; exit 1; }
KO=$(find $X/t -name tcpci_mt6360.ko); KO31=$(find $X/tp -name tcpci_mt6360.ko)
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
UN=$(python3 -I $X/u11.py $KO) || { echo "$UN"; exit 1; }; UO=$(python3 -I $X/u11.py $KO31) || { echo "$UO"; exit 1; }
echo "$UN" | grep -q -E '^mt6360_tcpc_init [^;]*0x12=0x7f' && echo "$UN" | grep -q -E 'mt6360_tcpc_probe [^;]*0x12=0x7f' \
	&& echo "tcpci_mt6360.ko (tarball) 2-byte register writes: $UN" || { echo "FAIL: 33 module: $UN"; exit 1; }
echo "$UO" | grep -q -E '^mt6360_tcpc_init [^;]*0x12=0x7f' && { echo "FAIL: control: 31's module already re-applies the mask in init: $UO"; exit 1; }
echo "  control: image 31's (31b) module: $UO (no 0x12=0x7f in mt6360_tcpc_init: the test tells them apart)"
strings -a $KO | grep -q -F 'TCPC re-init: alert mask 0x%04x restored' && ! strings -a $KO31 | grep -q -F 'TCPC re-init' \
	&& echo "tcpci_mt6360.ko carries the U11 log line, 31's does not" || { echo "FAIL: U11 log string"; exit 1; }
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
	strings -a $R/ctl-31b-vmlinux | grep -q -F "$s" && { echo "FAIL: control: '$s' already in 31b's vmlinux"; exit 1; }
done
echo "driver strings (compatible, reverse-orientation line, attach / detach lines) in the object and in vmlinux; absent from 31b's vmlinux"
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
git -C $K diff -U0 HEAD~3 HEAD~2 -- $UDTS > $X/dts32.diff
python3 -I $X/dts32.py $X/dts32.diff || exit 1
sed 's/^+		enable-gpios = <&pio 112 GPIO_ACTIVE_HIGH>;$/+		enable-gpios = <\&pio 110 GPIO_ACTIVE_HIGH>;/' $X/dts32.diff > $X/dts32m.diff
cmp -s $X/dts32.diff $X/dts32m.diff && { echo "FAIL: dts mutation changed nothing"; exit 1; }
python3 -I $X/dts32.py $X/dts32m.diff > $X/dtsc.txt 2>&1 && { echo "FAIL: control: the dts test passes with the enable GPIO on 110"; exit 1; }
echo "  control: the same dts test with enable-gpios on GPIO110 fails ($(head -1 $X/dtsc.txt | cut -c1-90))"
# --- the PDO commit (HEAD~1): comment lines changed + exactly the source-pdos line replaced by the same PDO with stock's flags
cat > $X/dtspdo.py <<'PYPDO'
import sys
# dtspdo.py <unified diff -U0 of the usbc dtsi>: removed / added non-comment lines must be exactly the old and the new source-pdos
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
r = [x.strip() for x in rm if not com(x)]; a = [x.strip() for x in add if not com(x)]
old = ['source-pdos = <PDO_FIXED(5000, 1000, PDO_FIXED_USB_COMM)>;']
new = ['source-pdos = <PDO_FIXED(5000, 1000, PDO_FIXED_DUAL_ROLE | PDO_FIXED_USB_COMM | PDO_FIXED_DATA_SWAP)>;']
if r != old or a != new:
    sys.exit('FAIL: PDO commit: code lines removed %r, added %r' % (r, a))
print('PDO commit: %d comment lines replaced by %d; code: exactly "%s" -> "%s" (same 5 V 1 A; + dual-role power, + dual-role data; no externally powered / suspend / unchunked bit; sink-pdos, roles, try-power-role untouched)' % (len(rm) - 1, len(add) - 1, old[0], new[0]))
PYPDO
git -C $K diff -U0 HEAD~2 HEAD~1 -- $UDTS > $X/dtspdo.diff
python3 -I $X/dtspdo.py $X/dtspdo.diff || exit 1
sed 's/PDO_FIXED_DATA_SWAP)>;$/PDO_FIXED_DATA_SWAP | PDO_FIXED_EXTPOWER)>;/' $X/dtspdo.diff > $X/dtspdom.diff
cmp -s $X/dtspdo.diff $X/dtspdom.diff && { echo "FAIL: PDO mutation changed nothing"; exit 1; }
python3 -I $X/dtspdo.py $X/dtspdom.diff > $X/dtspdoc.txt 2>&1 && { echo "FAIL: control: the PDO commit test passes with EXTPOWER added"; exit 1; }
echo "  control: the same PDO commit test with PDO_FIXED_EXTPOWER added fails ($(cut -c1-90 $X/dtspdoc.txt))"
(cat $X/dtspdo.diff; printf '%s\n' '-			sink-pdos = <PDO_FIXED(5000, 3000, PDO_FIXED_USB_COMM)>;' '+			sink-pdos = <PDO_FIXED(5000, 3000, PDO_FIXED_DUAL_ROLE | PDO_FIXED_USB_COMM)>;') > $X/dtspdom2.diff
python3 -I $X/dtspdo.py $X/dtspdom2.diff > $X/dtspdoc2.txt 2>&1 && { echo "FAIL: control: the PDO commit test passes with a sink-pdos change"; exit 1; }
echo "  control: the same PDO commit test with a sink-pdos change added fails ($(cut -c1-90 $X/dtspdoc2.txt))"
git -C $K show HEAD~1:$UDTS | grep -c 'sink-pdos = <PDO_FIXED(5000, 3000, PDO_FIXED_USB_COMM)>;' | grep -qx 1 && ! git -C $K show HEAD~1:$UDTS | grep -E 'PDO_FIXED\([0-9]+' | grep -v -E 'PDO_FIXED\(5000, ' \
	&& echo "usbc dtsi at 33: one sink PDO, 5 V 3 A USB comm (unchanged from 31 / 32dp; no higher-voltage sink PDO)" || { echo "FAIL: sink PDOs changed"; exit 1; }
# --- fragment: 31's CONFIG lines with the marker firstboot33 + the new symbol, nothing else (eem=2 kept)
fragchk() {
	test "$( (git -C $K show $B31:arch/arm64/configs/rp4pro_31.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot31 /rp4pro=firstboot33 /'; echo CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y) )" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_33.config > $X/frag33
fragchk $X/frag33 && grep -q 'mediatek_cpufreq_mcupm.eem=2 ' $X/frag33 && echo "rp4pro_33.config: rp4pro_31.config's CONFIG lines with the marker firstboot33 (eem=2 kept) + CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y, nothing else" || { echo "FAIL: rp4pro_33.config"; exit 1; }
sed 's/^CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y$/CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=m/' $X/frag33 > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with =m"; exit 1; }
sed 's/mediatek_cpufreq_mcupm.eem=2 /mediatek_cpufreq_mcupm.eem=1 /' $X/frag33 > $X/fragmut2
fragchk $X/fragmut2 && { echo "FAIL: control: the fragment check passes with eem=1"; exit 1; }
echo "  control: the same fragment check on a copy with =m fails, and on a copy with eem=1 fails"
PD=$P/kernel/rp4pro-boot/patches-run23/33
test "$(ls $PD/*.patch | wc -l)" = 5 || { echo "FAIL: $PD does not hold 5 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B31..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
cmp -s $P/kernel/rp4pro-boot/rp4pro-dpxbar.c $EM/drv.c || { echo "FAIL: kernel/rp4pro-boot/rp4pro-dpxbar.c is not the committed driver"; exit 1; }
echo "exported series $PD = the 5 commits (patch-id); repo copy kernel/rp4pro-boot/rp4pro-dpxbar.c = the committed file"
# --- controls: 31 (image), 31b (same-tree baseline), 32dp (image and its build, read only)
test "$(sha256sum $R/boot-rp4pro-31.img | cut -d' ' -f1)" = 050c26a1806695f9909698e6021cee876e55d8a9ac76f5f8ef649dd2b4b5a90b || { echo "FAIL: boot-rp4pro-31.img is not 050c26a1"; exit 1; }
test "$(sha256sum $R/boot-rp4pro-32dp.img | cut -d' ' -f1)" = 457439228a6ff75c5265b591282d19e53d219933757e50a3024520db16b65af2 || { echo "FAIL: boot-rp4pro-32dp.img is not 45743922"; exit 1; }
(cd $R && sha256sum -c --quiet ctl-31b.sha256) || { echo "FAIL: ctl-31b.sha256"; exit 1; }
(cd $R/ctl-31b-builtin && sha256sum -c --quiet ../ctl-31b-builtin.sha256) || { echo "FAIL: ctl-31b-builtin"; exit 1; }
(cd $R/ctl-31b-ko && sha256sum -c --quiet ../ctl-31b-ko.sha256) || { echo "FAIL: ctl-31b-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-31.txt).tar.gz.sha256 && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-32dp.txt).tar.gz.sha256) || { echo "FAIL: 31 / 32dp tarball"; exit 1; }
OC=$R/obj-31; O32=$R/obj-32dp
test "$(cat $OC/include/config/kernel.release)" = "$(cat $R/rel-31.txt)" && gzip -dc $R/Image-31.gz | cmp -s - $OC/arch/arm64/boot/Image || { echo "FAIL: obj-31 no longer holds image 31 (read-only reference)"; exit 1; }
test "$(cat $O32/include/config/kernel.release)" = "$(cat $R/rel-32dp.txt)" && gzip -dc $R/Image-32dp.gz | cmp -s - $O32/arch/arm64/boot/Image || { echo "FAIL: obj-32dp no longer holds image 32dp (read-only reference)"; exit 1; }
cmp $R/ctl-31b-board.dtb $OC/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb && cmp $R/ctl-31b-modules.builtin.modinfo $OC/modules.builtin.modinfo \
	&& test "$(grep -v INITRAMFS_SOURCE $R/ctl-31b.config)" = "$(grep -v INITRAMFS_SOURCE $OC/.config)" \
	&& cmp -s $R/ctl-31b-vmlinux.a.list <(cd $OC && ar t vmlinux.a) || { echo "FAIL: 31b baseline dtb / builtin modinfo / config / member list differ from image 31's (obj-31)"; exit 1; }
cmp -s $R/ctl-31b-board.dtb $R/ctl-30d-board.dtb || { echo "FAIL: 31's board dtb is not 30's (ctl-30d)"; exit 1; }
echo "controls: boot-rp4pro-31.img 050c26a1, boot-rp4pro-32dp.img 45743922, ctl-31b.sha256, ctl-31b-builtin.sha256 ($(wc -l < $R/ctl-31b-builtin.sha256) files), ctl-31b-ko.sha256 ($(wc -l < $R/ctl-31b-ko.sha256) modules), 31's and 32dp's tarballs verify; 31b = 31 (obj-31, read only) in release, board dtb, builtin modinfo, .config (cpio path aside) and member list; obj-32dp = image 32dp (release, Image); 31's board dtb = 30's (ctl-30d, 32dp's base)"
# --- configuration: 31b's + TYPEC_MUX_RP4PRO_DPXBAR=y; cmdline marker (eem=2 kept); cpio path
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
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot31 ', 'rp4pro=firstboot33 ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot33 ') != 1 or b['CONFIG_CMDLINE'].count('mediatek_cpufreq_mcupm.eem=2 ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-31.cpio"', '/initramfs-33.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-31 -> -33.cpio')
for k in ('CONFIG_TYPEC_DP_ALTMODE=m', 'CONFIG_TYPEC_MT6360=m', 'CONFIG_CHARGER_MT6360=m', 'CONFIG_TYPEC_TCPM=y', 'CONFIG_TYPEC_TCPCI=y', 'CONFIG_TYPEC=y',
          'CONFIG_I2C_MT65XX=y', 'CONFIG_CHARGER_RP4PRO_SGM41513=y', 'CONFIG_SENSORS_PWM_FAN=y', 'CONFIG_COMMON_CLK_MT6893_IMP_IIC_WRAP=y'):
    if b.get(k.split('=')[0]) != k:
        sys.exit('FAIL: config: %s is %r' % (k, b.get(k.split('=')[0])))
print('.config = %s (%d symbols) + CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y, except CONFIG_CMDLINE (marker firstboot31 -> firstboot33; eem=2 kept) and INITRAMFS_SOURCE; TYPEC_DP_ALTMODE =m, MT6360 TCPC / charger =m, TYPEC / TCPM / TCPCI / I2C_MT65XX / SGM41513 guard / IIC_WRAP clocks =y as 31' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg32.py $R/ctl-31b.config $O/.config || exit 1
python3 -I $X/cfg32.py $R/ctl-30s.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 30s's config"; exit 1; }
echo "  control: the same config check against ctl-30s.config (image 30, no eem) fails ($(cut -c1-100 $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot33 /rp4pro=firstboot31 /')" = "$(gzip -dc $R/Image-31.gz | strings | grep 'rp4pro=firstboot31 ' | head -1)" \
	&& echo "Image cmdline = image 31's (from Image-31.gz, eem=2) with only the marker changed" || { echo "FAIL: cmdline differs from 31's beyond the marker"; exit 1; }
mkdir $X/cpio30 && (cd $X/cpio30 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-31.cpio)
DC=$(diff -rq $X/cpio30 $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio30/init and $X/cpio/init differ;" && test "$(diff $X/cpio30/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio30/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(31|33)' \
	&& echo "embedded cpio = image 31's except /init's two VARIANT lines (31 -> 33)" || { echo "FAIL: cpio differs from 31's: $DC"; exit 1; }
# --- device tree: 31b's + exactly the new nodes / i2c6 properties (structured compare)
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
        if n == 'phandle' or x == y or (p == CON and n == 'source-pdos'):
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
for k in ('sink-pdos', 'op-sink-microwatt', 'data-role', 'power-role', 'try-power-role'):
    if na.get(CON, {}).get(k) != nb.get(CON, {}).get(k):
        fail('connector %s changed' % k)
# the PR_Swap fix: the one source PDO keeps 5 V 1 A and USB comm and gains dual-role power (bit 29) and dual-role data (bit 25);
# its flag bits 29:24 equal stock's: UP01 pd_core_power_flags_init() ORs DR_POWER -> bit 29, DR_DATA -> 25, EXT_POWER -> 27,
# USB_COMM -> 26 (and USB_SUSPEND -> 28) into source PDO 0; stock's log "dpm_caps = 0x0000e18b" (both stock DP captures; live.dts
# dpm_caps node: local_dr_power, local_dr_data, local_usb_comm, no local_ext_power / local_usb_suspend)
dpm = 0xe18b
stock_flags = (dpm & 1) << 29 | (dpm >> 1 & 1) << 25 | (dpm >> 2 & 1) << 27 | (dpm >> 3 & 1) << 26 | (dpm >> 4 & 1) << 28
so_, sn_ = cells(na.get(CON, {}).get('source-pdos', b'')), cells(nb.get(CON, {}).get('source-pdos', b''))
if so_ != [0x04019064] or sn_ != [0x26019064] or (sn_[0] & 0x3f000000) != stock_flags or stock_flags != 0x26000000 or (sn_[0] >> 30) != 0 or sn_[0] & 0xfffff != 0x19064:
    fail('connector source-pdos %r -> %r (expected [0x04019064] -> [0x26019064]: fixed 5 V 1 A, flags = stock\'s %#x)' % (so_ and [hex(x) for x in so_], sn_ and [hex(x) for x in sn_], stock_flags))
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
print('dtb: %d nodes -> %d; added exactly the 10 nodes (connector altmodes/displayport svid 0xff01 vdo 0x1c46; connector ports/port@1/endpoint <-> typec-mux@50/port/endpoint; /pinctrl i2c6-pins GPIO200/201 f1 1000 uA; i2c6@11F01000/typec-mux@50 retroid,rp4pro-dpxbar reg 0x50 enable <&pio 112 0> power <&pio 113 0> orientation-switch mode-switch); i2c6: status okay, clock-frequency 400 kHz, clocks imp_iic_wrap_n 1 / infracfg_ao 73 (APDMA) / infracfg_ao 63 (I2C6), names main/dma/arb, pinctrl i2c6-pins, typec-mux@50 the only child; connector source PDO 0x04019064 -> 0x26019064 (5 V 1 A, + dual-role power + dual-role data, flag bits = the stock dpm_caps 0xe18b ones: DRP | USB comm | DRD), sink PDOs / op-sink / roles / try-power-role unchanged; every other node and property equal (%d property values differ only by renumbered phandles to the same node path); no new pinmux of GPIO110..113 (old chopin pin states unchanged and unused), the only new <&pio 110..113> users = typec-mux@50 enable 112 / power 113' % (len(na), len(nb), renum))
PYDT32
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $B $X/dtlib.py || exit 1
$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-31b-board.dtb > $X/d30.dts; $O/scripts/dtc/dtc -q -I dtb -O dts $B > $X/d32.dts
diff -u $X/d30.dts $X/d32.dts > $R/dt33-raw.diff || true
echo "dtb: raw dtc -O dts diff out-rp4pro/dt33-raw.diff ($(grep -c '^[-+][^-+]' $R/dt33-raw.diff) lines)"
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $R/ctl-31b-board.dtb $X/dtlib.py > $X/dtc1.txt 2>&1 && { echo "FAIL: control: the dt check passes on 31b's dtb against itself"; exit 1; }
echo "  control: the same dt check with 31b's dtb as the new one fails ($(head -1 $X/dtc1.txt | cut -c1-100))"
awk '$0 == "\tcat > $X/dtmut.py <<\047PYMD\047" {f=1; next} f && $0 == "PYMD" {exit} f' $0 > $X/dtmut.py
grep -q '^d\[hit + off\] = val$' $X/dtmut.py || { echo "FAIL: dtmut.py source not found"; exit 1; }
python3 -I $X/dtmut.py $B $X/mut1.dtb i2c6@11F01000/typec-mux@50 reg 3 0x56 || { echo "FAIL: mutation 1"; exit 1; }
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $X/mut1.dtb $X/dtlib.py > $X/dtc2.txt 2>&1 && { echo "FAIL: control: the dt check passes with reg 0x56"; exit 1; }
echo "  control: the same dt check on a copy of 33's dtb with reg 0x50 -> 0x56 fails ($(head -1 $X/dtc2.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut2.dtb i2c6@11F01000/typec-mux@50 enable-gpios 7 0x6e || { echo "FAIL: mutation 2"; exit 1; }
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $X/mut2.dtb $X/dtlib.py > $X/dtc3.txt 2>&1 && { echo "FAIL: control: the dt check passes with the enable GPIO on 110"; exit 1; }
echo "  control: the same dt check on a copy with enable-gpios 112 -> 110 fails ($(head -1 $X/dtc3.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut3.dtb i2c5@11F00000/pmic@34/tcpc/connector/altmodes/displayport vdo 3 0x45 || { echo "FAIL: mutation 3"; exit 1; }
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $X/mut3.dtb $X/dtlib.py > $X/dtc4.txt 2>&1 && { echo "FAIL: control: the dt check passes with vdo 0x1c45"; exit 1; }
echo "  control: the same dt check on a copy with vdo 0x1c46 -> 0x1c45 fails ($(head -1 $X/dtc4.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut4.dtb i2c5@11F00000/pmic@34/tcpc/connector source-pdos 0 0x2e || { echo "FAIL: mutation 4"; exit 1; }
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $X/mut4.dtb $X/dtlib.py > $X/dtc5.txt 2>&1 && { echo "FAIL: control: the dt check passes with EXTPOWER in the source PDO"; exit 1; }
echo "  control: the same dt check on a copy with the source PDO 0x26019064 -> 0x2e019064 (+ externally powered) fails ($(head -1 $X/dtc5.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut5.dtb i2c5@11F00000/pmic@34/tcpc/connector sink-pdos 0 0x24 || { echo "FAIL: mutation 5"; exit 1; }
python3 -I $X/dt32.py $R/ctl-31b-board.dtb $X/mut5.dtb $X/dtlib.py > $X/dtc6.txt 2>&1 && { echo "FAIL: control: the dt check passes with a changed sink PDO"; exit 1; }
echo "  control: the same dt check on a copy with the sink PDO's flag byte 0x04 -> 0x24 (+ dual-role power) fails ($(head -1 $X/dtc6.txt | cut -c1-100))"
# --- device tree vs image 32dp's own dtb (obj-32dp, read only): every node and property equal except the connector source-pdos
cat > $X/dt3233.py <<'PYD3'
import struct, sys
exec(open(sys.argv[3]).read())
A, B = parse(sys.argv[1]), parse(sys.argv[2])
CON = '/i2c5@11F00000/pmic@34/tcpc/connector'
d = []
if (A['rsv'], A['cpu'], A['ver']) != (B['rsv'], B['cpu'], B['ver']) or list(A['nodes']) != list(B['nodes']):
    d.append('header / node list')
for p in A['nodes']:
    if p not in B['nodes']:
        continue
    if list(A['nodes'][p]) != list(B['nodes'][p]):
        d.append('%s property names' % p)
    for n in A['nodes'][p]:
        if A['nodes'][p][n] != B['nodes'][p].get(n):
            d.append('%s %s' % (p, n))
if d != [CON + ' source-pdos'] or cells(A['nodes'][CON]['source-pdos']) != [0x04019064] or cells(B['nodes'][CON]['source-pdos']) != [0x26019064]:
    sys.exit('FAIL: dt vs 32dp: differences %r' % d[:5])
print('dtb vs image 32dp\'s (obj-32dp, read only): %d nodes, every node and property identical (phandles included) except %s source-pdos 0x04019064 -> 0x26019064' % (len(A['nodes']), CON))
PYD3
B32=$O32/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
python3 -I $X/dt3233.py $B32 $B $X/dtlib.py || exit 1
NB=$(cmp -l $B32 $B | wc -l); test "$(stat -c %s $B32)" = "$(stat -c %s $B)" && test "$NB" -ge 1 && test "$NB" -le 2 \
	&& echo "dtb vs 32dp's: same size, $NB byte(s) differ (the source PDO's flag byte 0x04 -> 0x26)" || { echo "FAIL: dtb vs 32dp's: $NB bytes differ"; exit 1; }
python3 -I $X/dt3233.py $B32 $X/mut2.dtb $X/dtlib.py > $X/dtc7.txt 2>&1 && { echo "FAIL: control: the 32dp dt compare passes with the enable GPIO on 110"; exit 1; }
echo "  control: the same compare on the copy with enable-gpios 112 -> 110 fails ($(cut -c1-90 $X/dtc7.txt))"
# --- built-in objects: 31b's members + the new object; every member byte-identical except chopin-dtb.o (= the new dtb),
# .vmlinux.export.o (the new driver's of: alias) and the release / marker / payload ones, each explained (objs29.py adapted)
(cd $O && ar t vmlinux.a) > $X/members.txt
test "$(grep -v -x -F $NEWO $X/members.txt)" = "$(cat $R/ctl-31b-vmlinux.a.list)" && test "$(grep -c -x -F $NEWO $X/members.txt)" = 1 \
	|| { echo "FAIL: vmlinux.a members are not 31b's + $NEWO: $(diff $R/ctl-31b-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
cmp -s $R/ctl-31b-vmlinux.a.list $X/members.txt && { echo "FAIL: control: 31b's list equals 33's"; exit 1; }
echo "vmlinux.a: $(wc -l < $X/members.txt) members = 31b's $(wc -l < $R/ctl-31b-vmlinux.a.list) + $NEWO"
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
OARGS="$R/ctl-31b.config $O/.config $R/initramfs-31.cpio $R/initramfs-33.cpio $(cat rel-31b.txt) $REL 31 33"
python3 -I $X/objs32.py $R/ctl-31b-builtin $O $X/members.txt $R/ctl-31b-board.dtb $B $OARGS > $X/objs32.txt || { cat $X/objs32.txt; exit 1; }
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
python3 -I $X/objs32.py $R/ctl-31b-builtin $X/ob2 $X/members.txt $R/ctl-31b-board.dtb $B $OARGS > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs32.py $R/ctl-31b-builtin $O $X/members.txt $R/ctl-31b-board.dtb $R/ctl-31b-board.dtb $OARGS > $X/objdtb.txt 2>&1 && { echo "FAIL: control: the member test passes with 31b's dtb given as 32dp's"; exit 1; }
grep -q '^FAIL: objects: chopin-dtb.o payload is not the dtb' $X/objdtb.txt && echo "  control: the same member test with 31b's dtb named as 33's fails ($(tail -1 $X/objdtb.txt))" \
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
python3 -I $X/objs32.py $R/ctl-31b-builtin $X/ob3 $X/members.txt $R/ctl-31b-board.dtb $B $OARGS > $X/objexp.txt 2>&1 && { echo "FAIL: control: the member test passes with a flipped byte in .vmlinux.export.o"; exit 1; }
echo "  control: the same member test with one __ksymtab_strings byte flipped in a copy of .vmlinux.export.o fails ($(tail -1 $X/objexp.txt | cut -c1-110))"
for f in drivers/i2c/busses/i2c-mt65xx.o drivers/i2c/i2c-core-base.o drivers/i2c/i2c-core-of.o drivers/i2c/i2c-core-smbus.o drivers/i2c/i2c-dev.o \
	drivers/usb/typec/class.o drivers/usb/typec/mux.o drivers/usb/typec/bus.o drivers/usb/typec/tcpm/tcpm.o drivers/usb/typec/tcpm/tcpci.o \
	drivers/usb/mtu3/mtu3_dr.o drivers/usb/mtu3/mtu3_core.o drivers/usb/roles/class.o drivers/gpio/gpiolib.o drivers/gpio/gpiolib-of.o \
	drivers/pinctrl/mediatek/pinctrl-paris.o drivers/pinctrl/mediatek/pinctrl-mt6893.o drivers/clk/mediatek/clk-mt6893-imp_iic_wrap.o \
	drivers/power/supply/rp4pro-sgm41513.o drivers/power/supply/power_supply_core.o drivers/hwmon/pwm-fan.o drivers/soc/mediatek/mtk-mcupm-lp.o \
	drivers/cpuidle/cpuidle-psci.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o \
	drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o drivers/cpufreq/mediatek-cpufreq-mcupm-eem.o \
	drivers/soc/mediatek/mtk-svs.o drivers/thermal/mediatek/lvts_thermal.o drivers/thermal/thermal_core.o drivers/iio/adc/mt6577_auxadc.o drivers/hwmon/ntc_thermistor.o \
	drivers/base/core.o drivers/of/property.o; do
	test -e $R/ctl-31b-builtin/$f || { echo "FAIL: $f not a 31b member"; exit 1; }
	cmp -s $O/$f $R/ctl-31b-builtin/$f || { echo "FAIL: $f differs from 31b's"; exit 1; }
done
echo "unchanged and byte-identical to 31b's: i2c-mt65xx.o, i2c-core-base/of/smbus.o, i2c-dev.o, typec class.o / mux.o / bus.o, tcpm.o, tcpci.o, mtu3_dr.o, mtu3_core.o, roles/class.o, gpiolib.o, gpiolib-of.o, pinctrl-paris.o, pinctrl-mt6893.o, clk-mt6893-imp_iic_wrap.o, rp4pro-sgm41513.o, power_supply_core.o, pwm-fan.o, mtk-mcupm-lp.o, cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o, mtk_drm_crtc.o, mtk_dsi.o, mediatek-cpufreq-mcupm.o + mediatek-cpufreq-mcupm-eem.o (31's SVS/EEM apply), mtk-svs.o, lvts_thermal.o, thermal_core.o, mt6577_auxadc.o, ntc_thermistor.o, base/core.o (fw_devlink), of/property.o"
# --- FP/SIMD: 0 in the new object and in both changed modules, every changed object with code = 31b's count; simdscan.py; positive controls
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
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-31b-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 31b's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 31b's $b (encodings)"
done
b=$(simd_count $R/ctl-31b-builtin/drivers/hwmon/pwm-fan.o)
test "$NCT" = "$b" && { echo "FAIL: control: the equality test passes for aes-neonbs-core.o vs pwm-fan.o"; exit 1; }
echo "  control: the same equality test on aes-neonbs-core.o ($NCT) vs 31b's pwm-fan.o ($b) fails; positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed / new object: $BAD"; exit 1; }
# --- vmlinux symbols: 31b's + names defined in the new object (linker veneers aside); control: an empty new-object list fails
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
print('vmlinux symbol names = 31b\'s + %d defined in rp4pro-dpxbar.o (linker veneers / __UNIQUE_ID aside: %d gone, %d new in all)' % (len((b - a) & newobj), len(a - b), len(b - a)))
PYSY
python3 -I $X/sym32.py $R/ctl-31b-vmlinux $O/vmlinux $O/$NEWO || exit 1
python3 -I $X/sym32.py $R/ctl-31b-vmlinux $O/vmlinux - > $X/symc.txt 2>&1 && { echo "FAIL: control: the symbol test passes without the new object's names"; exit 1; }
echo "  control: the same symbol test without the new object's names fails ($(cut -c1-100 $X/symc.txt))"
# --- modules: 31b's tarball + typec_displayport.ko; every module identical to 31b's except .modinfo release and the build-id,
# except tcpci_mt6360.ko (U11, tested above); typec_displayport.ko = the same tree's 31b install of it (built, not shipped, in 31)
R31=$(cat rel-31b.txt)
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$( (cd $X/tp && find . -type f | sed "s#$R31#REL#"; echo ./lib/modules/REL/kernel/drivers/usb/typec/altmodes/typec_displayport.ko) | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list is not 31b's + typec_displayport.ko"; exit 1; }
echo "tarball file list = 31b's + lib/modules/$REL/kernel/drivers/usb/typec/altmodes/typec_displayport.ko"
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
python3 -I $X/mods32.py $X/t $X/tp $REL $R31 tcpci_mt6360.ko,typec_displayport.ko || exit 1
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
python3 -I $X/mods32.py $X/tm $X/tp $REL $R31 tcpci_mt6360.ko,typec_displayport.ko > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
mkdir -p $X/dpn/x $X/dpo/x && cp $DPKO $X/dpn/x/ && cp $R/modfull-31b/lib/modules/$R31/kernel/drivers/usb/typec/altmodes/typec_displayport.ko $X/dpo/x/
python3 -I $X/mods32.py $X/dpn $X/dpo $REL $R31 '' | sed 's/^modules: 1 compared/typec_displayport.ko: = the 31b build'"'"'s installed (stripped) typec_displayport.ko/' || exit 1
cp $KO $X/dpn/x/typec_displayport.ko
python3 -I $X/mods32.py $X/dpn $X/dpo $REL $R31 '' > $X/dpc.txt 2>&1 && { echo "FAIL: control: the typec_displayport compare passes with tcpci_mt6360.ko in its place"; exit 1; }
echo "  control: the same compare with tcpci_mt6360.ko in typec_displayport.ko's place fails ($(cut -c1-80 $X/dpc.txt))"
/sbin/modinfo -F depends $DPKO | grep -q . && { echo "FAIL: typec_displayport.ko depends on $(/sbin/modinfo -F depends $DPKO)"; exit 1; }
echo "typec_displayport.ko: no module dependencies (typec class and DRM built in); alias $(/sbin/modinfo -F alias $DPKO | tr '\n' ' ')"
for f in modules.dep modules.alias modules.symbols modules.softdep; do
	test -e $X/t/lib/modules/$REL/$f || continue
	D=$(diff $X/tp/lib/modules/$R31/$f $X/t/lib/modules/$REL/$f | grep '^[<>]' || true)
	echo "$D" | grep -q '^<' && { echo "FAIL: $f lost lines vs 31b"; exit 1; }
	test -z "$D" || ! echo "$D" | grep -v -i 'typec_displayport\|typec:idFF01\|typec:idff01' | grep -q . || { echo "FAIL: $f gained lines beyond typec_displayport: $D"; exit 1; }
	echo "$f = 31b's + $(echo "$D" | grep -c '^>') line(s) of typec_displayport"
done
cmp -s $X/t/lib/modules/$REL/modules.order $X/tp/lib/modules/$R31/modules.order && echo "modules.order = 31b's" || { echo "FAIL: modules.order differs"; exit 1; }
D=$(diff $X/tp/lib/modules/$R31/modules.builtin $X/t/lib/modules/$REL/modules.builtin | grep '^[<>]' | tr '\n' ' ')
test "$D" = "> kernel/drivers/usb/typec/mux/rp4pro-dpxbar.ko " || { echo "FAIL: modules.builtin vs 31b: $D"; exit 1; }
diff <(tr '\0' '\n' < $R/ctl-31b-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 31b"; exit 1; }
grep '^>' $X/bi.txt | grep -v -E '^> rp4pro_dpxbar\.' && { echo "FAIL: builtin modinfo gained lines of other modules"; exit 1; }
echo "modules.builtin = 31b's + rp4pro-dpxbar; modules.builtin.modinfo = 31b's + $(grep -c '^>' $X/bi.txt) lines, all rp4pro_dpxbar.*"
# --- the 31b baseline against image 31 itself (obj-31, read only): built-in objects equal once the debug info (tree / obj paths)
# is stripped, except the vDSO wrapper and the build timestamp; 33's other modules equal image 31's tarball's
awk '$0 == "cat > $X/base28.py <<\047PYB\047" {f=1; next} f && $0 == "PYB" {exit} f' $R/check28e-objs.sh | sed "s/28s vs 28/31b vs 31/; s/the 28s build/the 31b build/; s/image 28/image 31/g; s/ctl-28-builtin/obj-31/" > $X/base31.py
grep -q "^if sorted(lst) != \['arch/arm64/kernel/vdso-wrap.o', 'init/version-timestamp.o'\]:$" $X/base31.py || { echo "FAIL: base28.py source not found in check28e-objs.sh"; exit 1; }
python3 -I $X/base31.py $R/ctl-31b-builtin $OC $R/ctl-31b-vmlinux.a.list || exit 1
mkdir -p $X/ob4 && for m in $(cat $R/ctl-31b-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob4/$(dirname $m); ln -s $R/ctl-31b-builtin/$m $X/ob4/$m; done
rm $X/ob4/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob4/kernel/sys.o
python3 -I $X/base31.py $X/ob4 $OC $R/ctl-31b-vmlinux.a.list > $X/basec.txt 2>&1 && { echo "FAIL: control: the baseline test passes with a changed kernel/sys.o"; exit 1; }
echo "  control: the same baseline test with a changed kernel/sys.o fails ($(tail -1 $X/basec.txt | head -c 120))"
mkdir $X/t31 && tar xzf $R/mods/rp4pro-mods-$R31.tar.gz -C $X/t31
python3 -I $X/mods32.py $X/t $X/t31 $REL $R31 tcpci_mt6360.ko,typec_displayport.ko | sed "s/the old module/image 31's tarball module/; s/^modules:/modules vs image 31's tarball (mods\/rp4pro-mods-$R31.tar.gz, 8cf32865):/" || exit 1
# --- the 32dp parts against image 32dp's own build (read only): the crossbar object (debug info stripped: the trees differ),
# and EVERY module of the tarball (tcpci_mt6360.ko with U11, typec_displayport.ko included) = 32dp's tarball's
R32=$(cat rel-32dp.txt)
cat > $X/same32.py <<'PYS32'
import subprocess, sys, tempfile, os
def strip(p):
    fd, t = tempfile.mkstemp(suffix='.o'); os.close(fd)
    try:
        subprocess.run(['objcopy', '--strip-debug', p, t], capture_output=True, check=True)
        return open(t, 'rb').read()
    finally:
        os.unlink(t)
a, b = strip(sys.argv[1]), strip(sys.argv[2])
if a != b:
    sys.exit('FAIL: %s differs from %s after strip-debug' % (sys.argv[2], sys.argv[1]))
print('%s = image 32dp\'s (obj-32dp) after strip-debug (%d B)' % (sys.argv[2].split('/')[-1], len(b)))
PYS32
python3 -I $X/same32.py $O32/$NEWO $O/$NEWO || exit 1
python3 -I $X/same32.py $O32/drivers/hwmon/pwm-fan.o $O/$NEWO > $X/samec.txt 2>&1 && { echo "FAIL: control: the strip-debug compare passes with pwm-fan.o"; exit 1; }
echo "  control: the same compare with 32dp's pwm-fan.o in place of its crossbar object fails ($(cut -c1-80 $X/samec.txt))"
mkdir $X/t32 && tar xzf $R/mods/rp4pro-mods-$R32.tar.gz -C $X/t32
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/t32 && find . -type f | sed "s#$R32#REL#" | LC_ALL=C sort)" || { echo "FAIL: tarball file list differs from 32dp's"; exit 1; }
python3 -I $X/mods32.py $X/t $X/t32 $REL $R32 '' | sed "s/^modules:/modules vs image 32dp's tarball (mods\/rp4pro-mods-$R32.tar.gz, ed7642bf; same file list), tcpci_mt6360.ko and typec_displayport.ko included:/" || exit 1
python3 -I $X/mods32.py $X/tm $X/t32 $REL $R32 '' > $X/modmut32.txt 2>&1 && { echo "FAIL: control: the 32dp module compare passes with a flipped panfrost.ko"; exit 1; }
echo "  control: the same 32dp module compare with the flipped panfrost.ko copy fails ($(cut -c1-80 $X/modmut32.txt))"
# --- host tests of both parents rerun on 33's source: 31's apply-ut31 / eem-ut31 (EEM object + driver, unchanged from 31) and the
# crossbar emulation above (xbar-emu, run on the committed rp4pro-dpxbar.c); EEM controls: two one-line mutants must fail
CPD=drivers/cpufreq; FE=$CPD/mediatek-cpufreq-mcupm-eem.c; FD=$CPD/mediatek-cpufreq-mcupm.c
for f in $FE $CPD/mediatek-cpufreq-mcupm-eem.h $FD $CPD/Makefile; do
	git -C $K diff --quiet $B31 HEAD -- $f || { echo "FAIL: $f differs from 31's"; exit 1; }
done
UT=$P/kernel/rp4pro-boot/eem-ut; RAW=$P/research/captures/run28e/raw-boot1.txt
sh $UT/apply-ut31.sh $K/$FE $K/$FD $RAW > $X/aut.txt 2>&1 && tail -1 $X/aut.txt | grep -qx 'APPLY-UT31 PASS' || { cat $X/aut.txt; echo "FAIL: apply-ut31 on 33's source"; exit 1; }
echo "host test apply-ut31.sh on 33's source (28e boot-1 raw codes): $(grep -c -- '-> pass' $X/aut.txt) cases pass, 0 FAIL, $(tail -1 $X/aut.txt)"
sh $UT/eem-ut31.sh $K/$FE $K/$FD > $X/eut.txt 2>&1 && tail -1 $X/eut.txt | grep -qx 'UT PASS' \
	&& echo "host test eem-ut31.sh on 33's source: UT PASS" || { cat $X/eut.txt; echo "FAIL: eem-ut31 on 33's source"; exit 1; }
sed 's/^#define MAX_DROP_STEPS\t\t32/#define MAX_DROP_STEPS\t\t16/' $K/$FE > $X/m-eem.c; cmp -s $X/m-eem.c $K/$FE && { echo "FAIL: EEM mutant changed nothing"; exit 1; }
sh $UT/apply-ut31.sh $X/m-eem.c $K/$FD $RAW > $X/m-eem.txt 2>&1 && { echo "FAIL: control: apply-ut31 passes with MAX_DROP_STEPS 16"; exit 1; }
sed 's/^#define EEM_MAX_DROP_STEPS\t32/#define EEM_MAX_DROP_STEPS\t16/' $K/$FD > $X/m-drv.c; cmp -s $X/m-drv.c $K/$FD && { echo "FAIL: driver mutant changed nothing"; exit 1; }
sh $UT/apply-ut31.sh $K/$FE $X/m-drv.c $RAW > $X/m-drv.txt 2>&1 && { echo "FAIL: control: apply-ut31 passes with EEM_MAX_DROP_STEPS 16"; exit 1; }
echo "  control: apply-ut31 fails with the EEM object's MAX_DROP_STEPS 32 -> 16 and with the driver's EEM_MAX_DROP_STEPS 32 -> 16 (the 100 mV rule of 28a)"
echo "33: image 31 + U11 in tcpci_mt6360.ko + rp4pro-dpxbar (built in) + the usbc DT change of 32dp + the source PDO flags + typec_displayport.ko shipped; every other object, the other modules and the rest of the DT = 31's; the 32dp parts = 32dp's"
