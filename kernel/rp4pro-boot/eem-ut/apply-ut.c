/*
 * apply-ut.c: host test of the 28a apply/fallback logic (built by apply-ut.sh from the kernel source).
 * Each case states whether the apply must be REFUSED (nominal table) or ACCEPTED.
 */
#include "stub.h"
#include <stdlib.h>
static void eem_fail_dom(struct device *dev, int d, const char *fmt, ...);
#include "extracted.c"
static void eem_fail_dom(struct device *dev, int d, const char *fmt, ...)
{ va_list ap; va_start(ap, fmt); vsnprintf(E.d[d].why, sizeof(E.d[d].why), fmt, ap); va_end(ap); E.d[d].ok = false; E.nnotes++; }
static int bad;
/* a clean eem=2 run: devinfo + hw ok, segments split, nominal copied */
static void setup(int eemv)
{
	memset(&E, 0, sizeof(E)); E.ran = true; E.eem = eemv; E.devinfo_ok = true; E.hw_ok = true;
	for (int d = 0; d < 4; d++) for (int i = 0; i < 16; i++) {
		E.d[d].mhz[i] = fy_26g26g[d * 16 + i][0]; E.d[d].nom[i] = fy_26g26g[d * 16 + i][1]; E.d[d].eff[i] = E.d[d].nom[i]; }
	for (int d = 0; d < 4; d++) eem_segments(d);
}
/* fake INIT02 as eem_init02_det: v_hi/v_lo per segment (EEM units), then the clamp */
static void fake(int d, const u8 hi[3], const u8 lo[3], int guard)
{
	struct eem_dom *dm = &E.d[d]; const struct eem_det_cfg *c = &eem_cfg[d];
	dm->tried = true;
	for (int s = c->nsegs - 1; s >= 0; s--) { struct eem_seg_res *r = &dm->seg[s]; if (!r->used) continue;
		u32 vh = hi[s], vl = lo[s]; if (vh < vl) vh = vl; dm->raw[r->str] = vh; dm->raw[r->end] = vl;
		for (int i = r->str + 1; i < r->end; i++) dm->raw[i] = eem_interp(dm->pct[r->str], dm->pct[r->end], vh, vl, dm->pct[i]); }
	if (c->copy14) dm->raw[15] = dm->raw[14];
	dm->ok = true; dm->guard = guard; eem_clamp(NULL, d);
}
/* plausible results, nominal minus ~30-60 mV (same as eem-ut T1) */
static const u8 hiLL[3] = {0x5a, 0x48, 0}, loLL[3] = {0x4b, 0x22, 0};
static const u8 hiL[3] = {0, 0x63, 0x4a}, loL[3] = {0, 0x50, 0x1c};
static const u8 hiB[3] = {0, 0x63, 0x4c}, loB[3] = {0, 0x52, 0x1c};
static const u8 hiC[3] = {0x5a, 0x55, 0x48}, loC[3] = {0x57, 0x4d, 0x22};
static void good(int eemv) { setup(eemv); fake(0, hiLL, loLL, 3); fake(1, hiL, loL, 3); fake(2, hiB, loB, 3); fake(3, hiC, loC, 3); }
/* the whole decision as the driver makes it: EEM offer, then the driver's own check */
static const char *decide(u16 *out)
{
	u16 v[64]; const char *why = mcupm_eem_effective(v);
	for (int k = 0; k < 64; k++) out[k] = fy_26g26g[k][1];
	if (why) return why;
	int k = eem_tbl_check(v);
	if (k >= 0) return "driver check";
	memcpy(out, v, sizeof(v));
	return NULL;
}
static int is_nominal(const u16 *t) { for (int k = 0; k < 64; k++) if (t[k] != fy_26g26g[k][1]) return 0; return 1; }
static void expect(const char *name, int accept)
{
	u16 t[64]; const char *why = decide(t);
	int ok = accept ? (!why && !is_nominal(t)) : (why && is_nominal(t));
	printf("%-58s %s: %s%s%s\n", name, accept ? "ACCEPT expected" : "REFUSE expected", why ? "refused (" : "accepted",
	       why ? why : "", why ? ")" : "");
	printf("    -> %s\n", ok ? "pass" : "FAIL");
	bad |= !ok;
}
/* only the driver's check (input the EEM object would never offer): must return the index */
static void expect_drv(const char *name, int k, int dv)
{
	u16 v[64]; good(2); if (mcupm_eem_effective(v)) { printf("%s: setup refused\n", name); bad |= 1; return; }
	v[k] = (u16)(v[k] + dv);
	int r = eem_tbl_check(v);
	printf("%-58s driver check returns %d (expect %d) -> %s\n", name, r, k, r == k ? "pass" : "FAIL");
	bad |= r != k;
}
int main(void)
{
	u16 t[64];
	/* U1: plausible result, eem=2: accepted; every applied value inside the rules */
	good(2); expect("U1 plausible, eem=2", 1);
	decide(t);
	for (int d = 0; d < 4; d++) { int mx = 0; for (int i = 0; i < 16; i++) { int k = d * 16 + i;
		if (t[k] > fy_26g26g[k][1] || t[k] + 16 < fy_26g26g[k][1] || t[k] < 96 || (i && t[k] > t[k - 1])) bad |= 1;
		if (t[k] != E.d[d].eff[i]) bad |= 1; /* applied == logged effective */
		mx = mx > fy_26g26g[k][1] - t[k] ? mx : fy_26g26g[k][1] - t[k]; }
		printf("    %s applied = logged effective, largest drop %d uV\n", eem_cfg[d].name, mx * 6250); }
	/* U2: same numbers, eem=1 */
	good(1); expect("U2 plausible, eem=1 (log only)", 0);
	/* U3: one domain 150 mV low (FALLBACK in eem_clamp) */
	good(2); { u8 h[3] = {0, 0x40, 0x30}, l[3] = {0, 0x38, 0x1c}; fake(2, h, l, 3); } expect("U3 B 150 mV low -> FALLBACK", 0);
	/* U4: a WARN line only (e.g. LIMITVALS bound), numbers fine */
	good(2); E.nnotes = 1; expect("U4 one WARN line, numbers fine", 0);
	/* U5: global fallback reason */
	good(2); strcpy(E.why, "Picachu words differ"); expect("U5 global FALLBACK", 0);
	/* U6: one domain never ran (timeout skip) */
	good(2); E.d[3].tried = false; expect("U6 CCI not run", 0);
	/* U7: guard 2 steps */
	good(2); E.d[0].guard = 2; expect("U7 guard < 3 steps", 0);
	/* U8: tampered effective values after the clamp, one per rule */
	good(2); E.d[1].eff[3] = E.d[1].nom[3] + 1; expect("U8a eff above nominal", 0);
	good(2); E.d[1].eff[3] = E.d[1].nom[3] - 17; expect("U8b eff 106 mV under nominal", 0);
	good(2); E.d[0].eff[15] = 95; E.d[0].nom[15] = 104; expect("U8c eff under 600 mV", 0);
	good(2); E.d[3].eff[1] = E.d[3].eff[0] + 1; printf("    (CCI OPP0 eff %u, OPP1 set to %u, nominal %u)\n", E.d[3].eff[0], E.d[3].eff[1], E.d[3].nom[1]); expect("U8d eff rising (CCI OPP1 over OPP0, still <= nominal)", 0);
	good(2); E.d[3].eff[5] = (u16)(E.d[3].eff[5] - 1); expect("U8e eff under raw + guard", 0);
	good(2); E.d[1].raw[7] = 0; expect("U8f an OPP without raw", 0);
	/* U9: raw above nominal everywhere -> eff == nominal: nothing to apply */
	setup(2); { u8 h[3] = {0xa0, 0x98, 0x90}, l[3] = {0x9a, 0x90, 0x88}; for (int d = 0; d < 4; d++) fake(d, h, l, 3); }
	expect("U9 effective == nominal", 0);
	/* U10: the 28e boot-1 hardware values (captures/run28e/01, VDESIGN30 bytes) */
	setup(2);
	{ u8 h0[3] = {0x43, 0x31, 0}, l0[3] = {0x35, 0x15, 0}; fake(0, h0, l0, 3); }
	{ u8 h1[3] = {0, 0x52, 0x30}, l1[3] = {0, 0x36, 0x12}; fake(1, h1, l1, 3); }
	{ u8 h2[3] = {0, 0x52, 0x31}, l2[3] = {0, 0x36, 0x19}; fake(2, h2, l2, 3); }
	{ u8 h3[3] = {0x4f, 0x43, 0x33}, l3[3] = {0x48, 0x38, 0x18}; fake(3, h3, l3, 3); }
	expect("U10 28e boot 1 hardware values (>100 mV under)", 0);
	/* U11: the driver's own check, each rule on input the EEM object would not offer */
	expect_drv("U11a driver: above nominal (LL OPP0 +17)", 0, 17);
	expect_drv("U11b driver: >100 mV under (CCI OPP0 -17)", 48, -17);
	expect_drv("U11c driver: rising (L OPP9 +17 over OPP8)", 16 + 9, 17);
	{ u16 v[64]; for (int k = 0; k < 64; k++) v[k] = fy_26g26g[k][1]; v[15] = 95;
	  int r = eem_tbl_check(v); printf("%-58s driver check returns %d (expect 15) -> %s\n", "U11d driver: under 600 mV (LL OPP15 593.75 mV)", r, r == 15 ? "pass" : "FAIL"); bad |= r != 15;
	  for (int k = 0; k < 64; k++) v[k] = fy_26g26g[k][1]; r = eem_tbl_check(v);
	  printf("%-58s driver check returns %d (expect -1) -> %s\n", "U11e driver: nominal table itself", r, r == -1 ? "pass" : "FAIL"); bad |= r != -1; }
	printf(bad ? "APPLY-UT FAIL\n" : "APPLY-UT PASS\n");
	return bad != 0;
}
