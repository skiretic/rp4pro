# check30-block.sh: the 30 block of check30.sh (sourced inside "if [ $Z30 = 1 ]"; uses V R P K O X REL BI CL TB and simd_count
# from check30.sh).
# 30 = 29i + rp4pro-sgm41513 (the SGM41513 second charger put into a fixed safe state at probe: CHG_CONFIG 0, watchdog off,
# VREG 4.208 V) + DT child charger@1a under &i2c3 + marker firstboot30.  Base = the 29is build (rp4pro-boot29i built in the same
# tree wt-chg and obj dir obj-chg; ctl-29is-*, saved by save-ctl-29is.sh), so objects compare byte for byte.  29is itself is
# compared with image 29i's build (obj-23z, read only).  Every new test below is also run once on something that must fail it.
B29I=rp4pro-boot29i; DD=arch/arm64/boot/dts/mediatek; RDTS=$DD/mt6893-retroid-rp4pro.dts; PS=drivers/power/supply
NEWO=$PS/rp4pro-sgm41513.o; NEWC=$PS/rp4pro-sgm41513.c
S1="power: supply: rp4pro-sgm41513: keep the SGM41513 second charger off (rp4pro local)"
S2="arm64: dts: rp4pro: bind rp4pro-sgm41513 to the SGM41513 at i2c3 0x1a (rp4pro local)"
S3="arm64: configs: rp4pro: marker firstboot30 (29i + SGM41513 second charger kept off)"
for r in 26 26z 27 27z 28 28e 28w 29 29i; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 30 release equals image $r's"; exit 1; }
done
test "$(cat rel-29is.txt)" = "$(cat rel-29i.txt)" || { echo "FAIL: the 29is baseline release is not image 29i's"; exit 1; }
test "$(git -C $K branch --show-current)" = rp4pro-boot30 || { echo "FAIL: $K is not on rp4pro-boot30"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "30 release = HEAD of rp4pro-boot30 ($H), differs from 26..29i's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
# --- branch = 29i + exactly the three named commits, each touching only its files
brchk30() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 3 || { echo "HEAD is $b + $n commits, not + 3"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~3 HEAD~2 | LC_ALL=C sort | tr '\n' ' ')" = "$PS/Kconfig $PS/Makefile $NEWC " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~3 HEAD~2 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1)" = $RDTS || { echo "commit 2 is not rp4pro.dts alone"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_30.config || { echo "commit 3 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~2)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S2" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S3" || { echo "commit subjects differ"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~2) (driver: Kconfig, Makefile, rp4pro-sgm41513.c) + $(git -C $K rev-parse --short=9 HEAD~1) (rp4pro.dts) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_30.config)"
}
BR=$(brchk30 $B29I) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B29I HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk30 rp4pro-boot29) && { echo "FAIL: control: the branch check passes with base rp4pro-boot29"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot29 fails ($BR)"
# --- Kconfig / Makefile: added lines only
MD=$(git -C $K diff -U0 $B29I HEAD -- $PS/Makefile | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$MD" = "+obj-\$(CONFIG_CHARGER_RP4PRO_SGM41513)	+= rp4pro-sgm41513.o" && echo "Makefile: one added line ($MD), nothing removed" || { echo "FAIL: Makefile diff: $MD"; exit 1; }
KD=$(git -C $K diff -U0 $B29I HEAD -- $PS/Kconfig | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
echo "$KD" | grep -q '^-' && { echo "FAIL: Kconfig removes lines"; exit 1; }
echo "$KD" | grep -q '^+config CHARGER_RP4PRO_SGM41513$' && echo "$KD" | grep -q '^+	depends on I2C && OF$' && test "$(echo "$KD" | grep -c '^+config ')" = 1 \
	&& echo "Kconfig: $(echo "$KD" | wc -l) added lines (one new symbol CHARGER_RP4PRO_SGM41513, depends on I2C && OF), nothing removed" || { echo "FAIL: Kconfig diff: $KD"; exit 1; }
# --- the driver, behaviour: compiled against an emulated SGM41513 register file (userspace stubs); 9 scenarios with the exact
# write sequence and final registers expected; controls: three one-line mutants of the driver must each fail.
EM=$X/emu; mkdir -p $EM/linux
cp $P/kernel/rp4pro-boot/sgm-emu/emu.c $P/kernel/rp4pro-boot/sgm-emu/expect.txt $EM/
cp $P/kernel/rp4pro-boot/sgm-emu/stub.h $EM/linux/bitfield.h
for h in i2c kernel mod_devicetable module; do echo '#include "bitfield.h"' > $EM/linux/$h.h; done
git -C $K show HEAD:$NEWC > $EM/drv.c
emu() { gcc -std=gnu11 -Wall -Werror -I$EM -DDRV="\"$1\"" $EM/emu.c -o $EM/emu.bin && $EM/emu.bin > $EM/got.txt && cmp -s $EM/expect.txt $EM/got.txt; }
emu $EM/drv.c || { diff $EM/expect.txt $EM/got.txt; echo "FAIL: emulation of the driver"; exit 1; }
echo "driver emulation (gcc, the committed rp4pro-sgm41513.c against an emulated register file): 9 of 9 scenarios exact:"
sed 's/^/  /' $EM/got.txt
echo "  (stock state -> REG01 0x9b->0x8b, REG04 0x88->0x58; owner's hand state -> REG04 only; power-on defaults -> REG05 watchdog off FIRST, then CHG_CONFIG 0; other PN / NACK -> no write, -ENODEV; write errors / a chip that ignores writes -> -EIO after 3 tries, crit; REG09 / REG0E never read; OTG bit and REG04 low bits kept)"
mi=0
for m in 's/^#define SGM_CHG_CONFIG\t\tBIT(4)$/#define SGM_CHG_CONFIG\t\tBIT(5)/' 's/^#define SGM_VREG_CODE_4208MV\t11\t/#define SGM_VREG_CODE_4208MV\t15\t/' \
	's/^\tret = sgm_update(c, SGM_REG05, SGM_WATCHDOG_MASK, 0);$/\tret = 0;/' 's/^static const u8 sgm_log_regs\[\] = { 0x00,/static const u8 sgm_log_regs[] = { 0x09, 0x00,/'; do
	mi=$((mi + 1)); sed "$m" $EM/drv.c > $EM/mut$mi.c
	cmp -s $EM/drv.c $EM/mut$mi.c && { echo "FAIL: emulation mutant $mi changed nothing"; exit 1; }
	emu $EM/mut$mi.c && { echo "FAIL: control: the emulation passes with mutant $mi ($m)"; exit 1; }
	echo "  control: mutant $mi fails ($(echo "$m" | cut -c1-90))"
done
# --- the driver, linkage: undefined symbols of the object = i2c SMBus byte access, dev_info / dev_crit, scnprintf, driver
# (un)registration, stack protector; nothing for GPIO, IRQ, regulator, power_supply, regmap or delays.  Control: the same test
# on sgm41542-like needs (a copy of the list + gpiod_get) fails.
nm -u $O/$NEWO | awk '{print $2}' | LC_ALL=C sort > $X/und.txt
cat > $X/undok.py <<'PYU'
import sys
ok = {'i2c_smbus_read_byte_data', 'i2c_smbus_write_byte_data', '_dev_info', '_dev_crit', 'scnprintf', 'i2c_register_driver',
      'i2c_del_driver', '__stack_chk_fail', '__stack_chk_guard', '__fentry__', '_mcount', '__this_module', '__sanitizer_cov_trace_pc', 'memset'}
u = open(sys.argv[1]).read().split()
bad = [x for x in u if x not in ok]
if bad or 'i2c_smbus_write_byte_data' not in u or 'i2c_smbus_read_byte_data' not in u:
    sys.exit('FAIL: driver object: undefined symbols outside the whitelist: %r' % bad)
print('driver object: undefined symbols %s (whitelist: SMBus byte access, dev_info / dev_crit, scnprintf, driver registration, memset of the zero-initialised log buffer); no GPIO, IRQ, regulator, power_supply, regmap call' % ' '.join(u))
PYU
python3 -I $X/undok.py $X/und.txt || exit 1
(cat $X/und.txt; echo gpiod_get) > $X/undmut.txt
python3 -I $X/undok.py $X/undmut.txt > $X/undc.txt 2>&1 && { echo "FAIL: control: the symbol whitelist passes with gpiod_get"; exit 1; }
echo "  control: the same test with gpiod_get added fails ($(cut -c1-90 $X/undc.txt))"
for s in 'rp4pro-sgm41513: charging off (CHG_CONFIG 0), watchdog off, VREG 4208 mV' 'retroid,rp4pro-sgm41513' 'is not an SGM41513: left untouched'; do
	strings -a $O/$NEWO | grep -q -F "$s" && strings -a $O/vmlinux | grep -q -F "$s" || { echo "FAIL: string '$s' not in the object and vmlinux"; exit 1; }
	strings -a $R/ctl-29is-vmlinux | grep -q -F "$s" && { echo "FAIL: control: '$s' already in 29is's vmlinux"; exit 1; }
done
echo "driver strings (log line, compatible, unknown-part message) in the object and in vmlinux; absent from 29is's vmlinux"
# --- the DT source change: comment lines changed + the child node added; no gpio / interrupt / 127 / 5 in the added code
cat > $X/dts30.py <<'PYS'
import re, sys
# dts30.py <unified diff -U0 of rp4pro.dts>: removed lines must all be comment lines; added non-comment lines must be exactly
# the charger@1a child node (and one blank line).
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
want = ['charger@1a {', 'compatible = "retroid,rp4pro-sgm41513";', 'reg = <0x1a>;', '};']
if code != want:
    sys.exit('FAIL: dts: added code lines %r, expected %r' % (code, want))
if any(re.search(r'gpio|interrupt|\b127\b|<&pio', x) for x in add if not com(x)):
    sys.exit('FAIL: dts: added code mentions gpio / interrupt / pio')
print('rp4pro.dts: %d comment lines replaced by %d; added code = exactly the charger@1a node (compatible "retroid,rp4pro-sgm41513", reg <0x1a>), no gpios / interrupts' % (len(rm), len([x for x in add if com(x)])))
PYS
git -C $K diff -U0 HEAD~2 HEAD~1 -- $RDTS > $X/dts30.diff
python3 -I $X/dts30.py $X/dts30.diff || exit 1
sed 's/^+		reg = <0x1a>;$/+		reg = <0x1a>;\n+		interrupts-extended = <\&pio 5 IRQ_TYPE_EDGE_FALLING>;/' $X/dts30.diff > $X/dts30m.diff
cmp -s $X/dts30.diff $X/dts30m.diff && { echo "FAIL: dts mutation changed nothing"; exit 1; }
python3 -I $X/dts30.py $X/dts30m.diff > $X/dtsc.txt 2>&1 && { echo "FAIL: control: the dts test passes with an interrupt line added"; exit 1; }
echo "  control: the same dts test with an interrupts-extended <&pio 5> line added fails ($(cut -c1-90 $X/dtsc.txt))"
# --- fragment: 29i's CONFIG lines with the marker firstboot30 + the new symbol, nothing else
fragchk() {
	test "$( (git -C $K show $B29I:arch/arm64/configs/rp4pro_29i.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot29i /rp4pro=firstboot30 /'; echo CONFIG_CHARGER_RP4PRO_SGM41513=y) )" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_30.config > $X/frag30
fragchk $X/frag30 && echo "rp4pro_30.config: rp4pro_29i.config's CONFIG lines with the marker firstboot30 + CONFIG_CHARGER_RP4PRO_SGM41513=y, nothing else" || { echo "FAIL: rp4pro_30.config"; exit 1; }
sed 's/^CONFIG_CHARGER_RP4PRO_SGM41513=y$/CONFIG_CHARGER_RP4PRO_SGM41513=m/' $X/frag30 > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with =m"; exit 1; }
echo "  control: the same fragment check on a copy with =m fails"
PD=$P/kernel/rp4pro-boot/patches-run23/30
test "$(ls $PD/*.patch | wc -l)" = 3 || { echo "FAIL: $PD does not hold 3 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B29I..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
cmp -s $P/kernel/rp4pro-boot/rp4pro-sgm41513.c $EM/drv.c || { echo "FAIL: kernel/rp4pro-boot/rp4pro-sgm41513.c is not the committed driver"; exit 1; }
echo "exported series $PD = the 3 commits (patch-id); repo copy kernel/rp4pro-boot/rp4pro-sgm41513.c = the committed file"
# --- controls: 29i (image) and 29is (same-tree baseline)
test "$(sha256sum $R/boot-rp4pro-29i.img | cut -d' ' -f1)" = 02a728dcfafa9011b902323558d3c29e9adc2748e3e83a71b71482ccce82a17b || { echo "FAIL: boot-rp4pro-29i.img is not 02a728dc"; exit 1; }
(cd $R && sha256sum -c --quiet ctl-29is.sha256) || { echo "FAIL: ctl-29is.sha256"; exit 1; }
(cd $R/ctl-29is-builtin && sha256sum -c --quiet ../ctl-29is-builtin.sha256) || { echo "FAIL: ctl-29is-builtin"; exit 1; }
(cd $R/ctl-29is-ko && sha256sum -c --quiet ../ctl-29is-ko.sha256) || { echo "FAIL: ctl-29is-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-29i.txt).tar.gz.sha256) || { echo "FAIL: 29i tarball"; exit 1; }
O23=$R/obj-23z
test "$(cat $O23/include/config/kernel.release)" = "$(cat $R/rel-29i.txt)" && gzip -dc $R/Image-29i.gz | cmp -s - $O23/arch/arm64/boot/Image || { echo "FAIL: obj-23z no longer holds image 29i (read-only reference)"; exit 1; }
cmp $R/ctl-29is-board.dtb $O23/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb && cmp $R/ctl-29is-modules.builtin.modinfo $O23/modules.builtin.modinfo \
	&& test "$(grep -v INITRAMFS_SOURCE $R/ctl-29is.config)" = "$(grep -v INITRAMFS_SOURCE $O23/.config)" \
	&& cmp -s $R/ctl-29is-vmlinux.a.list <(cd $O23 && ar t vmlinux.a) || { echo "FAIL: 29is baseline dtb / builtin modinfo / config / member list differ from image 29i's (obj-23z)"; exit 1; }
echo "controls: boot-rp4pro-29i.img 02a728dc, ctl-29is.sha256, ctl-29is-builtin.sha256 ($(wc -l < $R/ctl-29is-builtin.sha256) files), ctl-29is-ko.sha256 ($(wc -l < $R/ctl-29is-ko.sha256) modules), 29i's tarball verify; 29is = 29i (obj-23z, read only) in release, board dtb, builtin modinfo, .config (cpio path aside) and member list"
# --- configuration: 29is's + CHARGER_RP4PRO_SGM41513=y; cmdline marker; cpio path
cat > $X/cfg30.py <<'PYC'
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
if gone or new != ['CONFIG_CHARGER_RP4PRO_SGM41513'] or b['CONFIG_CHARGER_RP4PRO_SGM41513'] != 'CONFIG_CHARGER_RP4PRO_SGM41513=y' or chg != ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot29i ', 'rp4pro=firstboot30 ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot30 ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-29i.cpio"', '/initramfs-30.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-29i -> -30.cpio')
for k in ('CONFIG_CHARGER_SGM41542', 'CONFIG_CHARGER_BQ256XX', 'CONFIG_CHARGER_BQ24190', 'CONFIG_CHARGER_BQ2515X'):
    if b.get(k, '# %s is not set' % k) != '# %s is not set' % k:
        sys.exit('FAIL: config: %s is %r' % (k, b[k]))
for k in ('CONFIG_CHARGER_MT6360=m', 'CONFIG_TYPEC_MT6360=m', 'CONFIG_TYPEC_TCPM=y', 'CONFIG_I2C_MT65XX=y', 'CONFIG_SENSORS_PWM_FAN=y', 'CONFIG_SENSORS_NTC_THERMISTOR=y'):
    if b.get(k.split('=')[0]) != k:
        sys.exit('FAIL: config: %s is %r' % (k, b.get(k.split('=')[0])))
print('.config = %s (%d symbols) + CONFIG_CHARGER_RP4PRO_SGM41513=y, except CONFIG_CMDLINE (marker firstboot29i -> firstboot30) and INITRAMFS_SOURCE; no other charger driver; MT6360 charger / TCPC =m, TCPM, I2C_MT65XX, pwm-fan, NTC as 29i' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg30.py $R/ctl-29is.config $O/.config || exit 1
python3 -I $X/cfg30.py $R/ctl-29.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 29's config"; exit 1; }
echo "  control: the same config check against ctl-29.config fails ($(cut -c1-100 $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot30 /rp4pro=firstboot29i /')" = "$(gzip -dc $R/Image-29i.gz | strings | grep 'rp4pro=firstboot29i ' | head -1)" \
	&& echo "Image cmdline = image 29i's (from Image-29i.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 29i's beyond the marker"; exit 1; }
mkdir $X/cpio29i && (cd $X/cpio29i && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-29i.cpio)
DC=$(diff -rq $X/cpio29i $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio29i/init and $X/cpio/init differ;" && test "$(diff $X/cpio29i/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio29i/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(29i|30)' \
	&& echo "embedded cpio = image 29i's except /init's two VARIANT lines (29i -> 30)" || { echo "FAIL: cpio differs from 29i's: $DC"; exit 1; }
# --- device tree: 29is's + exactly /i2c3@11CB0000/charger@1a (structured compare)
B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
awk '$0 == "\tcat > $X/dt29i.py <<\047PYDT\047" {f=1; next} f && $0 == "PYDT" {exit} f' $0 | awk '/^def parse/,/^def strs/' | sed '/^def strs/,$d' > $X/dtlib.py
grep -q '^def parse(p):$' $X/dtlib.py && grep -q '^def cells(b):$' $X/dtlib.py || { echo "FAIL: dt parser source not found in this script"; exit 1; }
cat > $X/dt30.py <<'PYDT30'
import struct, sys
exec(open(sys.argv[3]).read())
# dt30.py <old dtb> <new dtb> <dtlib.py>: every node and property equal (phandle cells may differ only when both point to the
# same path) except ONE added node /i2c3@11CB0000/charger@1a with exactly compatible "retroid,rp4pro-sgm41513" and reg <0x1a>.
# Whole-tree invariants: no pinmux of GPIO5 / GPIO127, no <&pio 5|127> reference; the i2c3 bus itself unchanged.
A, B = parse(sys.argv[1]), parse(sys.argv[2])
fails = []
fail = fails.append
if (A['rsv'], A['cpu'], A['ver']) != (B['rsv'], B['cpu'], B['ver']):
    fail('header / memreserve differ')
na, nb = A['nodes'], B['nodes']
I2C3 = '/i2c3@11CB0000'; CH = I2C3 + '/charger@1a'
rm, add = set(na) - set(nb), set(nb) - set(na)
if rm or add != {CH}:
    fail('removed nodes %r, added %r (expected %r)' % (sorted(rm), sorted(add), [CH]))
renum = 0
for p in sorted(set(na) & set(nb)):
    if [c for c in A['order'][p] if c in nb] != [c for c in B['order'][p] if c in na]:
        fail('%s: child order differs' % p)
    pa, pb = na[p], nb[p]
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
if CH in nb:
    c = nb[CH]
    if sorted(c) != ['compatible', 'reg'] or c['compatible'] != b'retroid,rp4pro-sgm41513\0' or cells(c['reg']) != [0x1a] or B['order'][CH]:
        fail('%s: %r' % (CH, c))
    if B['order'][I2C3] != [CH]:
        fail('i2c3 children %r' % B['order'][I2C3])
    if nb[I2C3].get('status') != b'okay\0' or cells(nb[I2C3]['#address-cells']) != [1] or cells(nb[I2C3]['#size-cells']) != [0]:
        fail('i2c3 status / cells')
pio = [p for p in nb if 'gpio-controller' in nb[p] and 'pinctrl' in p.split('/')[-1]]
pio_ph = [v for v, p in B['ph'].items() if p in pio]
for p, pr in nb.items():
    if 'pinmux' in pr:
        pins = [c_ >> 8 for c_ in cells(pr['pinmux'])]
        if 5 in pins or 127 in pins:
            fail('%s pinmux touches GPIO5 / GPIO127' % p)
    for n, v in pr.items():
        c_ = cells(v)
        if not c_ or n in ('pinmux', 'phandle', 'reg') or 'pinctrl-' in n:
            continue
        for i in range(len(c_) - 1):
            if c_[i] in pio_ph and c_[i + 1] in (5, 127):
                fail('%s %s references <&pio %d>' % (p, n, c_[i + 1]))
if fails:
    for f in fails:
        print('FAIL: dt: ' + f)
    sys.exit(1)
print('dtb: %d nodes -> %d; added exactly %s { compatible = "retroid,rp4pro-sgm41513"; reg = <0x1a>; } (the only i2c3 child); i2c3 itself and every other node and property equal (%d property values differ only by renumbered phandles to the same node path); no pinmux of GPIO5 / GPIO127 and no <&pio 5> / <&pio 127> reference anywhere' % (len(na), len(nb), CH, renum))
PYDT30
python3 -I $X/dt30.py $R/ctl-29is-board.dtb $B $X/dtlib.py || exit 1
$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-29is-board.dtb > $X/d29i.dts; $O/scripts/dtc/dtc -q -I dtb -O dts $B > $X/d30.dts
diff -u $X/d29i.dts $X/d30.dts > $R/dt30-raw.diff || true
echo "dtb: raw dtc -O dts diff out-rp4pro/dt30-raw.diff ($(grep -c '^[-+][^-+]' $R/dt30-raw.diff) lines)"
python3 -I $X/dt30.py $R/ctl-29is-board.dtb $R/ctl-29is-board.dtb $X/dtlib.py > $X/dtc1.txt 2>&1 && { echo "FAIL: control: the dt check passes on 29is's dtb against itself"; exit 1; }
echo "  control: the same dt check with 29is's dtb as the new one fails ($(head -1 $X/dtc1.txt | cut -c1-100))"
awk '$0 == "\tcat > $X/dtmut.py <<\047PYMD\047" {f=1; next} f && $0 == "PYMD" {exit} f' $0 > $X/dtmut.py
grep -q '^d\[hit + off\] = val$' $X/dtmut.py || { echo "FAIL: dtmut.py source not found"; exit 1; }
python3 -I $X/dtmut.py $B $X/mut1.dtb i2c3@11CB0000/charger@1a reg 3 0x1b || { echo "FAIL: mutation 1"; exit 1; }
python3 -I $X/dt30.py $R/ctl-29is-board.dtb $X/mut1.dtb $X/dtlib.py > $X/dtc2.txt 2>&1 && { echo "FAIL: control: the dt check passes with reg 0x1b"; exit 1; }
echo "  control: the same dt check on a copy of 30's dtb with reg 0x1a -> 0x1b fails ($(head -1 $X/dtc2.txt | cut -c1-100))"
python3 -I $X/dtmut.py $B $X/mut2.dtb i2c3@11CB0000 clock-frequency 2 0x1a || { echo "FAIL: mutation 2"; exit 1; }
python3 -I $X/dt30.py $R/ctl-29is-board.dtb $X/mut2.dtb $X/dtlib.py > $X/dtc3.txt 2>&1 && { echo "FAIL: control: the dt check passes with i2c3 clock-frequency changed"; exit 1; }
echo "  control: the same dt check on a copy with one i2c3 clock-frequency byte changed fails ($(head -1 $X/dtc3.txt | cut -c1-100))"
# --- built-in objects: 29is's members + the new object; every member byte-identical except chopin-dtb.o (= the new dtb),
# .vmlinux.export.o (the new driver's of: aliases) and the release / marker / payload ones, each explained (objs29.py of this
# script, adapted: one new object, no pwm-fan change)
(cd $O && ar t vmlinux.a) > $X/members.txt
test "$(grep -v -x -F $NEWO $X/members.txt)" = "$(cat $R/ctl-29is-vmlinux.a.list)" && test "$(grep -c -x -F $NEWO $X/members.txt)" = 1 \
	|| { echo "FAIL: vmlinux.a members are not 29is's + $NEWO: $(diff $R/ctl-29is-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
cmp -s $R/ctl-29is-vmlinux.a.list $X/members.txt && { echo "FAIL: control: 29is's list equals 30's"; exit 1; }
echo "vmlinux.a: $(wc -l < $X/members.txt) members = 29is's $(wc -l < $R/ctl-29is-vmlinux.a.list) + $NEWO"
awk '$0 == "\tcat > $X/objs29.py <<\047PYO\047" {f=1; next} f && $0 == "PYO" {exit} f' $0 > $X/objs29.py
grep -q "^NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}$" $X/objs29.py && grep -q '^REQ = PAY | {DTO, FANO, EXO}$' $X/objs29.py \
	&& grep -q "^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)$" $X/objs29.py && grep -q 'rb.\^(mt6577_auxadc|ntc_thermistor)\\.alias=(of:N\\\*T\\\*C|platform:)' $X/objs29.py \
	|| { echo "FAIL: objs29.py source not found in this script"; exit 1; }
sed -e "s#^NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}\$#NEWO = {'$NEWO'}#" \
    -e 's/^REQ = PAY | {DTO, FANO, EXO}$/REQ = PAY | {DTO, EXO}/' \
    -e "/^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)\$/d" \
    -e 's/(mt6577_auxadc|ntc_thermistor)\\.alias=(of:N\\\*T\\\*C|platform:)/rp4pro_sgm41513\\.alias=of:N\\*T\\*Cretroid,rp4pro-sgm41513/' \
    -e "s/(len(mem) - 2, len(mem) - len(diff), len(diff))/(len(mem) - 1, len(mem) - len(diff), len(diff))/" \
    -e "s/members (without the 2 new ones)/members (without the new one)/" -e "s/to the 28 build/to the base build/g" \
    -e "s/added mt6577_auxadc \/ ntc_thermistor aliases/added rp4pro_sgm41513 aliases/" \
    -e "s/alias strings (of: + platform:) of mt6577_auxadc \/ ntc_thermistor, now built in/alias strings of rp4pro_sgm41513 (new, built in)/" $X/objs29.py > $X/objs30.py
grep -q "^NEWO = {'$NEWO'}\$" $X/objs30.py && grep -q '^REQ = PAY | {DTO, EXO}$' $X/objs30.py && ! grep -q 'FANO)$' $X/objs30.py && grep -q 'rp4pro_sgm41513\\.alias=of' $X/objs30.py \
	&& ! grep -q 'mt6577_auxadc|ntc_thermistor' $X/objs30.py || { echo "FAIL: objs30.py derivation"; exit 1; }
python3 -I $X/objs30.py $R/ctl-29is-builtin $O $X/members.txt $R/ctl-29is-board.dtb $B $R/ctl-29is.config $O/.config $R/initramfs-29i.cpio $R/initramfs-30.cpio \
	$(cat rel-29is.txt) $REL 29i 30 > $X/objs30.txt || { cat $X/objs30.txt; exit 1; }
grep -v '^DIFFERS ' $X/objs30.txt
grep '^DIFFERS ' $X/objs30.txt | cut -d' ' -f2 > $X/differ.txt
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
python3 -I $X/objs30.py $R/ctl-29is-builtin $X/ob2 $X/members.txt $R/ctl-29is-board.dtb $B $R/ctl-29is.config $O/.config $R/initramfs-29i.cpio $R/initramfs-30.cpio \
	$(cat rel-29is.txt) $REL 29i 30 > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs30.py $R/ctl-29is-builtin $O $X/members.txt $R/ctl-29is-board.dtb $R/ctl-29is-board.dtb $R/ctl-29is.config $O/.config $R/initramfs-29i.cpio $R/initramfs-30.cpio \
	$(cat rel-29is.txt) $REL 29i 30 > $X/objdtb.txt 2>&1 && { echo "FAIL: control: the member test passes with 29is's dtb given as 30's"; exit 1; }
grep -q '^FAIL: objects: chopin-dtb.o payload is not the dtb' $X/objdtb.txt && echo "  control: the same member test with 29is's dtb named as 30's fails ($(tail -1 $X/objdtb.txt))" \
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
python3 -I $X/objs30.py $R/ctl-29is-builtin $X/ob3 $X/members.txt $R/ctl-29is-board.dtb $B $R/ctl-29is.config $O/.config $R/initramfs-29i.cpio $R/initramfs-30.cpio \
	$(cat rel-29is.txt) $REL 29i 30 > $X/objexp.txt 2>&1 && { echo "FAIL: control: the member test passes with a flipped byte in .vmlinux.export.o"; exit 1; }
echo "  control: the same member test with one __ksymtab_strings byte flipped in a copy of .vmlinux.export.o fails ($(tail -1 $X/objexp.txt | cut -c1-110))"
for f in drivers/i2c/busses/i2c-mt65xx.o drivers/i2c/i2c-core-base.o drivers/i2c/i2c-core-of.o drivers/i2c/i2c-core-smbus.o drivers/i2c/i2c-dev.o \
	drivers/power/supply/power_supply_core.o drivers/usb/typec/tcpm/tcpm.o drivers/usb/typec/tcpm/tcpci.o drivers/hwmon/pwm-fan.o drivers/iio/adc/mt6577_auxadc.o \
	drivers/hwmon/ntc_thermistor.o drivers/thermal/thermal_core.o drivers/soc/mediatek/mtk-mcupm-lp.o drivers/cpuidle/cpuidle-psci.o drivers/clocksource/timer-mediatek.o \
	drivers/watchdog/mtk_wdt.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o \
	drivers/pinctrl/mediatek/pinctrl-paris.o drivers/pinctrl/mediatek/pinctrl-mt6893.o; do
	test -e $R/ctl-29is-builtin/$f || { echo "FAIL: $f not a 29is member"; exit 1; }
	cmp -s $O/$f $R/ctl-29is-builtin/$f || { echo "FAIL: $f differs from 29is's"; exit 1; }
done
echo "unchanged and byte-identical to 29is's: i2c-mt65xx.o, i2c-core-base/of/smbus.o, i2c-dev.o, power_supply_core.o, tcpm.o, tcpci.o (TCPM/PD), pwm-fan.o (fan), mt6577_auxadc.o, ntc_thermistor.o, thermal_core.o (board NTC), mtk-mcupm-lp.o, cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o, mediatek-cpufreq-mcupm.o, pinctrl-paris.o, pinctrl-mt6893.o"
# --- FP/SIMD: 0 in the new object, every changed object with code = 29is's count; simdscan.py; positive controls
NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: positive controls $NCT / $NS23"; exit 1; }
n=$(simd_count $O/$NEWO); test "$n" = 0 || { echo "FAIL: $NEWO FP/SIMD $n"; exit 1; }
echo "$NEWO: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$NEWO | grep -c -E '^ +[0-9a-f]+:') instructions)"
echo $O/$NEWO > $X/simdlist.txt
for m in $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || { echo "  $m: no code"; continue; }
	echo $O/$m >> $X/simdlist.txt
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-29is-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 29is's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 29is's $b (encodings)"
done
b=$(simd_count $R/ctl-29is-builtin/drivers/hwmon/pwm-fan.o)
test "$NCT" = "$b" && { echo "FAIL: control: the equality test passes for aes-neonbs-core.o vs pwm-fan.o"; exit 1; }
echo "  control: the same equality test on aes-neonbs-core.o ($NCT) vs 29is's pwm-fan.o ($b) fails; positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed / new object: $BAD"; exit 1; }
# --- vmlinux symbols: 29is's + names defined in the new object (linker veneers aside); control: an empty new-object list fails
cat > $X/sym30.py <<'PYSY'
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
if gone or new or 'rp4pro_sgm41513_probe' not in b - a:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (sorted(gone)[:5], sorted(new)[:5]))
print('vmlinux symbol names = 29is\'s + %d defined in rp4pro-sgm41513.o (linker veneers / __UNIQUE_ID aside: %d gone, %d new in all)' % (len((b - a) & newobj), len(a - b), len(b - a)))
PYSY
python3 -I $X/sym30.py $R/ctl-29is-vmlinux $O/vmlinux $O/$NEWO || exit 1
python3 -I $X/sym30.py $R/ctl-29is-vmlinux $O/vmlinux - > $X/symc.txt 2>&1 && { echo "FAIL: control: the symbol test passes without the new object's names"; exit 1; }
echo "  control: the same symbol test without the new object's names fails ($(cut -c1-100 $X/symc.txt))"
# --- modules: identical to 29is's except .modinfo release and the build-id; builtin lists = 29is's + the new driver
mkdir $X/tp && tar xzf $R/mods-29is/rp4pro-mods-$(cat rel-29is.txt).tar.gz -C $X/tp
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-29is.txt)#REL#" | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list differs from 29is's"; exit 1; }
awk '$0 == "\tcat > $X/mods29.py <<\047PYMOD\047" {f=1; next} f && $0 == "PYMOD" {exit} f' $0 | sed "s/28\\\\'s/base\\\\'s/g; s/from 28'/from base'/" > $X/mods30.py
grep -q "^new, old, rn, ro = sys.argv\[1:5\]$" $X/mods30.py || { echo "FAIL: mods29.py source not found"; exit 1; }
python3 -I $X/mods30.py $X/t $X/tp $REL $(cat rel-29is.txt) || exit 1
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
python3 -I $X/mods30.py $X/tm $X/tp $REL $(cat rel-29is.txt) > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
R29=$(cat rel-29is.txt)
for f in modules.dep modules.alias modules.symbols modules.softdep modules.order; do
	test -e $X/t/lib/modules/$REL/$f || continue
	cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R29/$f || { echo "FAIL: $f differs from 29is's"; exit 1; }
done
D=$(diff $X/tp/lib/modules/$R29/modules.builtin $X/t/lib/modules/$REL/modules.builtin | grep '^[<>]' | tr '\n' ' ')
test "$D" = "> kernel/drivers/power/supply/rp4pro-sgm41513.ko " || { echo "FAIL: modules.builtin vs 29is: $D"; exit 1; }
diff <(tr '\0' '\n' < $R/ctl-29is-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 29is"; exit 1; }
grep '^>' $X/bi.txt | grep -v -E '^> rp4pro_sgm41513\.' && { echo "FAIL: builtin modinfo gained lines of other modules"; exit 1; }
echo "modules.dep / alias / symbols / softdep / order = 29is's; modules.builtin = 29is's + rp4pro-sgm41513; modules.builtin.modinfo = 29is's + $(grep -c '^>' $X/bi.txt) lines, all rp4pro_sgm41513.*"
grep -q -i 'sgm\|bq2' $X/t/lib/modules/$REL/modules.alias && { echo "FAIL: a charger alias for sgm / bq2 in the tarball"; exit 1; }
echo "no sgm* / bq2* module alias in the tarball: only the built-in rp4pro-sgm41513 can bind to 0x1a"
# --- the 29is baseline against image 29i itself (obj-23z, read only): built-in objects equal once the debug info (tree / obj
# paths) is stripped, except the vDSO wrapper and the build timestamp; 30's modules equal image 29i's tarball's
awk '$0 == "cat > $X/base28.py <<\047PYB\047" {f=1; next} f && $0 == "PYB" {exit} f' $R/check28e-objs.sh | sed "s/28s vs 28/29is vs 29i/; s/the 28s build/the 29is build/; s/image 28/image 29i/g; s/ctl-28-builtin/obj-23z/" > $X/base29i.py
grep -q "^if sorted(lst) != \['arch/arm64/kernel/vdso-wrap.o', 'init/version-timestamp.o'\]:$" $X/base29i.py || { echo "FAIL: base28.py source not found in check28e-objs.sh"; exit 1; }
python3 -I $X/base29i.py $R/ctl-29is-builtin $O23 $R/ctl-29is-vmlinux.a.list || exit 1
mkdir -p $X/ob4 && for m in $(cat $R/ctl-29is-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob4/$(dirname $m); ln -s $R/ctl-29is-builtin/$m $X/ob4/$m; done
rm $X/ob4/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob4/kernel/sys.o
python3 -I $X/base29i.py $X/ob4 $O23 $R/ctl-29is-vmlinux.a.list > $X/basec.txt 2>&1 && { echo "FAIL: control: the baseline test passes with a changed kernel/sys.o"; exit 1; }
echo "  control: the same baseline test with a changed kernel/sys.o fails ($(tail -1 $X/basec.txt | head -c 120))"
mkdir $X/t29i && tar xzf $R/mods/rp4pro-mods-$R29.tar.gz -C $X/t29i
python3 -I $X/mods30.py $X/t $X/t29i $REL $R29 | sed "s/the base build's module/image 29i's module (mods\/rp4pro-mods-$R29.tar.gz, b155828f)/" || exit 1
echo "30: image 29i + rp4pro-sgm41513 (built in) + its DT node; every other object, the modules and the rest of the DT = 29i's"
