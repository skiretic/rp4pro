/*
 * vmargin-ut.c - userspace unit test of the vmargin table functions of
 * drivers/cpufreq/mediatek-cpufreq-mcupm.c (image 23v, research/cpu-glitch.md section 6).
 * Built and run by vmargin-ut.sh, which extracts the table (fy_26g26g), dvfs_row(), opp_vproc()
 * and opp_word() from the driver source into vmargin-extract.h.  Nothing here touches hardware.
 *
 * Checks: N = 0 (any mask) and mask 0 (any N) give the words image 23u2 writes; for every N 0..64
 * and every mask each OPP is min(stock + N, OPP 0 of its domain), unselected domains are unchanged,
 * OPP 0 never changes, tables stay non-rising, the frequency field is untouched; N = 64 saturates;
 * N > 64 behaves as 64; while a table is rewritten in ascending index (the vendor order) every OPP
 * stays within [stock, OPP 0 voltage].  -p prints the tables for N = 0, 4, 8, 16, 64.
 */
#include <stdio.h>
#include <stdint.h>
#include <string.h>
typedef uint32_t u32;
typedef uint16_t u16;
#define BIT(n) (1U << (n))
#define min(a, b) ((a) < (b) ? (a) : (b))
#define max(a, b) ((a) > (b) ? (a) : (b))
#define min_t(t, a, b) ((t)(a) < (t)(b) ? (t)(a) : (t)(b))
#include "vmargin-extract.h"
static int fails;
#define CHECK(c, ...) do { if (!(c)) { fails++; printf("FAIL: " __VA_ARGS__); printf("\n"); } } while (0)

/* the expression image 23u2 writes (mcupm_write_tables() at 1555fa8b6) */
static u32 stock_word(int d, int i)
{
	const u16 *row = *dvfs_row(d, i);

	return ((row[1] & 0xfff) << 16) | row[0];
}

int main(int argc, char **argv)
{
	static const unsigned int big[] = { 65, 100, 1000, 0x7fffffff, 0xffffffffu };
	static const char *nm[] = { "LL", "L", "B", "CCI" };
	static const unsigned int show[] = { 0, 4, 8, 16, 64 };
	unsigned int n, m, n1, n2, s;
	unsigned long words = 0, nonmono = 0;
	int d, i, k;

	for (m = 0; m < 16; m++) {
		vmargin = 0; vmargin_mask = m;
		for (d = 0; d < NR_DVFS; d++)
			for (i = 0; i < NR_FREQ; i++, words++)
				CHECK(opp_word(d, i) == stock_word(d, i), "N 0 mask %u d %d i %d", m, d, i);
	}
	for (n = 0; n <= 64; n++) {
		vmargin = n; vmargin_mask = 0;
		for (d = 0; d < NR_DVFS; d++)
			for (i = 0; i < NR_FREQ; i++, words++)
				CHECK(opp_word(d, i) == stock_word(d, i), "N %u mask 0 d %d i %d", n, d, i);
	}
	for (d = 0; d < NR_DVFS; d++)
		for (i = 1; i < NR_FREQ; i++) {
			CHECK((*dvfs_row(d, i))[1] <= (*dvfs_row(d, i - 1))[1], "stock volt rises d %d i %d", d, i);
			CHECK((*dvfs_row(d, i))[0] <= (*dvfs_row(d, i - 1))[0], "stock freq rises d %d i %d", d, i);
		}
	CHECK((*dvfs_row(0, 0))[1] == 160 && (*dvfs_row(1, 0))[1] == 168 &&
	      (*dvfs_row(2, 0))[1] == 168 && (*dvfs_row(3, 0))[1] == 160, "OPP 0 voltages are not 160/168/168/160");
	CHECK(VMARGIN_MAX == 64, "VMARGIN_MAX %d", VMARGIN_MAX);
	for (n = 0; n <= 64; n++)
		for (m = 0; m < 16; m++) {
			vmargin = n; vmargin_mask = m;
			for (d = 0; d < NR_DVFS; d++) {
				u32 top = (*dvfs_row(d, 0))[1];

				for (i = 0; i < NR_FREQ; i++, words++) {
					u32 st = (*dvfs_row(d, i))[1], e = opp_vproc(d, i);

					CHECK(e >= st && e <= top, "range N %u m %u d %d i %d: %u", n, m, d, i, e);
					CHECK((opp_word(d, i) & 0xffff) == (*dvfs_row(d, i))[0] && (opp_word(d, i) >> 28) == 0, "freq field");
					if (m & BIT(d))
						CHECK(e == min(st + n, top), "value N %u d %d i %d: %u", n, d, i, e);
					else
						CHECK(e == st, "unselected d %d changed", d);
					if (i)
						CHECK(e <= opp_vproc(d, i - 1), "monotonic N %u m %u d %d i %d", n, m, d, i);
					if (n == 64 && (m & BIT(d)))
						CHECK(e == top, "N 64 not saturated d %d i %d: %u", d, i, e);
					if (i == 0)
						CHECK(e == st, "OPP 0 changed d %d", d);
				}
			}
		}
	for (i = 0; i < 5; i++) {
		u32 a[64], b[64];

		vmargin_mask = 15; vmargin = big[i];
		for (k = 0; k < 64; k++)
			a[k] = opp_word(k / 16, k % 16);
		vmargin = 64;
		for (k = 0; k < 64; k++)
			b[k] = opp_word(k / 16, k % 16);
		CHECK(!memcmp(a, b, sizeof(a)), "N %u differs from 64", big[i]);
	}
	for (d = 0; d < NR_DVFS; d++)
		for (n1 = 0; n1 <= 64; n1++)
			for (n2 = 0; n2 <= 64; n2++) {
				u32 t[NR_FREQ], top = (*dvfs_row(d, 0))[1];

				vmargin_mask = 15; vmargin = n1;
				for (i = 0; i < NR_FREQ; i++)
					t[i] = opp_vproc(d, i);
				vmargin = n2;
				for (k = 0; k < NR_FREQ; k++) {
					t[k] = opp_vproc(d, k);
					for (i = 0; i < NR_FREQ; i++)
						CHECK(t[i] >= (*dvfs_row(d, i))[1] && t[i] <= top, "intermediate out of range");
					for (i = 1; i < NR_FREQ; i++)
						if (t[i] > t[i - 1]) {
							CHECK(n2 < n1, "intermediate table rises while raising the margin");
							nonmono++;
							break;
						}
				}
			}
	if (argc > 1 && !strcmp(argv[1], "-p"))
		for (s = 0; s < 5; s++) {
			vmargin = show[s]; vmargin_mask = 15;
			for (d = 0; d < NR_DVFS; d++) {
				printf("N %2u %-3s", show[s], nm[d]);
				for (i = 0; i < NR_FREQ; i++)
					printf(" %u", opp_vproc(d, i));
				printf("\n");
			}
		}
	printf("vmargin-ut: %lu table words checked; N = 0 and mask 0 give image 23u2's words; rewrite intermediates all within [stock, OPP 0], %lu of them not monotonic (only while lowering); %d failures\n",
	       words, nonmono, fails);
	return fails != 0;
}
