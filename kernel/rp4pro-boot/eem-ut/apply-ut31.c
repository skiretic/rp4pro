/*
 * apply-ut31.c: host test of the image-31 apply/fallback logic (built by apply-ut31.sh from the kernel source with
 * extract-apply.py; apply-ut.c = the 28a version, kept unchanged).  Image 31 rules (owner 2026-12-05): effective =
 * raw + guard (+3 steps, +8 cold/unreadable), floor 600 mV, <= nominal, non-rising, all four domains or none, the
 * driver's own check; the 100 mV rule is replaced by a 200 mV nonsense bound and the LIMITVALS line is INFO only.
 * argv[1] = the 28e boot-1 raw INIT02 codes (research/captures/run28e/raw-boot1.txt: "<dom> OPPnn 0x..").
 * Each case states whether the apply must be REFUSED (nominal table; by the EEM object itself, the driver's check is U13)
 * or ACCEPTED.
 */
#include "stub.h"
#include <stdlib.h>
static void eem_fail_dom(struct device *dev, int d, const char *fmt, ...);
#include "extracted.c"
static void eem_fail_dom(struct device *dev, int d, const char *fmt, ...)
{ va_list ap; va_start(ap, fmt); vsnprintf(E.d[d].why, sizeof(E.d[d].why), fmt, ap); va_end(ap); E.d[d].ok = false; E.nnotes++; }
static int bad;
static u8 hw[4][16];	/* the captured raw codes */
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
/* the captured codes straight into raw[] (as eem_init02_det leaves them), then the clamp */
static void real(int d, int guard)
{
	struct eem_dom *dm = &E.d[d];
	dm->tried = true;
	for (int i = 0; i < 16; i++) dm->raw[i] = hw[d][i];
	dm->ok = true; dm->guard = guard; eem_clamp(NULL, d);
}
static void real_all(int eemv, int guard) { setup(eemv); for (int d = 0; d < 4; d++) real(d, guard); }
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
static const char *expect(const char *name, int accept)
{
	u16 t[64]; const char *why = decide(t);
	/* a REFUSE case must be refused by the EEM object itself (eem_apply_refusal); the driver's own check is tested in U13 */
	int ok = accept ? (!why && !is_nominal(t)) : (why && strcmp(why, "driver check") && is_nominal(t));
	printf("%-62s %s: %s%s%s\n", name, accept ? "ACCEPT expected" : "REFUSE expected", why ? "refused (" : "accepted",
	       why ? why : "", why ? ")" : "");
	printf("    -> %s\n", ok ? "pass" : "FAIL");
	bad |= !ok;
	return why;
}
/* only the driver's check (input the EEM object would never offer): must return @want */
static void expect_drv(const char *name, int k, int dv, int want)
{
	u16 v[64]; real_all(2, 3); if (mcupm_eem_effective(v)) { printf("%s: setup refused\n", name); bad |= 1; return; }
	v[k] = (u16)(v[k] + dv);
	int r = eem_tbl_check(v);
	printf("%-62s driver check returns %d (expect %d) -> %s\n", name, r, want, r == want ? "pass" : "FAIL");
	bad |= r != want;
}
/* applied table == logged effective, inside the rules; returns the largest drop in steps over all domains */
static int verify_applied(const char *tag)
{
	u16 t[64]; int all = 0;
	if (decide(t)) { printf("    %s: refused\n", tag); bad |= 1; return 0; }
	for (int d = 0; d < 4; d++) { int mx = 0; for (int i = 0; i < 16; i++) { int k = d * 16 + i;
		u32 cand = EEM_TO_STEPS(E.d[d].raw[i]) + E.d[d].guard;
		u32 want = cand < 96 ? 96 : cand; if (want > fy_26g26g[k][1]) want = fy_26g26g[k][1];
		if (t[k] > fy_26g26g[k][1] || t[k] + 32 < fy_26g26g[k][1] || t[k] < 96 || (i && t[k] > t[k - 1])) { printf("    %s %s OPP%d rule\n", tag, eem_cfg[d].name, i); bad |= 1; }
		if (t[k] != E.d[d].eff[i]) { printf("    %s %s OPP%d applied != logged\n", tag, eem_cfg[d].name, i); bad |= 1; }
		/* non-rising lifts a lower OPP only if a faster one is above it; on these inputs none is: eff = min(nom, max(cand, floor)) */
		if (t[k] != want && !(i < 15 && t[k] == t[k + 1])) { printf("    %s %s OPP%d eff %u != min(nom, max(raw+guard, floor)) %u\n", tag, eem_cfg[d].name, i, t[k], want); bad |= 1; }
		mx = mx > fy_26g26g[k][1] - t[k] ? mx : fy_26g26g[k][1] - t[k]; }
		printf("    %s %-3s applied = logged effective, OPP0 %7u uV (nominal %7u), largest drop %6d uV\n", tag, eem_cfg[d].name,
		       t[d * 16] * 6250, fy_26g26g[d * 16][1] * 6250, mx * 6250);
		all = all > mx ? all : mx; }
	return all;
}
/* B OPP0 eff = nominal - @n steps, the rest of B capped to it (non-rising), raw lowered so eff = raw + guard where changed */
static void lower_b0(int n)
{
	struct eem_dom *dm = &E.d[2]; u16 v = dm->nom[0] - n;
	for (int i = 0; i < 16; i++) if (dm->eff[i] > v) { dm->eff[i] = v; dm->raw[i] = v - 64 - dm->guard; }
}
static void load(const char *p)
{
	FILE *f = fopen(p, "r"); char dn[8]; int i, n = 0; unsigned v;
	static const char *nm[4] = {"LL", "L", "B", "CCI"};
	if (!f) { perror(p); exit(2); }
	while (fscanf(f, "%7s OPP%d 0x%x", dn, &i, &v) == 3) {
		int d; for (d = 0; d < 4 && strcmp(dn, nm[d]); d++) ;
		if (d == 4 || i < 0 || i > 15 || !v || v > 0xff) { fprintf(stderr, "bad line %s %d\n", dn, i); exit(2); }
		hw[d][i] = v; n++; }
	fclose(f);
	if (n != 64) { fprintf(stderr, "%s: %d codes, not 64\n", p, n); exit(2); }
}
int main(int argc, char **argv)
{
	u16 t[64];
	if (argc < 2) { fprintf(stderr, "usage: ut <raw-boot1.txt>\n"); return 2; }
	load(argv[1]);
	/* R0: the segment VDESIGN30 bytes of 28e boot 1 (captures/run28e/01) through eem_interp give exactly the captured 64 codes */
	setup(2);
	{ u8 h0[3] = {0x43, 0x31, 0}, l0[3] = {0x35, 0x15, 0}; fake(0, h0, l0, 3); }
	{ u8 h1[3] = {0, 0x52, 0x30}, l1[3] = {0, 0x36, 0x12}; fake(1, h1, l1, 3); }
	{ u8 h2[3] = {0, 0x52, 0x31}, l2[3] = {0, 0x36, 0x19}; fake(2, h2, l2, 3); }
	{ u8 h3[3] = {0x4f, 0x43, 0x33}, l3[3] = {0x48, 0x38, 0x18}; fake(3, h3, l3, 3); }
	{ int diff = 0; for (int d = 0; d < 4; d++) for (int i = 0; i < 16; i++) diff += E.d[d].raw[i] != hw[d][i];
	  printf("%-62s %d of 64 codes differ -> %s\n", "R0 VDESIGN30 bytes -> interpolation == captured raw table", diff, diff ? "FAIL" : "pass"); bad |= diff != 0; }
	/* U1: the real 28e values (= stock's applied codes, P46), warm guard +3: ACCEPTED, all four domains */
	real_all(2, 3);
	{ int f = 0; for (int d = 0; d < 4; d++) f += !E.d[d].ok; printf("U1 setup: %d domain FALLBACKs, %d blocking notes\n", f, E.nnotes); bad |= f || E.nnotes; }
	expect("U1 28e boot-1 real values, guard +3", 1);
	verify_applied("U1");
	decide(t);
	{ struct { const char *n; int k; u32 uv; } X[] = { {"B OPP0", 32, 931250}, {"L OPP0", 16, 931250}, {"LL OPP0", 0, 837500}, {"CCI OPP0", 48, 912500},
	    {"LL OPP15 (raw+guard 550 mV -> floor)", 15, 600000} };
	  for (unsigned j = 0; j < sizeof(X) / sizeof(X[0]); j++) { int ok = t[X[j].k] * 6250 == X[j].uv;
		printf("    expected %-40s %7u uV: got %7u uV -> %s\n", X[j].n, X[j].uv, t[X[j].k] * 6250, ok ? "pass" : "FAIL"); bad |= !ok; } }
	printf("    full table (uV, nominal -> applied):\n");
	for (int d = 0; d < 4; d++) { printf("     %-3s", eem_cfg[d].name); for (int i = 0; i < 16; i++) printf(" %u->%u", fy_26g26g[d * 16 + i][1] * 625 / 100, t[d * 16 + i] * 625 / 100); printf("\n"); }
	/* U2: the same with the three LIMITVALS lines, now INFO (E.ninfo, not E.nnotes): still ACCEPTED */
	real_all(2, 3); E.ninfo = 3; expect("U2 real values + 3 LIMITVALS INFO lines", 1);
	/* U3: cold boot (guard +8): ACCEPTED, every OPP >= the warm value */
	{ u16 w[64]; real_all(2, 3); decide(w); real_all(2, 8); expect("U3 real values, cold guard +8", 1); verify_applied("U3"); decide(t);
	  int lo = 0; for (int k = 0; k < 64; k++) lo += t[k] < w[k]; printf("    cold >= warm on every OPP: %s\n", lo ? "FAIL" : "pass"); bad |= lo != 0; }
	/* U4: eem=1 (compute and log): REFUSED */
	real_all(1, 3); expect("U4 real values, eem=1 (log only)", 0);
	/* U5: one domain FALLBACK (INIT02 result > 200 mV under nominal: B top at 0x30 -> 700 mV vs 1050) */
	real_all(2, 3); { u8 h[3] = {0, 0x30, 0x20}, l[3] = {0, 0x28, 0x18}; fake(2, h, l, 3); }
	printf("    (B ok=%d why \"%s\")\n", E.d[2].ok, E.d[2].why); expect("U5 B 331 mV under nominal -> FALLBACK", 0);
	/* U6: an INIT02 failure (timeout / error) in one domain: eem_fail_dom as eem_init02_det does, domain left nominal */
	real_all(2, 3); eem_fail_dom(NULL, 1, "seg2 INIT02 timeout"); eem_clamp(NULL, 1); expect("U6 L INIT02 timeout -> FALLBACK", 0);
	real_all(2, 3); E.d[3].tried = false; E.d[3].ok = false; expect("U6b CCI not run (skipped after a timeout)", 0);
	/* U7: a global FALLBACK (eFuse, Picachu, SVS block) */
	real_all(2, 3); strcpy(E.why, "Picachu words differ"); expect("U7 global FALLBACK", 0);
	/* U8: a blocking WARN line (e.g. v_hi < v_lo), numbers fine */
	real_all(2, 3); E.nnotes = 1; expect("U8 one WARN line, numbers fine", 0);
	/* U9: tampered effective values after the clamp, one per rule */
	real_all(2, 3); E.d[3].eff[1] = E.d[3].eff[0] + 1; printf("    (CCI OPP0 eff %u, OPP1 set to %u, nominal %u)\n", E.d[3].eff[0], E.d[3].eff[1], E.d[3].nom[1]);
	expect("U9a eff rising (CCI OPP1 over OPP0)", 0);
	real_all(2, 3); E.d[1].eff[3] = E.d[1].nom[3] + 1; expect("U9b eff above nominal", 0);
	real_all(2, 3); E.d[0].eff[15] = 95; expect("U9c eff under the 600 mV floor (593.75 mV)", 0);
	real_all(2, 3); lower_b0(33); expect("U9d eff 206.25 mV under nominal (B OPP0)", 0);
	real_all(2, 3); lower_b0(32); expect("U9e eff exactly 200 mV under nominal (B OPP0): allowed", 1);
	real_all(2, 3); E.d[0].guard = 2; expect("U9f guard < 3 steps", 0);
	real_all(2, 3); E.d[3].eff[5] = (u16)(E.d[3].eff[5] - 1); expect("U9g eff under raw + guard", 0);
	real_all(2, 3); E.d[1].raw[7] = 0; expect("U9h an OPP without raw", 0);
	/* U10: the clamp itself: a candidate > 200 mV under nominal = domain FALLBACK; 162.5 mV under (LL OPP0, real) is not */
	real_all(2, 3); { int f = 0; for (int d = 0; d < 4; d++) f += !E.d[d].ok; printf("%-62s %d FALLBACK -> %s\n", "U10a clamp: real values (up to 168.75 mV under)", f, f ? "FAIL" : "pass"); bad |= f; }
	setup(2); for (int d = 0; d < 4; d++) real(d, 3); hw[0][0] = 0x2f; real(0, 3); hw[0][0] = 0x43;
	printf("%-62s LL ok=%d (expect 0) eff==nom %d -> %s\n", "U10b clamp: LL OPP0 raw 0x2f (+guard 712.5 mV, 287.5 under)", E.d[0].ok,
	       !memcmp(E.d[0].eff, E.d[0].nom, 32), (!E.d[0].ok && !memcmp(E.d[0].eff, E.d[0].nom, 32)) ? "pass" : "FAIL");
	bad |= E.d[0].ok || memcmp(E.d[0].eff, E.d[0].nom, 32);
	/* U11: raw above nominal everywhere -> eff == nominal: nothing to apply */
	setup(2); { u8 h[3] = {0xa0, 0x98, 0x90}, l[3] = {0x9a, 0x90, 0x88}; for (int d = 0; d < 4; d++) fake(d, h, l, 3); }
	expect("U11 effective == nominal", 0);
	/* U12: plausible synthetic values (28a's U1) still ACCEPTED */
	good(2); expect("U12 plausible synthetic (30-60 mV under)", 1); verify_applied("U12");
	/* U13: the driver's own check, each rule on input the EEM object would not offer */
	expect_drv("U13a driver: above nominal (LL OPP0 837.5 + 168.75 mV)", 0, 27, 0);
	expect_drv("U13b driver: rising (L OPP9 over OPP8)", 16 + 9, 17, 16 + 9);
	{ u16 v[64]; real_all(2, 3); mcupm_eem_effective(v); int k = 32; v[k] = fy_26g26g[k][1] - 33; int r = eem_tbl_check(v);
	  printf("%-62s driver check returns %d (expect %d) -> %s\n", "U13c driver: B OPP0 206.25 mV under nominal", r, k, r == k ? "pass" : "FAIL"); bad |= r != k;
	  v[k] = fy_26g26g[k][1] - 32;
	  for (int i = 1; i < 16; i++) if (v[k + i] > fy_26g26g[k][1] - 32) v[k + i] = fy_26g26g[k][1] - 32;	/* B capped: non-rising */
	  r = eem_tbl_check(v);
	  printf("%-62s driver check returns %d (expect -1) -> %s\n", "U13d driver: B OPP0 exactly 200 mV under (allowed)", r, r == -1 ? "pass" : "FAIL"); bad |= r != -1; }
	{ u16 v[64]; for (int k = 0; k < 64; k++) v[k] = fy_26g26g[k][1]; v[15] = 95;
	  int r = eem_tbl_check(v); printf("%-62s driver check returns %d (expect 15) -> %s\n", "U13e driver: under 600 mV (LL OPP15 593.75 mV)", r, r == 15 ? "pass" : "FAIL"); bad |= r != 15;
	  for (int k = 0; k < 64; k++) v[k] = fy_26g26g[k][1]; r = eem_tbl_check(v);
	  printf("%-62s driver check returns %d (expect -1) -> %s\n", "U13f driver: nominal table itself", r, r == -1 ? "pass" : "FAIL"); bad |= r != -1; }
	{ u16 v[64]; real_all(2, 3); mcupm_eem_effective(v); int r = eem_tbl_check(v);
	  printf("%-62s driver check returns %d (expect -1) -> %s\n", "U13g driver: the real 28e table (up to 168.75 mV under)", r, r == -1 ? "pass" : "FAIL"); bad |= r != -1; }
	printf(bad ? "APPLY-UT31 FAIL\n" : "APPLY-UT31 PASS\n");
	return bad != 0;
}
