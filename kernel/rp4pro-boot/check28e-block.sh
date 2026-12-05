# check28e-block.sh: the 28e block of check28e.sh (sourced inside "if [ $Z28E = 1 ]"; uses V R P K O X REL BI DTS CL
# and simd_count from check28e.sh).
# 28e = 28 + the SVS/EEM INIT02 calculation in the MCUPM cpufreq driver, compute and log only + marker firstboot28e.
# Base = the 28s build (rp4pro-boot28 in the same tree wt-svs and obj dir obj-svs; ctl-28s-*, saved by save-ctl-28s.sh).
# Every new test below is also run once on something that must fail it.
B28=rp4pro-boot28; CPD=drivers/cpufreq
F1="$CPD/Makefile $CPD/mediatek-cpufreq-mcupm-eem.c $CPD/mediatek-cpufreq-mcupm-eem.h $CPD/mediatek-cpufreq-mcupm.c"
NEO=$CPD/mediatek-cpufreq-mcupm-eem.o; MCO=$CPD/mediatek-cpufreq-mcupm.o
S1="cpufreq: mediatek-mcupm: SVS/EEM INIT02 per DVFS domain, compute and log only (rp4pro local)"
S2="arm64: configs: rp4pro: marker firstboot28e (28 + SVS/EEM INIT02 compute and log, mediatek_cpufreq_mcupm.eem=1)"
for r in 26 26z 27 27z 28 29; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 28e release equals image $r's"; exit 1; }
done
test "$(cat rel-28s.txt)" = "$(cat rel-28.txt)" || { echo "FAIL: the 28s baseline release is not image 28's"; exit 1; }
test "$(git -C $K branch --show-current)" = rp4pro-boot28e || { echo "FAIL: $K is not on rp4pro-boot28e"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "28e release = HEAD of rp4pro-boot28e ($H), differs from 26's, 26z's, 27's, 27z's, 28's (= 28s's) and 29's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
# --- branch = 28 + exactly the two named commits, each touching only its files
brchk28e() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 2 || { echo "HEAD is $b + $n commits, not + 2"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$F1 " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_28e.config || { echo "commit 2 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S2" || { echo "commit subjects differ"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~1) (EEM: Makefile, mediatek-cpufreq-mcupm-eem.c/.h, mediatek-cpufreq-mcupm.c) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_28e.config)"
}
BR=$(brchk28e $B28) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B28 HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk28e rp4pro-boot27z) && { echo "FAIL: control: the branch check passes with base rp4pro-boot27z"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot27z fails ($BR)"
# --- Makefile: one added line, nothing removed
MD=$(git -C $K diff -U0 $B28 HEAD -- $CPD/Makefile | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$MD" = "+obj-\$(CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM)	+= mediatek-cpufreq-mcupm-eem.o" \
	&& echo "Makefile: one added line ($MD), nothing removed; the EEM object is built only with CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM" || { echo "FAIL: Makefile diff: $MD"; exit 1; }
# --- the 21v driver file: only added lines; the table, CSRAM and start functions textually unchanged
git -C $K show $B28:$CPD/mediatek-cpufreq-mcupm.c > $X/drv28.c
git -C $K show HEAD:$CPD/mediatek-cpufreq-mcupm.c > $X/drv28e.c
cmp $X/drv28.c /Volumes/rp4build/wt-boot21v/$CPD/mediatek-cpufreq-mcupm.c || { echo "FAIL: 28's driver is not 21v's"; exit 1; }
cat > $X/drvtext.py <<'PYD'
import re, sys
# drvtext.py <28 driver.c> <28e driver.c>: (1) 28e = 28 with lines only inserted (difflib opcodes: equal / insert only);
# (2) the named definitions are textually identical in both files.
import difflib
a, b = open(sys.argv[1]).read().split('\n'), open(sys.argv[2]).read().split('\n')
ops = [o for o in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if o[0] != 'equal']
if any(o[0] != 'insert' for o in ops):
    sys.exit('FAIL: driver: 28e changes or removes lines of 28: %r' % [o for o in ops if o[0] != 'insert'][:3])
added = sum(o[4] - o[3] for o in ops)
def defn(src, name):
    t = '\n'.join(src)
    m = re.search(r'\n((?:static )?[^\n;]*\b%s\b[^\n;]*(?:\(|=)[^;{]*\{)' % re.escape(name), t)
    if not m:
        sys.exit('FAIL: driver: %s not found' % name)
    i, d = t.index('{', m.start(1)), 0
    for j in range(i, len(t)):
        d += {'{': 1, '}': -1}.get(t[j], 0)
        if d == 0:
            return t[m.start(1):j + 1]
NAMES = ['fy_26g26g', 'cci_26g26g', 'dvfs_row', 'rails_sane', 'table_sane', 'mcupm_write_tables', 'csram_intact', 'mcupm_mark_clusters',
         'mcupm_start', 'mcupm_check_running', 'mcupm_set_idx', 'mcupm_build_tables', 'mcupm_read_rails', 'mcupm_ipi', 'mcupm_dvfs_ipi']
for n in NAMES:
    if defn(a, n) != defn(b, n):
        sys.exit('FAIL: driver: %s differs' % n)
print('driver: 28e = 28 (= 21v) + %d inserted lines in %d places, no line changed or removed; textually identical: %s' % (added, len(ops), ', '.join(NAMES)))
for o in ops:
    print('  + lines %d..%d: %s' % (o[3] + 1, o[4], ' | '.join(x.strip() for x in b[o[3]:o[4]] if x.strip())[:150]))
PYD
python3 -I $X/drvtext.py $X/drv28.c $X/drv28e.c || exit 1
sed '/^static void mcupm_write_tables/,/^}/ s/writel(REPO_GUARD1, c + 0x4);/writel(REPO_GUARD1, c + 0x8);/' $X/drv28e.c > $X/drvmut.c
cmp -s $X/drv28e.c $X/drvmut.c && { echo "FAIL: driver control: the edit changed nothing"; exit 1; }
python3 -I $X/drvtext.py $X/drv28.c $X/drvmut.c > $X/drvc.txt 2>&1 && { echo "FAIL: control: the driver text check passes with one guard offset changed in mcupm_write_tables"; exit 1; }
echo "  control: the same driver text check with one changed line in mcupm_write_tables fails ($(tail -1 $X/drvc.txt))"
# --- fragment: 28's CONFIG lines with the marker and eem=1, nothing else
fragchk() {
	test "$(git -C $K show $B28:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot28 mediatek_cpufreq_mcupm.mode=1 /rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 /')" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_28e.config > $X/frag28e
fragchk $X/frag28e && echo "rp4pro_28e.config: rp4pro_28.config's CONFIG lines with the marker firstboot28e and mediatek_cpufreq_mcupm.eem=1 after the mode, nothing else" || { echo "FAIL: rp4pro_28e.config"; exit 1; }
sed 's/mediatek_cpufreq_mcupm.eem=1 /mediatek_cpufreq_mcupm.eem=2 /' $X/frag28e > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with eem=2"; exit 1; }
echo "  control: the same fragment check on a copy with eem=2 fails"
PD=$P/kernel/rp4pro-boot/patches-run23/28e
test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B28..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
echo "exported series $PD = the 2 commits (patch-id)"
# --- controls: 28 (image) and 28s (same-tree baseline)
(cd $R && sha256sum -c --quiet ctl-28.sha256) || { echo "FAIL: ctl-28.sha256"; exit 1; }
(cd $R && sha256sum -c --quiet ctl-28s.sha256) || { echo "FAIL: ctl-28s.sha256"; exit 1; }
(cd $R/ctl-28s-builtin && sha256sum -c --quiet ../ctl-28s-builtin.sha256) || { echo "FAIL: ctl-28s-builtin"; exit 1; }
(cd $R/ctl-28s-ko && sha256sum -c --quiet ../ctl-28s-ko.sha256) || { echo "FAIL: ctl-28s-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-28.txt).tar.gz.sha256) || { echo "FAIL: 28 tarball"; exit 1; }
test "$(sha256sum $R/boot-rp4pro-28.img | cut -d' ' -f1)" = 43ebbbd4eefc9c9de72c0dfc18b0d3ea432fec482ad7f3db8c49302a4d155f29 || { echo "FAIL: boot-rp4pro-28.img is not 43ebbbd4"; exit 1; }
cmp $R/ctl-28s.config $R/ctl-28.config && cmp $R/ctl-28s-board.dtb $R/ctl-28-board.dtb && cmp $R/ctl-28s-modules.builtin.modinfo $R/ctl-28-modules.builtin.modinfo \
	&& cmp $R/ctl-28s-vmlinux.a.list $R/ctl-28-vmlinux.a.list || { echo "FAIL: 28s baseline config / dtb / builtin modinfo / member list differ from image 28's"; exit 1; }
echo "controls: ctl-28.sha256 (boot-rp4pro-28.img 43ebbbd4), ctl-28s.sha256, ctl-28s-builtin.sha256 ($(wc -l < $R/ctl-28s-builtin.sha256) files), ctl-28s-ko.sha256 ($(wc -l < $R/ctl-28s-ko.sha256) modules) and 28's tarball verify; 28s = 28 in release, .config, board dtb, builtin modinfo and vmlinux.a member list"
# --- configuration: 28's + the intended lines (cmdline marker + eem, cpio path)
cat > $X/cfg28e.py <<'PYC'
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
if gone or new or chg != ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
o, n = 'rp4pro=firstboot28 mediatek_cpufreq_mcupm.mode=1 ', 'rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 '
if a['CONFIG_CMDLINE'].count(o) != 1 or a['CONFIG_CMDLINE'].replace(o, n) != b['CONFIG_CMDLINE']:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker firstboot28 -> firstboot28e and eem=1')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-28.cpio"', '/initramfs-28e.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-28 -> -28e.cpio')
print('.config = %s (%d symbols) except CONFIG_CMDLINE (firstboot28 -> firstboot28e, + mediatek_cpufreq_mcupm.eem=1 after the mode) and CONFIG_INITRAMFS_SOURCE (initramfs-28 -> -28e.cpio); no symbol added or removed' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg28e.py $R/ctl-28s.config $O/.config || exit 1
python3 -I $X/cfg28e.py $R/ctl-27z.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 27z's config"; exit 1; }
echo "  control: the same config check against ctl-27z.config fails ($(cat $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 /rp4pro=firstboot28 mediatek_cpufreq_mcupm.mode=1 /')" = "$(gzip -dc $R/Image-28.gz | strings | grep 'rp4pro=firstboot28 ' | head -1)" \
	&& echo "Image cmdline = image 28's (from Image-28.gz) with only the marker changed and mediatek_cpufreq_mcupm.eem=1 added" || { echo "FAIL: cmdline differs from 28's beyond marker + eem"; exit 1; }
test "$(echo "$CL" | grep -o 'mediatek_cpufreq_mcupm.eem=[0-9]*' | tr '\n' ' ')" = "mediatek_cpufreq_mcupm.eem=1 " || { echo "FAIL: eem on the cmdline is not exactly once =1"; exit 1; }
mkdir $X/cpio28 && (cd $X/cpio28 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-28.cpio)
DC=$(diff -rq $X/cpio28 $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio28/init and $X/cpio/init differ;" && test "$(diff $X/cpio28/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio28/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(28|28e)' \
	&& echo "embedded cpio = image 28's except /init's two VARIANT lines (28 -> 28e)" || { echo "FAIL: cpio differs from 28's: $DC"; exit 1; }
# --- device tree: byte-identical to 28's; the svs node is still disabled
B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
cmp $B $R/ctl-28s-board.dtb && cmp $B $R/ctl-28-board.dtb && echo "board dtb byte-identical to 28's (ctl-28-board.dtb) and 28s's" || { echo "FAIL: board dtb differs from 28's"; exit 1; }
cmp -s $R/ctl-27-board.dtb $R/ctl-28-board.dtb && { echo "FAIL: control assumption: 27's dtb equals 28's"; exit 1; }
echo "  control: ctl-27-board.dtb differs from ctl-28-board.dtb (the compare can fail)"
git -C $K diff --quiet $B28 HEAD -- arch/arm64/boot/dts || { echo "FAIL: DT sources changed"; exit 1; }
svschk() {
	local SV
	SV=$(awk '/svs@11278c00 \{/{f=1} f{print} f&&/\};/{exit}' $1)
	echo "$SV" | grep -q 'compatible = "mediatek,mt6893-svs"' && echo "$SV" | grep -q 'status = "disabled"' && echo "$SV" | grep -q 'reg = <0x00 0x11278c00 0x00 0x400>'
}
svschk $DTS && echo "embedded dtb: svs@11278c00 (mediatek,mt6893-svs, reg 0x11278c00/0x400) status disabled: mtk-svs does not bind" || { echo "FAIL: svs node"; exit 1; }
awk '/svs@11278c00 \{/{f=1} {if (f && /status = "disabled"/) {sub(/"disabled"/, "\"okay\""); f=0}; print}' $DTS > $X/svsmut.dts
svschk $X/svsmut.dts && { echo "FAIL: control: the svs check passes with status okay"; exit 1; }
echo "  control: the same svs check on a copy of the dts with the node set okay fails"
grep -q '^CONFIG_MTK_SVS=y' $O/.config && echo "  (CONFIG_MTK_SVS=y as in 28; the driver has no enabled node to bind)"
# --- the new code is in this build, and not in the 28s build
cat > $X/eem28e.py <<'PYN'
import re, subprocess, sys
# eem28e.py <eem.o or -> <driver.o> <builtin.modinfo> <vmlinux> <Image> [<objdump -dr text of driver.o to use instead>]
eo, do, mi, vm, im = sys.argv[1:6]
alt = sys.argv[6] if len(sys.argv) > 6 else None
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def strs(p):
    return run('strings', '-a', p).split('\n') if p != '-' else []
se, sv, si = strs(eo), strs(vm), strs(im)
mod = open(mi, 'rb').read().split(b'\0')
LS = ['eem: FALLBACK %s', 'result NOT applied (eem=%d, 28e computes and logs only): MCUPM gets the nominal FY_26G26G table',
      'eem: segment guard: devinfo segment 0x%02x = FY_26G26G (cpu level 0)', 'mediatek,mt6893-svs', 'mediatek,mt6893-lvts-mcu']
items = [('eem object: the log / match strings', all(any(s in x for x in se) for s in LS)),
         ('vmlinux: the same strings', all(any(s in x for x in sv) for s in LS)),
         ('Image: the same strings', all(any(s in x for x in si) for s in LS)),
         ('builtin modinfo: mediatek_cpufreq_mcupm.parm=eem and parmtype=eem:int', b'mediatek_cpufreq_mcupm.parmtype=eem:int' in mod and any(x.startswith(b'mediatek_cpufreq_mcupm.parm=eem:') for x in mod))]
dis = open(alt).read() if alt else run('objdump', '-dr', do)
funcs, cur = {}, None
for l in dis.split('\n'):
    m = re.match(r'^[0-9a-f]+ <([^>]+)>:$', l)
    if m:
        cur = m.group(1); funcs[cur] = []; continue
    if cur and l.strip():
        funcs[cur].append(l)
def calls(f, tgt):
    return any(re.search(r'R_AARCH64_CALL26\s+%s$' % re.escape(tgt), l) for l in funcs.get(f, []))
items.append(('driver.o: mcupm_cpufreq_probe calls mcupm_eem_run', calls('mcupm_cpufreq_probe', 'mcupm_eem_run')))
items.append(('driver.o: the debugfs eem show calls mcupm_eem_show', any(calls(f, 'mcupm_eem_show') for f in funcs)))
nm = run('nm', vm)
items.append(('vmlinux: mcupm_eem_run and mcupm_eem_show defined (T)', bool(re.search(r' T mcupm_eem_run\n', nm)) and bool(re.search(r' T mcupm_eem_show\n', nm))))
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYN
gzip -dc $R/Image-28.gz > $X/Image28
python3 -I $X/eem28e.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n28e.txt
python3 -I $X/eem28e.py - $R/ctl-28s-builtin/$MCO $R/ctl-28s-modules.builtin.modinfo $R/ctl-28s-vmlinux $R/ctl-28s-Image > $X/n28s.txt
objdump -dr $O/$MCO | awk '/<mcupm_cpufreq_probe>:$/{f=1} /^$/{f=0} {if (f) sub(/R_AARCH64_CALL26\tmcupm_eem_run$/, "R_AARCH64_CALL26\tmcupm_eem_nop"); print}' > $X/nocall.txt
cmp -s <(objdump -dr $O/$MCO) $X/nocall.txt && { echo "FAIL: call control: the edit changed nothing"; exit 1; }
python3 -I $X/eem28e.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image $X/nocall.txt > $X/nnocall.txt
echo "new code in this build (28e):"; cat $X/n28e.txt
echo "the same test on the 28s build's files (ctl-28s-*; negative control, must find none):"; cat $X/n28s.txt
grep -qx 'PRESENT 7 OF 7' $X/n28e.txt || { echo "FAIL: new code missing from the 28e build"; exit 1; }
grep -qx 'PRESENT 0 OF 7' $X/n28s.txt || { echo "FAIL: control: the 28s build has items of the new code"; exit 1; }
grep -q '^  ABSENT  driver.o: mcupm_cpufreq_probe calls mcupm_eem_run' $X/nnocall.txt && grep -qx 'PRESENT 6 OF 7' $X/nnocall.txt \
	&& echo "  control: the call test on a disassembly with the probe's call to mcupm_eem_run renamed fails" || { cat $X/nnocall.txt; echo "FAIL: call control did not fail"; exit 1; }
# --- the table the firmware gets cannot be changed by the EEM code
cat > $X/nowrite.py <<'PYW'
import re, struct, subprocess, sys
# nowrite.py <eem.o> <driver.o 28e> <driver.o 28s>
eo, dn, do = sys.argv[1:4]
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
# (1) the EEM object reaches the outside world only through these symbols (no CSRAM pointer, no driver table, no regulator,
# no cpufreq, no MCUPM mailbox): every undefined symbol must be on the list
ALLOW = set('''__stack_chk_fail _dev_info _dev_warn _dev_err clk_disable clk_enable clk_prepare clk_unprepare clk_put of_clk_get_by_name
ioremap_prot __ioremap_prot arm64_use_ng_mappings iounmap of_find_node_opts_by_path of_find_node_by_path of_property_read_bool of_find_property of_get_property of_node_put
of_find_compatible_node of_device_is_available of_address_to_resource of_find_device_by_node put_device thermal_zone_get_zone_by_name
thermal_zone_get_temp ktime_get usleep_range_state __udelay __const_udelay vsnprintf snprintf seq_printf seq_puts seq_write strcpy memset memcpy
__memset __memcpy ___ratelimit _printk __warn_printk __arch_copy_from_user __pi_memset __pi_memcpy jiffies'''.split())
und = sorted(set(l.split()[-1] for l in run('nm', '-u', eo).split('\n') if l.strip()))
bad = [u for u in und if u not in ALLOW]
if bad:
    sys.exit('FAIL: nowrite: the EEM object references %r' % bad)
for f in ('fy_26g26g', 'cci_26g26g', 'mcf'):
    if f in und:
        sys.exit('FAIL: nowrite: the EEM object references %s' % f)
print('EEM object: %d undefined symbols, all on the whitelist (device log, clock, ioremap/iounmap, OF, thermal, time, sleep, string, seq_file): %s' % (len(und), ' '.join(und)))
# (2) the driver's FY_26G26G and CCI tables: in a read-only section (no SHF_WRITE), bytes equal to the 28s object's
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    secs = [(d[so + s[0]:d.index(b'\0', so + s[0])].decode(), s) for s in sh]
    st = [s for n, s in secs if n == '.symtab'][0]; ss = [s for n, s in secs if n == '.strtab'][0]
    syms = {}
    for i in range(st[4], st[4] + st[5], 24):
        nm, info, oth, shn, val, size = struct.unpack_from('<IBBHQQ', d, i)
        n = d[ss[4] + nm:d.index(b'\0', ss[4] + nm)].decode()
        if n and 0 < shn < len(secs):
            syms[n] = (secs[shn][0], secs[shn][1], val, size)
    return d, syms
dd, sn = elf(dn); od, so_ = elf(do)
for t, size in (('fy_26g26g', 64 * 4 * 2), ('cci_26g26g', 32 * 16)):
    if t not in sn or t not in so_:
        sys.exit('FAIL: nowrite: %s not a symbol' % t)
    sec, h, val, sz = sn[t]; sec2, h2, val2, sz2 = so_[t]
    if h[2] & 1 or h2[2] & 1 or sz != size or sz2 != size:
        sys.exit('FAIL: nowrite: %s in %s flags %#x size %d' % (t, sec, h[2], sz))
    a, b = dd[h[4] + val:h[4] + val + sz], od[h2[4] + val2:h2[4] + val2 + sz2]
    if a != b:
        sys.exit('FAIL: nowrite: %s bytes differ from 28s' % t)
    print('driver: %s in %s (flags %#x: not writable), %d bytes = the 28s object\'s' % (t, sec, h[2], sz))
PYW
python3 -I $X/nowrite.py $O/$NEO $O/$MCO $R/ctl-28s-builtin/$MCO || exit 1
python3 -I $X/nowrite.py $O/$MCO $O/$MCO $R/ctl-28s-builtin/$MCO > $X/nwc.txt 2>&1 && { echo "FAIL: control: the whitelist passes on the driver object (which does use regulators/mailboxes)"; exit 1; }
echo "  control: the same whitelist on the driver object itself fails ($(head -c 160 $X/nwc.txt))"
# per-function disassembly of the driver object, 28e vs 28s (normalized: addresses, alignment nops, in-function branch
# targets, string / data relocation targets); the probe (which inlines the start sequence and the table write) by its relocations
cat > $X/fdis.py <<'PYF'
import re, struct, subprocess, sys
# fdis.py <28s driver.o> <28e driver.o> [<objdump -dr text of 28e to use instead>]
# Per-function compare of the two objects' disassembly, normalized for what moves when other functions and strings are
# added to the same object: instruction addresses, alignment nops, branch targets inside the function (-> index of the
# target instruction), and relocation targets into string sections (-> the string itself) or other sections (-> symbol+off).
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    secs = {d[so + s[0]:d.index(b'\0', so + s[0])].decode(): (s, d[s[4]:s[4] + s[5]] if s[1] != 8 else b'') for s in sh}
    names = [d[so + s[0]:d.index(b'\0', so + s[0])].decode() for s in sh]
    st, ss = secs['.symtab'][1], secs['.strtab'][1]
    syms = []
    for i in range(0, len(st), 24):
        nm, info, oth, shn, val, size = struct.unpack_from('<IBBHQQ', st, i)
        n = ss[nm:ss.index(b'\0', nm)].decode()
        if n and info & 0xf in (1, 2) and 0 < shn < len(names):
            syms.append((names[shn], val, size, n))
    return secs, syms
def resolve(secs, syms, tgt):
    m = re.match(r'^(\.[\w.]+)(?:\+0x([0-9a-f]+))?$', tgt)
    if not m or m.group(1) not in secs:
        return tgt
    sec, off = m.group(1), int(m.group(2) or '0', 16)
    h, data = secs[sec]
    if h[2] & 0x20:   # SHF_STRINGS
        s = data.rfind(b'\0', 0, off) + 1
        e = data.index(b'\0', off)
        return 'str%r%s' % (data[s:e], '+%d' % (off - s) if off != s else '')
    for sn, v, sz, n in syms:
        if sn == sec and v <= off < v + max(sz, 1):
            return '%s+%d' % (n, off - v)
    return tgt
def funcs(p, alt=None):
    secs, syms = elf(p)
    t = open(alt).read() if alt else subprocess.run(['objdump', '-dr', '--no-show-raw-insn', p], capture_output=True, text=True, check=True).stdout
    out, cur = {}, None
    for l in t.split('\n'):
        m = re.match(r'^[0-9a-f]+ <([^>]+)>:$', l)
        if m:
            cur = m.group(1); out[cur] = []; continue
        if cur is None or not l.strip() or l.startswith('Disassembly'):
            continue
        r = re.match(r'^\s*[0-9a-f]+: (R_\w+)\s+(\S+)$', l)
        if r:
            out[cur].append(('R', r.group(1) + ' ' + resolve(secs, syms, r.group(2))))
            continue
        i = re.match(r'^\s*([0-9a-f]+):\s*(.*)$', l)
        if i:
            out[cur].append((int(i.group(1), 16), i.group(2).strip()))
    norm = {}
    for f, ins in out.items():
        real = [(a, x) for a, x in ins if a != 'R' and x != 'nop']
        idx = {}
        for k, (a, x) in enumerate(real):
            idx[a] = k
        base = min((a for a, x in ins if a != 'R'), default=0)
        def tgt(m):
            off = base + int(m.group(1), 16)
            ks = [k for a, k in idx.items() if a >= off]
            return '<@%d>' % (min(ks) if ks else -1)
        lines = []
        for a, x in ins:
            if a == 'R':
                lines.append(x); continue
            if x == 'nop':
                continue
            x = re.sub(r'\b[0-9a-f]+ <%s\+0x([0-9a-f]+)>' % re.escape(f), tgt, x)
            x = re.sub(r'\b[0-9a-f]+ <%s>' % re.escape(f), '<@0>', x)
            x = re.sub(r'\b[0-9a-f]+ <([^>]+)>', r'<\1>', x)
            lines.append(x)
        norm[f] = lines
    return norm
a, b = funcs(sys.argv[1]), funcs(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(f for f in a if f in b and a[f] != b[f])
HOOK = ['mcupm_cpufreq_probe', 'mcupm_debugfs']
if gone or not set(chg) <= set(HOOK) or 'mcupm_cpufreq_probe' not in chg:
    for f in chg:
        if f not in HOOK:
            import difflib
            print('\n'.join(list(difflib.unified_diff(a[f], b[f], lineterm='', n=1))[:30]))
    sys.exit('FAIL: functions: gone %r, changed %r (only %r may change)' % (gone, chg, HOOK))
same = [f for f in a if f in b and a[f] == b[f]]
print('driver.o disassembly vs 28s (addresses, alignment nops, in-function branch targets and string / data relocation targets normalized): %d functions unchanged (%s); changed only %s; new %s'
      % (len(same), ' '.join(sorted(same)), ' '.join(chg), ' '.join(new)))
print('  mcupm_debugfs: %s' % ('a function in both, unchanged' if 'mcupm_debugfs' in same else 'changed (the eem file)' if 'mcupm_debugfs' in chg else 'inlined into probe in both builds'))
for f in ('mcupm_start', 'mcupm_write_tables', 'csram_intact', 'table_sane'):
    print('  %s: %s' % (f, 'present and unchanged (%d instructions + relocations)' % len(a[f]) if f in a else 'inlined in both builds (its caller is compared)'))
# the probe (mcupm_start, mcupm_write_tables, table_sane, csram_intact, rails_sane and mcupm_debugfs are inlined into it in both
# builds; register allocation differs, so instructions are not compared one to one): the relocations it carries, as a multiset
# with targets resolved (symbols, strings, data), must be 28s's plus the hook's and nothing else, none lost
from collections import Counter
ra_ = Counter(x for x in a['mcupm_cpufreq_probe'] if x.startswith('R_'))
rb_ = Counter(x for x in b['mcupm_cpufreq_probe'] if x.startswith('R_'))
lost, added = ra_ - rb_, rb_ - ra_
HOOKR = lambda x: re.search(r"(CALL26 mcupm_eem_run|CALL26 debugfs_create_file_full|strb'eem')$", x)
if lost or any(not HOOKR(x) for x in added) or not any(x.endswith('mcupm_eem_run') for x in added):
    sys.exit('FAIL: probe relocations: lost %r, added %r' % (sorted(lost.elements()), sorted(added.elements())))
print('probe (start, table write, table / CSRAM checks inlined in both builds): all %d relocations of 28s\'s probe kept (by target: the FY_26G26G and CCI tables, the CSRAM offsets come as immediates); added only the hook\'s %d: %s'
      % (sum(ra_.values()), sum(added.values()), '; '.join(sorted(added.elements()))))
PYF
python3 -I $X/fdis.py $R/ctl-28s-builtin/$MCO $O/$MCO || exit 1
objdump -dr --no-show-raw-insn $O/$MCO > $X/fd0.txt
awk '/<mcupm_ipi>:$/{f=1} {if (f && !d && /\tstr\t/) {sub(/\tstr\t/, "\tstrb\t"); d=1}; print}' $X/fd0.txt > $X/fmut1.txt
awk '/<mcupm_cpufreq_probe>:$/{f=1} {if (f && !d && /R_AARCH64_ADR_PREL_PG_HI21/) {sub(/R_AARCH64_ADR_PREL_PG_HI21\t.*/, "R_AARCH64_ADR_PREL_PG_HI21\tbogus_target"); d=1}; print}' $X/fd0.txt > $X/fmut2.txt
cmp -s $X/fd0.txt $X/fmut1.txt || cmp -s $X/fd0.txt $X/fmut2.txt && { echo "FAIL: function-test controls: an edit changed nothing"; exit 1; }
python3 -I $X/fdis.py $R/ctl-28s-builtin/$MCO $O/$MCO $X/fmut1.txt > $X/fdc1.txt 2>&1 && { echo "FAIL: control: the function test passes with one store changed in mcupm_ipi"; exit 1; }
python3 -I $X/fdis.py $R/ctl-28s-builtin/$MCO $O/$MCO $X/fmut2.txt > $X/fdc2.txt 2>&1 && { echo "FAIL: control: the probe relocation test passes with one relocation target changed"; exit 1; }
echo "  control: the same function test with one store changed in mcupm_ipi fails ($(tail -1 $X/fdc1.txt | head -c 160))"
echo "  control: the same test with one probe relocation retargeted fails ($(tail -1 $X/fdc2.txt | head -c 200))"
# the EEM file gets the table as a const pointer and only reads it
srcchk() {
	test "$(grep -c -E '\(\*nominal\)|nominal\[' $1)" = 2 && grep -q '^		   const u16 (\*nominal)\[4\])$' $1 \
		&& grep -q '^			const u16 \*row = nominal\[d \* EEM_NR_FREQ + i\];$' $1 && ! grep -E -q '\((u16|void|u8|u32) \*\)' $1
}
srcchk $K/$CPD/mediatek-cpufreq-mcupm-eem.c && echo "EEM source: the table parameter is const u16 (*)[4], used once, read into a const row pointer; no pointer casts in the file" \
	|| { echo "FAIL: EEM source use of the nominal table"; grep -n nominal $K/$CPD/mediatek-cpufreq-mcupm-eem.c; exit 1; }
sed 's/const u16 \*row = nominal\[d \* EEM_NR_FREQ + i\];/u16 *row = (u16 *)nominal[d * EEM_NR_FREQ + i];/' $K/$CPD/mediatek-cpufreq-mcupm-eem.c > $X/eemmut.c
srcchk $X/eemmut.c && { echo "FAIL: control: the source check passes with a cast-away const row"; exit 1; }
echo "  control: the same source check on a copy with the row read through a (u16 *) cast fails"
# --- FP/SIMD: -mgeneral-regs-only on both cpufreq objects; 0 FP/SIMD instructions; positive controls in the same run
for m in $NEO $MCO; do
	c=$O/$(dirname $m)/.$(basename $m).cmd
	grep -q -- '-mgeneral-regs-only' $c || { echo "FAIL: $m built without -mgeneral-regs-only"; exit 1; }
done
grep -q -- '-mgeneral-regs-only' $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/.mtk_drm_crtc.o.cmd && { echo "FAIL: control: image 23's pre-fix mtk_drm_crtc.o cmd has the flag"; exit 1; }
echo "-mgeneral-regs-only in the compile commands of $NEO and $MCO (drivers/cpufreq gets the arm64 default; control: image 23's pre-fix mtk_drm_crtc.o command lacks it, P32)"
NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
for m in $NEO $MCO; do
	n=$(simd_count $O/$m)
	test "$n" = 0 && test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: $m FP/SIMD $n (controls $NCT / $NS23)"; exit 1; }
	echo "$m: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$m | grep -c -E '^ +[0-9a-f]+:') instructions)"
done
echo "  positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
# --- built-in objects: the member list = 28s's + the EEM object; every other member = 28s's or explained
(cd $O && ar t vmlinux.a) > $X/members.txt
test "$(diff $R/ctl-28s-vmlinux.a.list $X/members.txt | grep '^[<>]' | tr '\n' ' ')" = "> $NEO " || { echo "FAIL: vmlinux.a members differ from 28s's beyond $NEO: $(diff $R/ctl-28s-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
echo "vmlinux.a: $(wc -l < $X/members.txt) members = 28s's $(wc -l < $R/ctl-28s-vmlinux.a.list) + $NEO"
. $R/check28e-objs.sh
echo "28e: image 28 + the EEM calculation (new object + hook in the driver object); every other object, the dtb and the modules = 28s's (28 rebuilt in this tree)"
