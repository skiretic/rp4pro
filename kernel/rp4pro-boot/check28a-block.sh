# check28a-block.sh: the 28a block of check28a.sh (sourced inside "if [ $Z28A = 1 ]"; uses V R P K O X REL BI DTS CL
# and simd_count from check28a.sh).
# 28a = 28e + the SVS/EEM apply step (eem=2) + marker firstboot28a.  Base = the 28e build (rp4pro-boot28e in the same tree
# wt-svs and obj dir obj-svs; ctl-28e-*, saved by save-ctl-28e.sh before the rebuild; image boot-rp4pro-28e.img 721b2d38).
# Every new test below is also run once on something that must fail it.
B28E=rp4pro-boot28e; CPD=drivers/cpufreq
F1="$CPD/mediatek-cpufreq-mcupm-eem.c $CPD/mediatek-cpufreq-mcupm-eem.h $CPD/mediatek-cpufreq-mcupm.c"
NEO=$CPD/mediatek-cpufreq-mcupm-eem.o; MCO=$CPD/mediatek-cpufreq-mcupm.o
S1="cpufreq: mediatek-mcupm: SVS/EEM apply at DVFS start with eem=2 (rp4pro local)"
S2="arm64: configs: rp4pro: marker firstboot28a (28e + SVS/EEM apply at DVFS start, mediatek_cpufreq_mcupm.eem=2)"
R28E=$(cat rel-28e.txt)
for r in 26 26z 27 27z 28 29 28e; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 28a release equals image $r's"; exit 1; }
done
test "$(git -C $K branch --show-current)" = rp4pro-boot28a || { echo "FAIL: $K is not on rp4pro-boot28a"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "28a release = HEAD of rp4pro-boot28a ($H), differs from 26's, 26z's, 27's, 27z's, 28's, 29's and 28e's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
test "$(git -C $K rev-parse $B28E)" = "$(git -C $K rev-parse 731e9e3ec)" && case "$R28E" in *-g731e9e3ec3af) true ;; *) false ;; esac \
	|| { echo "FAIL: rp4pro-boot28e is not 731e9e3ec (image 28e)"; exit 1; }
# --- branch = 28e + exactly the two named commits, each touching only its files
brchk28a() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 2 || { echo "HEAD is $b + $n commits, not + 2"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$F1 " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_28a.config || { echo "commit 2 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S2" || { echo "commit subjects differ"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~1) (apply: mediatek-cpufreq-mcupm-eem.c/.h, mediatek-cpufreq-mcupm.c) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_28a.config)"
}
BR=$(brchk28a $B28E) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B28E HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk28a rp4pro-boot28) && { echo "FAIL: control: the branch check passes with base rp4pro-boot28"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot28 fails ($BR)"
git -C $K diff --quiet $B28E HEAD -- $CPD/Makefile arch/arm64/boot/dts || { echo "FAIL: Makefile or DT sources changed"; exit 1; }
echo "Makefile and DT sources unchanged from 28e"
# --- driver source: the table / CSRAM / start / mailbox functions textually unchanged; every changed or removed line of 28e is
# on the list below; no store to the EEM update flags
git -C $K show $B28E:$CPD/mediatek-cpufreq-mcupm.c > $X/drv28e.c
git -C $K show HEAD:$CPD/mediatek-cpufreq-mcupm.c > $X/drv28a.c
cat > $X/drvtext28a.py <<'PYD'
import difflib, re, sys
# drvtext28a.py <28e driver.c> <28a driver.c>
a, b = open(sys.argv[1]).read().split('\n'), open(sys.argv[2]).read().split('\n')
ops = [o for o in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if o[0] != 'equal']
old = [a[i] for o in ops for i in range(o[1], o[2])]
# the only 28e lines 28a may change or remove: the eem parameter comment + description, dvfs_row's table, the debugfs eem
# file's comment and its "== nominal" line, the probe hook's comment
ALLOWED = [
    ' * Image 28e computes and logs only: nothing it computes reaches the table',
    ' * below or the CSRAM (eem=2 is not built in and behaves as 1).',
    'MODULE_PARM_DESC(eem, "SVS/EEM: 0 nominal, not run (default), 1 compute and log, 2 apply (not in this image: as 1)");',
    '\treturn &fy_26g26g[dvfs * NR_FREQ + idx];',
    '/* the EEM report, then whether the CSRAM still holds the nominal table */',
    '\tseq_printf(s, "csram guards + OPP table == nominal FY_26G26G: %s (mode %d, cpufreq %s)\\n",',
    '\t/* compute and log only: reads fy_26g26g, writes neither it nor the CSRAM */',
]
bad = [l for l in old if l not in ALLOWED]
if bad:
    sys.exit('FAIL: driver: 28a changes or removes 28e lines not on the list: %r' % bad[:3])
if not any(l == '\treturn &opp_tbl[dvfs * NR_FREQ + idx];' for l in b):
    sys.exit('FAIL: driver: dvfs_row does not read opp_tbl')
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
NAMES = ['fy_26g26g', 'cci_26g26g', 'rails_sane', 'table_sane', 'mcupm_write_tables', 'csram_intact', 'mcupm_mark_clusters',
         'mcupm_start', 'mcupm_check_running', 'mcupm_set_idx', 'mcupm_build_tables', 'mcupm_read_rails', 'mcupm_ipi', 'mcupm_dvfs_ipi',
         'mcupm_get', 'mcupm_fast_switch', 'mcupm_target_index', 'mcupm_monitor', 'mcupm_state_show']
for n in NAMES:
    if defn(a, n) != defn(b, n):
        sys.exit('FAIL: driver: %s differs' % n)
t = '\n'.join(b)
if re.search(r'write[bwlq]?(_relaxed)?\([^;]*OFFS_EEM_S', t) or re.search(r'OFFS_EEM_S[^;\n]*\)\s*=', t):
    sys.exit('FAIL: driver: a write to OFFS_EEM_S')
if t.count('opp_tbl = ') != 4 or 'static const u16 (*opp_tbl)[4] = fy_26g26g;' not in t:
    sys.exit('FAIL: driver: opp_tbl assigned elsewhere than in mcupm_eem_apply (%d assignments)' % t.count('opp_tbl = '))
app = defn(b, 'mcupm_eem_apply')
if app.count('opp_tbl = eem_tbl;') != 1 or app.count('opp_tbl = fy_26g26g;') != 2 or t.count('opp_tbl = eem_tbl;') != 1:
    sys.exit('FAIL: driver: opp_tbl = eem_tbl outside mcupm_eem_apply')
prb = defn(b, 'mcupm_cpufreq_probe')
i1, i2, i3 = prb.find('mcupm_eem_run(m->dev, eem, mode, fy_26g26g);'), prb.find('mcupm_eem_apply(m);'), prb.find('ret = mcupm_start(m);')
if not (0 <= i1 < i2 < i3) or prb.count('mcupm_eem_apply(m);') != 1 or t.count('mcupm_eem_apply(m);') != 1:
    sys.exit('FAIL: driver: mcupm_eem_apply is not called once in probe between mcupm_eem_run and mcupm_start')
print('driver: 28a = 28e with %d of its lines changed, all on the list (eem parameter text, dvfs_row -> opp_tbl, debugfs eem text, a comment), %d lines added; textually identical: %s'
      % (len(old), sum(o[4] - o[3] for o in ops) - len(old), ', '.join(NAMES)))
print('driver: no write to OFFS_EEM_S (+0x300 flags); opp_tbl starts as fy_26g26g and is set only in mcupm_eem_apply (eem_tbl once, after every check), which probe calls once, after mcupm_eem_run and before mcupm_start')
PYD
python3 -I $X/drvtext28a.py $X/drv28e.c $X/drv28a.c || exit 1
sed '/^static void mcupm_write_tables/,/^}/ s/writel(REPO_GUARD1, c + 0x4);/writel(REPO_GUARD1, c + 0x8);/' $X/drv28a.c > $X/drvmut.c
cmp -s $X/drv28a.c $X/drvmut.c && { echo "FAIL: driver control: the edit changed nothing"; exit 1; }
python3 -I $X/drvtext28a.py $X/drv28e.c $X/drvmut.c > $X/drvc.txt 2>&1 && { echo "FAIL: control: the driver text check passes with one guard offset changed in mcupm_write_tables"; exit 1; }
echo "  control: the same driver text check with one changed line in mcupm_write_tables fails ($(tail -1 $X/drvc.txt))"
sed 's/^\tsnprintf(eem_apply_state, sizeof(eem_apply_state),$/\twritel(1, m->csram + OFFS_EEM_S);\n&/' $X/drv28a.c > $X/drvmut2.c
cmp -s $X/drv28a.c $X/drvmut2.c && { echo "FAIL: driver control 2: the edit changed nothing"; exit 1; }
python3 -I $X/drvtext28a.py $X/drv28e.c $X/drvmut2.c > $X/drvc2.txt 2>&1 && { echo "FAIL: control: the driver text check passes with a write to OFFS_EEM_S"; exit 1; }
echo "  control: the same check on a copy that writes 1 to OFFS_EEM_S fails ($(tail -1 $X/drvc2.txt))"
# --- the EEM source: the nominal table still a const parameter read once (28e's check), no pointer casts; eem=2 is no longer a no-op
srcchk() {
	test "$(grep -c -E '\(\*nominal\)|nominal\[' $1)" = 2 && grep -q '^		   const u16 (\*nominal)\[4\])$' $1 \
		&& grep -q '^			const u16 \*row = nominal\[d \* EEM_NR_FREQ + i\];$' $1 && ! grep -E -q '\((u16|void|u8|u32) \*\)' $1 \
		&& ! grep -q 'not built into this image' $1
}
srcchk $K/$CPD/mediatek-cpufreq-mcupm-eem.c && echo "EEM source: the table parameter is const u16 (*)[4], used once, read into a const row pointer; no pointer casts; the 28e 'eem=2 not built in' note is gone" \
	|| { echo "FAIL: EEM source use of the nominal table"; exit 1; }
git -C $K show $B28E:$CPD/mediatek-cpufreq-mcupm-eem.c > $X/eem28e.c
srcchk $X/eem28e.c && { echo "FAIL: control: the source check passes on 28e's EEM file (which still has the note)"; exit 1; }
echo "  control: the same source check on 28e's EEM file fails (it still treats eem=2 as 1)"
# --- fragment: 28e's CONFIG lines with marker firstboot28a and eem=2, nothing else
fragchk() {
	test "$(git -C $K show $B28E:arch/arm64/configs/rp4pro_28e.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 /rp4pro=firstboot28a mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 /')" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_28a.config > $X/frag28a
fragchk $X/frag28a && echo "rp4pro_28a.config: rp4pro_28e.config's CONFIG lines with the marker firstboot28a and eem=1 -> eem=2, nothing else" || { echo "FAIL: rp4pro_28a.config"; exit 1; }
sed 's/mediatek_cpufreq_mcupm.eem=2 /mediatek_cpufreq_mcupm.eem=1 /' $X/frag28a > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with eem=1"; exit 1; }
echo "  control: the same fragment check on a copy with eem=1 fails"
PD=$P/kernel/rp4pro-boot/patches-run23/28a
test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B28E..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
echo "exported series $PD = the 2 commits (patch-id)"
# --- controls: image 28e and its saved build
(cd $R && sha256sum -c --quiet ctl-28e.sha256) || { echo "FAIL: ctl-28e.sha256"; exit 1; }
(cd $R/ctl-28e-builtin && sha256sum -c --quiet ../ctl-28e-builtin.sha256) || { echo "FAIL: ctl-28e-builtin"; exit 1; }
(cd $R/ctl-28e-ko && sha256sum -c --quiet ../ctl-28e-ko.sha256) || { echo "FAIL: ctl-28e-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$R28E.tar.gz.sha256) || { echo "FAIL: 28e tarball"; exit 1; }
test "$(cut -d' ' -f1 $R/mods/rp4pro-mods-$R28E.tar.gz.sha256)" = 0c398d3e8009cd701106e73d53af4a5f4b33333acc5b1fe1051a3dddec5ba77e || { echo "FAIL: 28e tarball is not 0c398d3e"; exit 1; }
test "$(sha256sum $R/boot-rp4pro-28e.img | cut -d' ' -f1)" = 721b2d383b8737a0fa5ae8c04d4ee1467bc5ff9e2c5fde4389be1be7ec010d30 || { echo "FAIL: boot-rp4pro-28e.img is not 721b2d38"; exit 1; }
gzip -dc $R/Image-28e.gz | cmp - $R/ctl-28e-Image || { echo "FAIL: ctl-28e-Image is not image 28e's kernel"; exit 1; }
echo "controls: boot-rp4pro-28e.img 721b2d38 and its tarball 0c398d3e unchanged; ctl-28e.sha256, ctl-28e-builtin.sha256 ($(wc -l < $R/ctl-28e-builtin.sha256) files), ctl-28e-ko.sha256 ($(wc -l < $R/ctl-28e-ko.sha256) modules) verify; ctl-28e-Image = image 28e's kernel (Image-28e.gz)"
# --- configuration: 28e's + the intended lines
cat > $X/cfg28a.py <<'PYC'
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
o, n = 'rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 ', 'rp4pro=firstboot28a mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 '
if a['CONFIG_CMDLINE'].count(o) != 1 or a['CONFIG_CMDLINE'].replace(o, n) != b['CONFIG_CMDLINE']:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond firstboot28e -> firstboot28a and eem=1 -> eem=2')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-28e.cpio"', '/initramfs-28a.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-28e -> -28a.cpio')
print('.config = %s (%d symbols) except CONFIG_CMDLINE (firstboot28e -> firstboot28a, eem=1 -> eem=2) and CONFIG_INITRAMFS_SOURCE (initramfs-28e -> -28a.cpio); no symbol added or removed' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg28a.py $R/ctl-28e.config $O/.config || exit 1
python3 -I $X/cfg28a.py $R/ctl-28s.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 28s's config"; exit 1; }
echo "  control: the same config check against ctl-28s.config (image 28) fails ($(cat $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot28a mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 /rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 /')" = "$(strings $R/ctl-28e-Image | grep 'rp4pro=firstboot28e ' | head -1)" \
	&& echo "Image cmdline = image 28e's with only the marker changed and eem=1 -> eem=2" || { echo "FAIL: cmdline differs from 28e's beyond marker + eem"; exit 1; }
test "$(echo "$CL" | grep -o 'mediatek_cpufreq_mcupm.eem=[0-9]*' | tr '\n' ' ')" = "mediatek_cpufreq_mcupm.eem=2 " || { echo "FAIL: eem on the cmdline is not exactly once =2"; exit 1; }
mkdir $X/cpio28e && (cd $X/cpio28e && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-28e.cpio)
DC=$(diff -rq $X/cpio28e $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio28e/init and $X/cpio/init differ;" && test "$(diff $X/cpio28e/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio28e/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(28e|28a)' \
	&& echo "embedded cpio = image 28e's except /init's two VARIANT lines (28e -> 28a)" || { echo "FAIL: cpio differs from 28e's: $DC"; exit 1; }
# --- device tree: byte-identical to 28e's (= 28's); the svs node still disabled
B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
cmp $B $R/ctl-28e-board.dtb && cmp $B $R/ctl-28-board.dtb && echo "board dtb byte-identical to 28e's and 28's" || { echo "FAIL: board dtb differs from 28e's"; exit 1; }
cmp -s $R/ctl-27-board.dtb $B && { echo "FAIL: control assumption: 27's dtb equals this one"; exit 1; }
echo "  control: ctl-27-board.dtb differs (the compare can fail)"
svschk() {
	local SV
	SV=$(awk '/svs@11278c00 \{/{f=1} f{print} f&&/\};/{exit}' $1)
	echo "$SV" | grep -q 'compatible = "mediatek,mt6893-svs"' && echo "$SV" | grep -q 'status = "disabled"' && echo "$SV" | grep -q 'reg = <0x00 0x11278c00 0x00 0x400>'
}
svschk $DTS && echo "embedded dtb: svs@11278c00 status disabled: mtk-svs does not bind" || { echo "FAIL: svs node"; exit 1; }
awk '/svs@11278c00 \{/{f=1} {if (f && /status = "disabled"/) {sub(/"disabled"/, "\"okay\""); f=0}; print}' $DTS > $X/svsmut.dts
svschk $X/svsmut.dts && { echo "FAIL: control: the svs check passes with status okay"; exit 1; }
echo "  control: the same svs check on a copy of the dts with the node set okay fails"
. $R/check28a-objs.sh
echo "28a: image 28e + the apply step (both cpufreq objects); every other object, the dtb and the modules = 28e's"
