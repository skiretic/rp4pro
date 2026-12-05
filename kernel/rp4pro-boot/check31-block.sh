# check31-block.sh: the 31 block of check31.sh (sourced inside "if [ $Z31 = 1 ]"; uses V R P K O X REL BI DTS CL TB and
# simd_count from check31.sh).
# 31 = image 30 + the SVS/EEM code of 28e + 28a (cherry-picks of cd61f702f, 63dd92aaa) + the image-31 rule change (100 mV rule ->
# 200 mV nonsense bound, LIMITVALS line INFO) + marker firstboot31 with mediatek_cpufreq_mcupm.eem=2.  Base = the 30s build
# (rp4pro-boot30 built in the same tree wt-31 and obj dir obj-31; ctl-30s-*, saved by save-ctl-30s.sh), so objects compare byte
# for byte; 30s itself is compared with image 30's build (obj-chg, read only).  The two cpufreq objects are compared with image
# 28a's (obj-svs, read only, copied once to ctl-28a-cpufreq/).  Every new test below is also run once on something that must
# fail it.
B30=rp4pro-boot30; B28A=rp4pro-boot28a; CPD=drivers/cpufreq
NEO=$CPD/mediatek-cpufreq-mcupm-eem.o; MCO=$CPD/mediatek-cpufreq-mcupm.o
FE=$CPD/mediatek-cpufreq-mcupm-eem.c; FH=$CPD/mediatek-cpufreq-mcupm-eem.h; FD=$CPD/mediatek-cpufreq-mcupm.c
S1="cpufreq: mediatek-mcupm: SVS/EEM INIT02 per DVFS domain, compute and log only (rp4pro local)"
S2="cpufreq: mediatek-mcupm: SVS/EEM apply at DVFS start with eem=2 (rp4pro local)"
S3="cpufreq: mediatek-mcupm: SVS/EEM apply rules of image 31 (200 mV sanity bound, LIMITVALS line informational) (rp4pro local)"
S4="arm64: configs: rp4pro: marker firstboot31 (30 + SVS/EEM applied at DVFS start, eem=2, vendor-like rules)"
R30=$(cat rel-30.txt)
for r in 26 26z 27 27z 28 28e 28a 28w 29 29i 30; do
	test -s rel-$r.txt || continue
	test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 31 release equals image $r's"; exit 1; }
done
test "$(cat rel-30s.txt)" = "$R30" || { echo "FAIL: the 30s baseline release is not image 30's"; exit 1; }
test "$(git -C $K branch --show-current)" = rp4pro-boot31 || { echo "FAIL: $K is not on rp4pro-boot31"; exit 1; }
test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
H=$(git -C $K rev-parse --short=12 HEAD)
case "$REL" in *-g$H) echo "31 release = HEAD of rp4pro-boot31 ($H), differs from 26..30's, 28e's, 28a's, 28w's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
test "$(git -C $K rev-parse $B30)" = "$(git -C $K rev-parse a07b446cc)" && test "$(git -C $K rev-parse $B28A)" = "$(git -C $K rev-parse dd9846c83)" \
	|| { echo "FAIL: rp4pro-boot30 / rp4pro-boot28a moved"; exit 1; }
# --- branch = 30 + the two picks (same patch as cd61f702f / 63dd92aaa) + the rule commit + the marker, each touching only its files
pid() { git -C $K show $1 | git patch-id --stable | cut -d' ' -f1; }
brchk31() {
	local b=$1 n
	n=$(git -C $K rev-list --count $b..HEAD)
	test "$n" = 4 || { echo "HEAD is $b + $n commits, not + 4"; return 1; }
	test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
	test "$(git -C $K diff --name-only HEAD~4 HEAD~3 | LC_ALL=C sort | tr '\n' ' ')" = "$CPD/Makefile $FE $FH $FD " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~4 HEAD~3 | tr '\n' ' ')"; return 1; }
	test "$(git -C $K diff --name-only HEAD~3 HEAD~2 | LC_ALL=C sort | tr '\n' ' ')" = "$FE $FH $FD " || { echo "commit 2 touches other files"; return 1; }
	test "$(git -C $K diff --name-only HEAD~2 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$FE $FH $FD " || { echo "commit 3 touches other files"; return 1; }
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_31.config || { echo "commit 4 is not the marker fragment alone"; return 1; }
	test "$(git -C $K log -1 --format=%s HEAD~3)" = "$S1" && test "$(git -C $K log -1 --format=%s HEAD~2)" = "$S2" \
		&& test "$(git -C $K log -1 --format=%s HEAD~1)" = "$S3" && test "$(git -C $K log -1 --format=%s HEAD)" = "$S4" || { echo "commit subjects differ"; return 1; }
	test "$(pid HEAD~3)" = "$(pid cd61f702f)" && test "$(pid HEAD~2)" = "$(pid 63dd92aaa)" || { echo "the picks are not the 28e / 28a code commits (patch-id)"; return 1; }
	echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~3) (= 28e cd61f702f by patch-id) + $(git -C $K rev-parse --short=9 HEAD~2) (= 28a 63dd92aaa by patch-id) + $(git -C $K rev-parse --short=9 HEAD~1) (rule change) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_31.config)"
}
BR=$(brchk31 $B30) || { echo "FAIL: branch: $BR"; exit 1; }
echo "branch: $BR; $(git -C $K diff --stat $B30 HEAD | tail -1 | sed 's/^ *//')"
BR=$(brchk31 rp4pro-boot29i) && { echo "FAIL: control: the branch check passes with base rp4pro-boot29i"; exit 1; }
echo "  control: the same branch check with base rp4pro-boot29i fails ($BR)"
MD=$(git -C $K diff -U0 $B30 HEAD -- $CPD/Makefile | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
test "$MD" = "+obj-\$(CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM)	+= mediatek-cpufreq-mcupm-eem.o" && echo "Makefile: one added line ($MD), nothing removed" || { echo "FAIL: Makefile diff: $MD"; exit 1; }
git -C $K diff --quiet $B30 HEAD -- arch/arm64/boot/dts drivers/power drivers/soc drivers/thermal || { echo "FAIL: DT / power / soc / thermal sources changed"; exit 1; }
echo "DT, power-supply, soc and thermal sources unchanged from 30"
# --- source: the three cpufreq files = 28a's except the rule lines.  Code (comments stripped, blank lines dropped) of 31 vs 28a
# must differ by exactly the list below; comment changes are free.  Then the 28a invariants carry over (check28a.sh proved them
# on 28a's text: no write to OFFS_EEM_S, opp_tbl set only in mcupm_eem_apply, table / CSRAM / start / mailbox functions = 28e's).
cat > $X/src31.py <<'PYS'
import difflib, re, sys
# src31.py <28a eem.c> <31 eem.c> <28a eem.h> <31 eem.h> <28a driver.c> <31 driver.c>
def code(p):
    t = open(p).read()
    t = re.sub(r'/\*.*?\*/', lambda m: '\n' * m.group(0).count('\n'), t, flags=re.S)
    t = re.sub(r'//[^\n]*', '', t)
    return [re.sub(r'\s+', ' ', l).strip() for l in t.split('\n') if l.strip()]
def cdiff(a, b):
    out = []
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if op == 'equal':
            continue
        out += ['-' + l for l in a[i1:i2]] + ['+' + l for l in b[j1:j2]]
    return out
WANT_E = ['-#define MAX_DROP_STEPS 16', '+#define MAX_DROP_STEPS 32',
          '+#define EEM_INFOS 8',
          '+int ninfo;', '+char info[EEM_INFOS][144];',
          '+static void __printf(2, 3) eem_info(struct device *dev, const char *fmt, ...)', '+{', '+char buf[128];', '+va_list ap;',
          '+va_start(ap, fmt);', '+vsnprintf(buf, sizeof(buf), fmt, ap);', '+va_end(ap);', '+dev_info(dev, "eem: INFO %s\\n", buf);',
          '+if (E.ninfo < EEM_INFOS)', '+snprintf(E.info[E.ninfo++], sizeof(E.info[0]), "INFO %s", buf);', '+}',
          '-eem_note(dev, false, "%s seg%d VDESIGN30 0x%08x at a LIMITVALS bound",',
          '+eem_info(dev, "%s seg%d VDESIGN30 0x%08x byte at/past LIMITVALS VMIN/VMAX (not a bound, no effect on apply)",',
          '-return "an effective voltage more than 100 mV under nominal";', '+return "an effective voltage more than 200 mV under nominal";',
          '-if (notes)', '+if (notes) {', '+for (i = 0; i < E.ninfo; i++)', '+eem_out(s, dev, "%s", E.info[i]);', '+}']
WANT_D = ['-#define EEM_MAX_DROP_STEPS 16', '+#define EEM_MAX_DROP_STEPS 32']
ea, eb, ha, hb, da, db = (code(p) for p in sys.argv[1:7])
ge, gh, gd = cdiff(ea, eb), cdiff(ha, hb), cdiff(da, db)
if sorted(ge) != sorted(WANT_E):
    sys.exit('FAIL: source: EEM object code vs 28a: extra %r, missing %r' % ([x for x in ge if x not in WANT_E][:4], [x for x in WANT_E if x not in ge][:4]))
if gh:
    sys.exit('FAIL: source: EEM header code differs from 28a: %r' % gh[:4])
if gd != WANT_D:
    sys.exit('FAIL: source: driver code vs 28a: %r' % gd[:6])
# the LIMITVALS condition is followed by eem_info (INFO), the old WARN text is gone; MAX_DROP_STEPS used in eem_clamp (twice) and
# in eem_apply_refusal; the driver's EEM_MAX_DROP_STEPS used in eem_tbl_check only
t = '\n'.join(eb)
if 'if (v_hi <= VMIN_EEM || v_lo <= VMIN_EEM || v_hi >= VMAX_EEM)\neem_info(dev,' not in t or 'at a LIMITVALS bound' in t:
    sys.exit('FAIL: source: the LIMITVALS line is not an eem_info() call')
if t.count('MAX_DROP_STEPS') != 5 or '\n'.join(db).count('EEM_MAX_DROP_STEPS') != 2:
    sys.exit('FAIL: source: MAX_DROP_STEPS uses %d (EEM) / %d (driver)' % (t.count('MAX_DROP_STEPS'), '\n'.join(db).count('EEM_MAX_DROP_STEPS')))
if 'E.nnotes++' not in t or t.count('E.nnotes') != 4 or 'E.ninfo++' not in t:
    sys.exit('FAIL: source: nnotes / ninfo use changed')
print('source vs 28a: EEM object code = 28a\'s + exactly %d code-line changes (MAX_DROP_STEPS 16 -> 32 = 200 mV; eem_info() INFO lines kept apart '
      'from the blocking notes; the LIMITVALS line through eem_info; the refusal text 100 -> 200 mV; INFO lines in the debugfs report); '
      'header: comments only; driver code = 28a\'s except EEM_MAX_DROP_STEPS 16 -> 32 (200 mV)' % len(ge))
PYS
for f in $FE $FH $FD; do git -C $K show $B28A:$f > $X/a28-$(basename $f); git -C $K show HEAD:$f > $X/b31-$(basename $f); done
python3 -I $X/src31.py $X/a28-mediatek-cpufreq-mcupm-eem.c $X/b31-mediatek-cpufreq-mcupm-eem.c $X/a28-mediatek-cpufreq-mcupm-eem.h $X/b31-mediatek-cpufreq-mcupm-eem.h \
	$X/a28-mediatek-cpufreq-mcupm.c $X/b31-mediatek-cpufreq-mcupm.c || exit 1
sed 's/^#define FLOOR_STEPS\t\t96/#define FLOOR_STEPS\t\t88/' $X/b31-mediatek-cpufreq-mcupm-eem.c > $X/srcmut1.c
cmp -s $X/srcmut1.c $X/b31-mediatek-cpufreq-mcupm-eem.c && { echo "FAIL: source control 1 changed nothing"; exit 1; }
python3 -I $X/src31.py $X/a28-mediatek-cpufreq-mcupm-eem.c $X/srcmut1.c $X/a28-mediatek-cpufreq-mcupm-eem.h $X/b31-mediatek-cpufreq-mcupm-eem.h \
	$X/a28-mediatek-cpufreq-mcupm.c $X/b31-mediatek-cpufreq-mcupm.c > $X/srcc1.txt 2>&1 && { echo "FAIL: control: the source check passes with the floor at 550 mV"; exit 1; }
echo "  control: the same source check with FLOOR_STEPS 96 -> 88 (550 mV) in a copy fails ($(cut -c1-120 $X/srcc1.txt))"
sed 's/^\t\tdm->guard = (!dm->temp_ok || dm->temp_mc <= COLD_MC) ?$/\t\tdm->guard = (dm->temp_mc <= COLD_MC) ?/' $X/b31-mediatek-cpufreq-mcupm-eem.c > $X/srcmut2.c
cmp -s $X/srcmut2.c $X/b31-mediatek-cpufreq-mcupm-eem.c && { echo "FAIL: source control 2 changed nothing"; exit 1; }
python3 -I $X/src31.py $X/a28-mediatek-cpufreq-mcupm-eem.c $X/srcmut2.c $X/a28-mediatek-cpufreq-mcupm-eem.h $X/b31-mediatek-cpufreq-mcupm-eem.h \
	$X/a28-mediatek-cpufreq-mcupm.c $X/b31-mediatek-cpufreq-mcupm.c > $X/srcc2.txt 2>&1 && { echo "FAIL: control: the source check passes with the unreadable-zone +8 removed"; exit 1; }
echo "  control: the same source check with the 'zone unreadable = +8' term removed in a copy fails"
sed 's/if (v\[k\] > nom || v\[k\] + EEM_MAX_DROP_STEPS < nom ||/if (v[k] > nom ||/' $X/b31-mediatek-cpufreq-mcupm.c > $X/srcmut3.c
cmp -s $X/srcmut3.c $X/b31-mediatek-cpufreq-mcupm.c && { echo "FAIL: source control 3 changed nothing"; exit 1; }
python3 -I $X/src31.py $X/a28-mediatek-cpufreq-mcupm-eem.c $X/b31-mediatek-cpufreq-mcupm-eem.c $X/a28-mediatek-cpufreq-mcupm-eem.h $X/b31-mediatek-cpufreq-mcupm-eem.h \
	$X/a28-mediatek-cpufreq-mcupm.c $X/srcmut3.c > $X/srcc3.txt 2>&1 && { echo "FAIL: control: the source check passes with the driver's 200 mV bound removed"; exit 1; }
echo "  control: the same source check with the driver's 200 mV bound removed in a copy fails"
# --- fragment: 30's CONFIG lines with the marker firstboot31 and eem=2 after the mode, nothing else
fragchk() {
	test "$(git -C $K show $B30:arch/arm64/configs/rp4pro_30.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot30 mediatek_cpufreq_mcupm.mode=1 /rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 /')" = "$(grep '^CONFIG_' $1)"
}
git -C $K show HEAD:arch/arm64/configs/rp4pro_31.config > $X/frag31
fragchk $X/frag31 && echo "rp4pro_31.config: rp4pro_30.config's CONFIG lines with the marker firstboot31 and mediatek_cpufreq_mcupm.eem=2 after the mode, nothing else" || { echo "FAIL: rp4pro_31.config"; exit 1; }
sed 's/mediatek_cpufreq_mcupm.eem=2 /mediatek_cpufreq_mcupm.eem=1 /' $X/frag31 > $X/fragmut
fragchk $X/fragmut && { echo "FAIL: control: the fragment check passes with eem=1"; exit 1; }
echo "  control: the same fragment check on a copy with eem=1 fails"
PD=$P/kernel/rp4pro-boot/patches-run23/31
test "$(ls $PD/*.patch | wc -l)" = 4 || { echo "FAIL: $PD does not hold 4 patches"; exit 1; }
i=0
for c in $(git -C $K rev-list --reverse $B30..HEAD); do
	i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
	test "$(pid $c)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
done
echo "exported series $PD = the 4 commits (patch-id)"
for f in $FE $FH $FD; do cmp -s $K/$f $P/kernel/rp4pro-boot/31/$(basename $f) || { echo "FAIL: repo copy kernel/rp4pro-boot/31/$(basename $f) != committed"; exit 1; }; done
echo "repo copies kernel/rp4pro-boot/31/{$(basename $FE),$(basename $FH),$(basename $FD)} = the committed files"
# --- controls: image 30 and its same-tree baseline 30s; image 28a and its cpufreq objects
test "$(sha256sum $R/boot-rp4pro-30.img | cut -d' ' -f1)" = e8f60180a951c23f562ef8753c2f94791912f03a711ee9467be807bf6256d434 || { echo "FAIL: boot-rp4pro-30.img is not e8f60180"; exit 1; }
(cd $R && sha256sum -c --quiet ctl-30s.sha256) || { echo "FAIL: ctl-30s.sha256"; exit 1; }
(cd $R/ctl-30s-builtin && sha256sum -c --quiet ../ctl-30s-builtin.sha256) || { echo "FAIL: ctl-30s-builtin"; exit 1; }
(cd $R/ctl-30s-ko && sha256sum -c --quiet ../ctl-30s-ko.sha256) || { echo "FAIL: ctl-30s-ko"; exit 1; }
(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$R30.tar.gz.sha256) && test "$(cut -d' ' -f1 $R/mods/rp4pro-mods-$R30.tar.gz.sha256)" = e7fef9c1586a64e563031f252f5641086c6c9f5f196fc2552d46ff86df95347d \
	|| { echo "FAIL: 30 tarball is not e7fef9c1"; exit 1; }
OC=$R/obj-chg
test "$(cat $OC/include/config/kernel.release)" = "$R30" && gzip -dc $R/Image-30.gz | cmp -s - $OC/arch/arm64/boot/Image || { echo "FAIL: obj-chg no longer holds image 30 (read-only reference)"; exit 1; }
gzip -dc $R/Image-30.gz | cmp -s - $R/ctl-30s-Image && echo "30s Image = image 30's kernel (Image-30.gz) byte for byte" || echo "note: 30s Image differs from Image-30.gz (build timestamp); objects compared below"
cmp $R/ctl-30s-board.dtb $OC/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb && cmp $R/ctl-30s-modules.builtin.modinfo $OC/modules.builtin.modinfo \
	&& test "$(grep -v INITRAMFS_SOURCE $R/ctl-30s.config)" = "$(grep -v INITRAMFS_SOURCE $OC/.config)" \
	&& cmp -s $R/ctl-30s-vmlinux.a.list <(cd $OC && ar t vmlinux.a) || { echo "FAIL: 30s baseline dtb / builtin modinfo / config / member list differ from image 30's (obj-chg)"; exit 1; }
test "$(sha256sum $R/boot-rp4pro-28a.img | cut -d' ' -f1)" = cf56494d7fc1c71eedfc15967352dcd6db028d28d4074973a4cd69c6510028de || { echo "FAIL: boot-rp4pro-28a.img is not cf56494d"; exit 1; }
(cd $R/ctl-28a-cpufreq && sha256sum -c --quiet ../ctl-28a-cpufreq.sha256) && test "$(wc -l < $R/ctl-28a-cpufreq.sha256)" = 5 || { echo "FAIL: ctl-28a-cpufreq"; exit 1; }
grep -q -- '-mgeneral-regs-only' $R/ctl-28a-cpufreq/.mediatek-cpufreq-mcupm-eem.o.cmd && test "$(cat $R/ctl-28a-cpufreq/release)" = "$(cat rel-28a.txt)" || { echo "FAIL: ctl-28a-cpufreq is not 28a's"; exit 1; }
echo "controls: boot-rp4pro-30.img e8f60180, 30's tarball e7fef9c1, ctl-30s.sha256, ctl-30s-builtin.sha256 ($(wc -l < $R/ctl-30s-builtin.sha256) files), ctl-30s-ko.sha256 ($(wc -l < $R/ctl-30s-ko.sha256) modules) verify; 30s = image 30 (obj-chg, read only) in release, board dtb, builtin modinfo, .config (cpio path aside) and member list; boot-rp4pro-28a.img cf56494d; ctl-28a-cpufreq (28a's two cpufreq objects + .cmd, copied read-only from obj-svs at release $(cat rel-28a.txt)) verify"
# --- configuration: 30s's + the intended lines
cat > $X/cfg31.py <<'PYC'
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
o, n = 'rp4pro=firstboot30 mediatek_cpufreq_mcupm.mode=1 ', 'rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 '
if a['CONFIG_CMDLINE'].count(o) != 1 or a['CONFIG_CMDLINE'].replace(o, n) != b['CONFIG_CMDLINE']:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond firstboot30 -> firstboot31 and + eem=2')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-30.cpio"', '/initramfs-31.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-30 -> -31.cpio')
for k in ('CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM', 'CONFIG_CHARGER_RP4PRO_SGM41513', 'CONFIG_MTK_MCUPM_LP', 'CONFIG_MTK_SVS'):
    if b.get(k) != k + '=y':
        sys.exit('FAIL: config: %s is %r' % (k, b.get(k)))
print('.config = %s (%d symbols) except CONFIG_CMDLINE (firstboot30 -> firstboot31, + eem=2) and CONFIG_INITRAMFS_SOURCE (initramfs-30 -> -31.cpio); no symbol added or removed; MCUPM cpufreq, SGM41513 guard, MCUPM_LP, MTK_SVS =y as in 30' % (sys.argv[1].split('/')[-1], len(a)))
PYC
python3 -I $X/cfg31.py $R/ctl-30s.config $O/.config || exit 1
python3 -I $X/cfg31.py $R/ctl-29is.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 29is's config"; exit 1; }
echo "  control: the same config check against ctl-29is.config (image 29i) fails ($(cut -c1-120 $X/cfgc.txt))"
test "$(echo "$CL" | sed 's/rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 /rp4pro=firstboot30 mediatek_cpufreq_mcupm.mode=1 /')" = "$(strings $R/ctl-30s-Image | grep 'rp4pro=firstboot30 ' | head -1)" \
	&& echo "Image cmdline = image 30's with only the marker changed and eem=2 added after the mode" || { echo "FAIL: cmdline differs from 30's beyond marker + eem"; exit 1; }
test "$(echo "$CL" | grep -o 'mediatek_cpufreq_mcupm.eem=[0-9]*' | tr '\n' ' ')" = "mediatek_cpufreq_mcupm.eem=2 " || { echo "FAIL: eem on the cmdline is not exactly once =2"; exit 1; }
test "$(echo "$CL" | sed 's/eem=2 /eem=1 /' | grep -o 'mediatek_cpufreq_mcupm.eem=[0-9]*' | tr '\n' ' ')" = "mediatek_cpufreq_mcupm.eem=2 " && { echo "FAIL: control: eem test passes with eem=1"; exit 1; }
echo "  control: the same eem test on the cmdline with eem=1 fails"
mkdir $X/cpio30 && (cd $X/cpio30 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-30.cpio)
DC=$(diff -rq $X/cpio30 $X/cpio | tr '\n' ';')
test "$DC" = "Files $X/cpio30/init and $X/cpio/init differ;" && test "$(diff $X/cpio30/init $X/cpio/init | grep -c '^[<>]')" = 4 \
	&& ! diff $X/cpio30/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(30|31)' \
	&& echo "embedded cpio = image 30's except /init's two VARIANT lines (30 -> 31)" || { echo "FAIL: cpio differs from 30's: $DC"; exit 1; }
# --- device tree: byte-identical to 30's; the svs node still disabled (mtk-svs never binds)
B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
cmp $B $R/ctl-30s-board.dtb && cmp $B $OC/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb && echo "board dtb byte-identical to 30s's and image 30's" || { echo "FAIL: board dtb differs from 30's"; exit 1; }
cmp -s $R/ctl-29is-board.dtb $B && { echo "FAIL: control assumption: 29i's dtb equals this one"; exit 1; }
echo "  control: ctl-29is-board.dtb differs (the compare can fail)"
svschk() {
	local SV
	SV=$(awk '/svs@11278c00 \{/{f=1} f{print} f&&/\};/{exit}' $1)
	echo "$SV" | grep -q 'compatible = "mediatek,mt6893-svs"' && echo "$SV" | grep -q 'status = "disabled"' && echo "$SV" | grep -q 'reg = <0x00 0x11278c00 0x00 0x400>'
}
svschk $DTS && echo "embedded dtb: svs@11278c00 status disabled: mtk-svs does not bind" || { echo "FAIL: svs node"; exit 1; }
awk '/svs@11278c00 \{/{f=1} {if (f && /status = "disabled"/) {sub(/"disabled"/, "\"okay\""); f=0}; print}' $DTS > $X/svsmut.dts
svschk $X/svsmut.dts && { echo "FAIL: control: the svs check passes with status okay"; exit 1; }
echo "  control: the same svs check on a copy of the dts with the node set okay fails"
. $R/check31-objs.sh
echo "31: image 30 + the SVS/EEM code of 28e/28a with the image-31 rules (the EEM object and the driver object); every other object, the dtb and the modules = 30's"
