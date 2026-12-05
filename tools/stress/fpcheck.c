/*
 * fpcheck - does anything change the SIMD registers (v0-v31) of a running
 * user thread behind its back?  rp4pro compute glitch (research/cpu-glitch.md):
 * glitchprobe's ctx-bad events are exactly one 16-byte chunk (one q register
 * of glibc memcpy) reading zero.
 *
 * One worker per CPU, pinned.  A worker loads a known pattern into v0-v31,
 * spins in a register-only loop (no memory access, no syscall, no call) for
 * about a millisecond, stores v0-v31 and compares.  Only an interrupt, a
 * context switch or a trip to EL2/EL3 can come between the load and the store.
 * FPCR/FPSR are compared as well.  -s adds one getppid() syscall per window.
 *
 * Build (OrbStack VM, Debian arm64): orb -m debian gcc -O2 -Wall -static -o fpcheck fpcheck.c
 * Run: fpcheck [-t seconds] [-c cpulist like 0-3,5] [-n spins per window] [-s]
 * Output: one EVENT line per changed register, one DONE line per worker.
 * Exit status 0 = no event, 1 = events.  ASCII only.  Writes nothing but stdout.
 */
#define _GNU_SOURCE
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/wait.h>

static double now(clockid_t c)
{
	struct timespec ts;
	clock_gettime(c, &ts);
	return ts.tv_sec + ts.tv_nsec / 1e9;
}

#define LD(a, b, off) "ldp q" #a ", q" #b ", [%[p], #" #off "]\n"
#define ST(a, b, off) "stp q" #a ", q" #b ", [%[o], #" #off "]\n"

static void window(const uint8_t *pat, uint8_t *out, uint64_t spins, uint64_t *fp)
{
	uint64_t c0, s0, c1, s1;

	asm volatile(
		"mrs %[c0], fpcr\n mrs %[s0], fpsr\n"
		LD(0, 1, 0) LD(2, 3, 32) LD(4, 5, 64) LD(6, 7, 96)
		LD(8, 9, 128) LD(10, 11, 160) LD(12, 13, 192) LD(14, 15, 224)
		LD(16, 17, 256) LD(18, 19, 288) LD(20, 21, 320) LD(22, 23, 352)
		LD(24, 25, 384) LD(26, 27, 416) LD(28, 29, 448) LD(30, 31, 480)
		"1: subs %[n], %[n], #1\n bne 1b\n"
		ST(0, 1, 0) ST(2, 3, 32) ST(4, 5, 64) ST(6, 7, 96)
		ST(8, 9, 128) ST(10, 11, 160) ST(12, 13, 192) ST(14, 15, 224)
		ST(16, 17, 256) ST(18, 19, 288) ST(20, 21, 320) ST(22, 23, 352)
		ST(24, 25, 384) ST(26, 27, 416) ST(28, 29, 448) ST(30, 31, 480)
		"mrs %[c1], fpcr\n mrs %[s1], fpsr\n"
		: [n] "+r"(spins), [c0] "=&r"(c0), [s0] "=&r"(s0), [c1] "=&r"(c1), [s1] "=&r"(s1)
		: [p] "r"(pat), [o] "r"(out)
		: "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8", "v9", "v10", "v11",
		  "v12", "v13", "v14", "v15", "v16", "v17", "v18", "v19", "v20", "v21", "v22",
		  "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31", "cc", "memory");
	fp[0] = c0; fp[1] = s0; fp[2] = c1; fp[3] = s1;
}

static void hex(char *d, const uint8_t *s)
{
	for (int i = 0; i < 16; i++)
		sprintf(d + 2 * i, "%02x", s[i]);
}

static int worker(int cpu, double secs, uint64_t spins, int sys)
{
	static uint8_t pat[512] __attribute__((aligned(16))), out[512] __attribute__((aligned(16)));
	cpu_set_t set;
	uint64_t fp[4], win = 0;
	int ev = 0;
	double t0 = now(CLOCK_MONOTONIC), end = t0 + secs;

	CPU_ZERO(&set); CPU_SET(cpu, &set);
	if (sched_setaffinity(0, sizeof(set), &set)) {
		printf("w%d: cannot pin\n", cpu);
		return 2;
	}
	for (int i = 0; i < 512; i++)
		pat[i] = (uint8_t)(0x80 | ((i * 7 + cpu * 13 + (i >> 4)) & 0x7f));	/* never zero */
	while (now(CLOCK_MONOTONIC) < end) {
		memset(out, 0xee, sizeof(out));
		if (sys)
			getppid();
		window(pat, out, spins, fp);
		win++;
		if (fp[0] != fp[2] || fp[1] != fp[3]) {
			printf("EVENT mono=%.3f pin=%d cpu=%d fpcr/fpsr %llx/%llx -> %llx/%llx window %llu\n",
			       now(CLOCK_MONOTONIC), cpu, sched_getcpu(), (unsigned long long)fp[0],
			       (unsigned long long)fp[1], (unsigned long long)fp[2], (unsigned long long)fp[3],
			       (unsigned long long)win);
			ev++;
		}
		if (memcmp(pat, out, 512)) {
			for (int r = 0; r < 32; r++) {
				char g[33], w[33];

				if (!memcmp(pat + 16 * r, out + 16 * r, 16))
					continue;
				hex(g, out + 16 * r); hex(w, pat + 16 * r);
				printf("EVENT mono=%.3f pin=%d cpu=%d v%d got %s want %s window %llu\n",
				       now(CLOCK_MONOTONIC), cpu, sched_getcpu(), r, g, w,
				       (unsigned long long)win);
				ev++;
			}
			fflush(stdout);
		}
	}
	printf("DONE w%d cpu%d: %llu windows of %llu spins in %.0f s, EVENTS %d\n", cpu, cpu,
	       (unsigned long long)win, (unsigned long long)spins, now(CLOCK_MONOTONIC) - t0, ev);
	fflush(stdout);
	return ev ? 1 : 0;
}

int main(int argc, char **argv)
{
	double secs = 60;
	uint64_t spins = 1000000;
	int sys = 0, o, rc = 0, n = sysconf(_SC_NPROCESSORS_CONF), use[256] = { 0 }, any = 0;

	while ((o = getopt(argc, argv, "t:c:n:s")) != -1) {
		if (o == 't') secs = atof(optarg);
		else if (o == 'n') spins = strtoull(optarg, NULL, 0);
		else if (o == 's') sys = 1;
		else if (o == 'c') {
			for (char *p = strtok(optarg, ","); p; p = strtok(NULL, ",")) {
				int a, b;
				if (sscanf(p, "%d-%d", &a, &b) != 2) { a = atoi(p); b = a; }
				for (; a <= b && a < 256; a++) { use[a] = 1; any = 1; }
			}
		} else {
			fprintf(stderr, "fpcheck [-t seconds] [-c cpulist] [-n spins] [-s]\n");
			return 2;
		}
	}
	setvbuf(stdout, NULL, _IOLBF, 0);
	printf("START fpcheck %.0f s, %llu spins per window, syscall %d\n", secs, (unsigned long long)spins, sys);
	for (int c = 0; c < n; c++) {
		if (any && !use[c])
			continue;
		if (!fork())
			_exit(worker(c, secs, spins, sys));
	}
	for (int st; wait(&st) > 0;)
		if (WIFEXITED(st) && WEXITSTATUS(st))
			rc = 1;
	return rc;
}
