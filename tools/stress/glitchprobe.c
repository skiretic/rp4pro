/*
 * glitchprobe - reproducer and classifier for the rp4pro compute / crypto
 * glitch (research/cpu-glitch.md).  Static aarch64 binary, no device setup.
 *
 * Build (OrbStack VM, Debian 13 arm64, libssl-dev + zlib1g-dev + libzstd-dev):
 *   orb -m debian gcc -O2 -Wall -static -o glitchprobe glitchprobe.c \
 *       -lcrypto -lz -lzstd
 * (the linker warns about dlopen/getaddrinfo in static binaries: harmless).
 *
 * One worker process per CPU (pinned) or N unpinned workers.  A worker
 * sleeps, wakes, and runs a burst of checks, like the failing workloads
 * (sshd monitor woken for a signature check, cpucheck2.py):
 *   evp   OpenSSL EVP SHA-512 / SHA-256 exactly as python hashlib does
 *         (new, init, update, copy, final) plus the one-shot EVP_Digest()
 *         that OpenSSH ed25519 uses.  A call that returns 0 is reported
 *         with the step, the error queue and a dump of the EVP_MD_CTX and
 *         of the SHA512_CTX behind it (md_len is the interesting field).
 *   sig   Ed25519 verify of a fixed message (OpenSSL), once per burst.
 *   ctx   the same heap life cycle without OpenSSL: calloc(216), init,
 *         update, malloc + memcpy, check every byte.  Finds lost stores,
 *         non-zero calloc memory and bad copies, and says which bytes.
 *   mem   a pattern region per worker, re-checked and rewritten block by
 *         block: stale (old generation), zero or foreign data, with the
 *         offset inside the cache line / page and the physical frame.
 *   fresh new anonymous pages must read zero, hold a pattern, go away.
 *   thp   as fresh with a 4 MiB MADV_HUGEPAGE area (THP fault path).
 * -T is a self-test of the detector: worker 0 zeroes md_len in one SHA-512
 * context copy, the tail of one ctx copy and reverts one cache line of the
 * mem region, so three EVENT lines must appear (evp-fail with an EMPTY error
 * queue is the hashlib "no reason supplied" case).
 * -x runs the fresh-process test instead: every iteration fork+execs this
 * binary, which does SHA-512 one-shots and one Ed25519 verify and exits.
 *
 * Every anomaly prints one EVENT line (stdout) and appends details to the
 * log: hex dumps, cpufreq per policy, hottest zone, and, when debugfs is
 * there, the MCUPM firmware DVFS log ring read right after the detection.
 * Exit status: 0 no event, 1 events, 2 usage / setup error.
 *
 * ASCII only.  No device writes except the log file.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>

#include <openssl/err.h>
#include <openssl/evp.h>

#define M_EVP	1
#define M_SIG	2
#define M_CTX	4
#define M_MEM	8
#define M_FRESH	16
#define M_THP	32

#define NOFF	16		/* data offsets used by the evp test */
#define DLEN	512
#define BLK	(64 * 1024)	/* mem mode block */
#define MAXW	64
#define CTXSZ	216		/* sizeof(SHA512_CTX) */

extern char **environ;

struct wstat {
	unsigned long bursts, evp, sig, ctx, mem, fresh, spawn, events;
	int pid, pin;
};

static struct {
	int secs, sleep_us, burst, modes, mem_mib, unpinned, hp, exec_mode;
	const char *log, *self;
	int ncpu, cpus[MAXW];
} o = { 120, 2000, 16, M_EVP | M_SIG | M_CTX | M_MEM, 8, 0, 0, 0,
	"/tmp/glitchprobe.log", NULL, 0, { 0 } };

static int inject;		/* -T: worker 0 fakes one fault per check */
static struct wstat *st;	/* shared with the parent */
static int wid, logfd = -1, nullfd = -1;
static volatile sig_atomic_t stop;

static double mono(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

static void logw(const char *s, size_t n)
{
	if (logfd >= 0 && write(logfd, s, n) < 0)
		logfd = -1;
}

static void out(const char *s, size_t n)
{
	ssize_t r = write(1, s, n);

	(void)r;
	logw(s, n);
}

static void logf_(const char *fmt, ...)
{
	char b[1024];
	va_list ap;
	int n;

	va_start(ap, fmt);
	n = vsnprintf(b, sizeof(b), fmt, ap);
	va_end(ap);
	if (n > (int)sizeof(b) - 1)
		n = sizeof(b) - 1;
	logw(b, n);
}

static int slurp(const char *path, char *buf, size_t sz)
{
	int fd = open(path, O_RDONLY), n, tot = 0;

	if (fd < 0)
		return -1;
	while ((n = read(fd, buf + tot, sz - 1 - tot)) > 0)
		tot += n;
	close(fd);
	buf[tot] = 0;
	return tot;
}

static long readlong(const char *path)
{
	char b[64];

	return slurp(path, b, sizeof(b)) > 0 ? atol(b) : -1;
}

/* readable without faulting?  (pointers taken from a struct that may be bad) */
static int readable(const void *p, size_t n)
{
	return p && nullfd >= 0 && write(nullfd, p, n) == (ssize_t)n;
}

static void hexdump(const char *tag, const void *p, size_t n)
{
	const unsigned char *b = p;
	char line[160];
	size_t i, k;

	if (!readable(p, n)) {
		logf_("  %s: %p not readable\n", tag, p);
		return;
	}
	logf_("  %s %p (%zu bytes)\n", tag, p, n);
	for (i = 0; i < n; i += 32) {
		k = snprintf(line, sizeof(line), "   %04zx:", i);
		for (size_t j = i; j < i + 32 && j < n; j++)
			k += snprintf(line + k, sizeof(line) - k, "%s%02x",
				      (j & 7) ? "" : " ", b[j]);
		line[k++] = '\n';
		logw(line, k);
	}
}

static void freqs(char *out, size_t sz)
{
	static const int pol[] = { 0, 4, 7 };
	char p[128];
	size_t k = 0;
	long t, maxt = -1;
	int i;

	for (i = 0; i < 3; i++) {
		long a, h;

		snprintf(p, sizeof(p), "/sys/devices/system/cpu/cpufreq/policy%d/scaling_cur_freq", pol[i]);
		a = readlong(p);
		snprintf(p, sizeof(p), "/sys/devices/system/cpu/cpufreq/policy%d/cpuinfo_cur_freq", pol[i]);
		h = readlong(p);
		k += snprintf(out + k, sz - k, "p%d=%ld/%ld ", pol[i], a / 1000, h / 1000);
	}
	for (i = 0; i < 40; i++) {
		snprintf(p, sizeof(p), "/sys/class/thermal/thermal_zone%d/temp", i);
		t = readlong(p);
		if (t > maxt && t < 150000)
			maxt = t;
	}
	snprintf(out + k, sz - k, "maxT=%ld", maxt);
}

/*
 * One anomaly.  The firmware log ring is read first (it only holds the
 * last 125 OPP changes, a few hundred ms under load).
 */
static void event(const char *type, const char *fmt, ...)
{
	static char fw[1 << 16];
	char msg[512], line[1024], fr[256], ts[32];
	struct timespec rt;
	struct tm tm;
	va_list ap;
	int n, fwn;

	fwn = slurp("/sys/kernel/debug/mtk-mcupm-cpufreq/fwlog", fw, sizeof(fw));
	va_start(ap, fmt);
	vsnprintf(msg, sizeof(msg), fmt, ap);
	va_end(ap);
	freqs(fr, sizeof(fr));
	clock_gettime(CLOCK_REALTIME, &rt);
	localtime_r(&rt.tv_sec, &tm);
	strftime(ts, sizeof(ts), "%H:%M:%S", &tm);
	n = snprintf(line, sizeof(line),
		     "EVENT %s.%03ld mono=%.3f w%d pin=%d cpu=%d %s: %s | MHz asked/hw %s\n",
		     ts, rt.tv_nsec / 1000000, mono(), wid, st[wid].pin,
		     sched_getcpu(), type, msg, fr);
	out(line, n);
	if (fwn > 0) {
		/* keep the tail: the newest entries are not last in the file (ring), so keep all */
		logf_("  fwlog (%d bytes) at detection:\n", fwn);
		logw(fw, fwn);
	}
	st[wid].events++;
}

/* ------------------------------------------------------------------ evp */

static const EVP_MD *md512, *md256;
static unsigned char data[DLEN + NOFF + 512];
static unsigned char ref512[NOFF][64], ref256[NOFF][32], ref1a[64], ref1b[64];
static EVP_PKEY *pkey;
static unsigned char sigmsg[261], sig[64];

static void dump_mdctx(const char *tag, EVP_MD_CTX *c)
{
	void *alg = NULL;

	hexdump(tag, c, 72);
	if (readable(c, 72))
		memcpy(&alg, (char *)c + 56, sizeof(alg));	/* ->algctx (OpenSSL 3.5) */
	if (alg)
		hexdump("algctx (SHA512_CTX: h 0-63, Nl 64, Nh 72, buf 80-207, num 208, md_len 212)",
			alg, CTXSZ);
}

/* python hashlib's life cycle; returns the failing step (0 = none) */
static int evp_life(const EVP_MD *md, const unsigned char *d, size_t len,
		    unsigned char *out, const char *name, int probe)
{
	EVP_MD_CTX *c = EVP_MD_CTX_new(), *t = EVP_MD_CTX_new();
	unsigned int n = 0;
	int step = 0;

	ERR_clear_error();
	if (!c || !t)
		step = 1;
	else if (!EVP_DigestInit_ex(c, md, NULL))
		step = 2;
	else if (!EVP_DigestUpdate(c, d, len))
		step = 3;
	else if (!EVP_MD_CTX_copy(t, c))
		step = 4;
	else {
		if (probe && (inject & M_EVP)) {	/* -T: md_len = 0 in the copy */
			void *alg;

			inject &= ~M_EVP;
			memcpy(&alg, (char *)t + 56, sizeof(alg));
			memset((char *)alg + 212, 0, 4);
		}
		if (!EVP_DigestFinal_ex(t, out, &n))
			step = 5;
	}
	if (step && probe) {
		static const char * const what[] = { "", "MD_CTX_new", "DigestInit_ex",
			"DigestUpdate", "MD_CTX_copy", "DigestFinal_ex" };
		unsigned long e = ERR_peek_last_error();
		unsigned char o2[64];
		EVP_MD_CTX *t2 = EVP_MD_CTX_new();
		int again;

		/* is the source context still good?  copy + final once more */
		again = t2 && c && EVP_MD_CTX_copy(t2, c) && EVP_DigestFinal_ex(t2, o2, &n);
		event("evp-fail", "%s %s returned 0, err queue %s (0x%lx), retry on a new copy %s",
		      name, what[step], e ? "set" : "EMPTY", e, again ? "ok" : "FAILS");
		dump_mdctx("ctx", c);
		dump_mdctx("copy", t);
		EVP_MD_CTX_free(t2);
	}
	EVP_MD_CTX_free(c);
	EVP_MD_CTX_free(t);
	return step;
}

static void cmp_event(const char *type, const char *name, const unsigned char *got,
		      const unsigned char *want, size_t n)
{
	size_t i, first = n, cnt = 0;

	for (i = 0; i < n; i++)
		if (got[i] != want[i]) {
			if (first == n)
				first = i;
			cnt++;
		}
	event(type, "%s: %zu of %zu bytes differ, first at %zu", name, cnt, n, first);
	hexdump("got", got, n);
	hexdump("want", want, n);
}

static void do_evp(int i)
{
	unsigned char out[64];
	int k = i % NOFF;

	if (!evp_life(md512, data + k, DLEN, out, "sha512", 1) && memcmp(out, ref512[k], 64))
		cmp_event("evp-wrong", "sha512 digest", out, ref512[k], 64);
	if (!evp_life(md256, data + k, DLEN, out, "sha256", 1) && memcmp(out, ref256[k], 32))
		cmp_event("evp-wrong", "sha256 digest", out, ref256[k], 32);
	/* OpenSSH hash.c crypto_hash_sha512(): legacy EVP_sha512(), one shot */
	ERR_clear_error();
	if (!EVP_Digest(data, 96, out, NULL, EVP_sha512(), NULL))
		event("evp-fail", "EVP_Digest(sha512, 96 B) returned 0, err 0x%lx", ERR_peek_last_error());
	else if (memcmp(out, ref1a, 64))
		cmp_event("evp-wrong", "one-shot sha512 96 B", out, ref1a, 64);
	if (!EVP_Digest(data + 3, 261, out, NULL, EVP_sha512(), NULL))
		event("evp-fail", "EVP_Digest(sha512, 261 B) returned 0, err 0x%lx", ERR_peek_last_error());
	else if (memcmp(out, ref1b, 64))
		cmp_event("evp-wrong", "one-shot sha512 261 B", out, ref1b, 64);
	st[wid].evp++;
}

static int sig_verify(void)
{
	EVP_MD_CTX *c = EVP_MD_CTX_new();
	int r = -9;

	ERR_clear_error();
	if (c && EVP_DigestVerifyInit(c, NULL, NULL, NULL, pkey) == 1)
		r = EVP_DigestVerify(c, sig, sizeof(sig), sigmsg, sizeof(sigmsg));
	EVP_MD_CTX_free(c);
	return r;
}

static void do_sig(void)
{
	int r = sig_verify();

	if (r != 1)
		event("sig-fail", "Ed25519 verify returned %d, err 0x%lx, second try %d",
		      r, ERR_peek_last_error(), sig_verify());
	st[wid].sig++;
}

static void evp_setup(void)
{
	unsigned char a[64], b[64];
	size_t sl = sizeof(sig);
	EVP_PKEY_CTX *kc;
	EVP_MD_CTX *c;
	int i, k;

	md512 = EVP_MD_fetch(NULL, "SHA512", NULL);
	md256 = EVP_MD_fetch(NULL, "SHA256", NULL);
	if (!md512 || !md256) {
		fprintf(stderr, "EVP_MD_fetch failed\n");
		exit(2);
	}
	for (i = 0; i < (int)sizeof(data); i++)
		data[i] = (unsigned char)(i * 131 + 7);
	for (k = 0; k < NOFF; k++) {
		if (evp_life(md512, data + k, DLEN, ref512[k], "", 0) ||
		    evp_life(md512, data + k, DLEN, a, "", 0) ||
		    evp_life(md512, data + k, DLEN, b, "", 0) ||
		    memcmp(a, ref512[k], 64) || memcmp(b, ref512[k], 64) ||
		    evp_life(md256, data + k, DLEN, ref256[k], "", 0) ||
		    evp_life(md256, data + k, DLEN, a, "", 0) ||
		    memcmp(a, ref256[k], 32)) {
			fprintf(stderr, "REFERENCE UNSTABLE (offset %d): the glitch hit during setup, run again\n", k);
			exit(2);
		}
	}
	if (!EVP_Digest(data, 96, ref1a, NULL, EVP_sha512(), NULL) ||
	    !EVP_Digest(data, 96, a, NULL, EVP_sha512(), NULL) || memcmp(a, ref1a, 64) ||
	    !EVP_Digest(data + 3, 261, ref1b, NULL, EVP_sha512(), NULL) ||
	    !EVP_Digest(data + 3, 261, a, NULL, EVP_sha512(), NULL) || memcmp(a, ref1b, 64)) {
		fprintf(stderr, "REFERENCE UNSTABLE (one-shot)\n");
		exit(2);
	}
	/* fixed key pair for this run; the signature is checked 3 times */
	kc = EVP_PKEY_CTX_new_id(EVP_PKEY_ED25519, NULL);
	c = EVP_MD_CTX_new();
	memcpy(sigmsg, data + 5, sizeof(sigmsg));
	if (!kc || !c || EVP_PKEY_keygen_init(kc) != 1 || EVP_PKEY_keygen(kc, &pkey) != 1 ||
	    EVP_DigestSignInit(c, NULL, NULL, NULL, pkey) != 1 ||
	    EVP_DigestSign(c, sig, &sl, sigmsg, sizeof(sigmsg)) != 1 || sl != 64 ||
	    sig_verify() != 1 || sig_verify() != 1 || sig_verify() != 1) {
		fprintf(stderr, "Ed25519 setup failed (or the glitch hit during setup)\n");
		exit(2);
	}
	EVP_MD_CTX_free(c);
	EVP_PKEY_CTX_free(kc);
}

/* ------------------------------------------------------------------ ctx */

struct fctx {			/* layout of SHA512_CTX */
	uint64_t h[8], nl, nh;
	unsigned char buf[128];
	unsigned int num, md_len;
};

static uint64_t ctx_gen;

static void ctx_expect(struct fctx *e, uint64_t g)
{
	int i;

	memset(e, 0, sizeof(*e));
	for (i = 0; i < 8; i++)
		e->h[i] = (0x6a09e667f3bcc908ULL * (i + 1)) ^ (g * 0x9e3779b97f4a7c15ULL);
	e->nl = 4096 + (g & 0xfff);
	e->md_len = 64;
}

static void ctx_bad(const char *what, const void *got, const void *want, const void *other)
{
	const unsigned char *g = got, *w = want;
	size_t i, first = CTXSZ, last = 0, cnt = 0, zero = 0;
	unsigned char again[CTXSZ];

	for (i = 0; i < CTXSZ; i++)
		if (g[i] != w[i]) {
			if (first == CTXSZ)
				first = i;
			last = i;
			cnt++;
			zero += !g[i];
		}
	memcpy(again, got, CTXSZ);	/* second read of the same memory */
	event("ctx-bad", "%s: %zu bytes differ, offsets %zu..%zu (%s), addr %p (line off %lu, page off %lu), second read %s",
	      what, cnt, first, last, zero == cnt ? "all zero" : "not zero", got,
	      ((unsigned long)got + first) & 63, ((unsigned long)got + first) & 4095,
	      memcmp(again, want, CTXSZ) ? "still bad" : "GOOD (transient)");
	hexdump("got", got, CTXSZ);
	hexdump("want", want, CTXSZ);
	if (other)
		hexdump("source of the copy", other, CTXSZ);
}

static void do_ctx(void)
{
	static const unsigned char zero[CTXSZ];
	struct fctx e, *p, *q;
	uint64_t g = ++ctx_gen;
	int i;

	p = calloc(1, CTXSZ);			/* OPENSSL_zalloc in sha512_newctx */
	q = malloc(CTXSZ);			/* sha512_dupctx */
	if (!p || !q)
		exit(2);
	if (memcmp(p, zero, CTXSZ))
		ctx_bad("calloc(216) memory not zero", p, zero, NULL);
	ctx_expect(&e, g);
	for (i = 0; i < 8; i++)			/* SHA512_Init: h, then the tail */
		p->h[i] = e.h[i];
	p->nl = 0;
	p->nh = 0;
	p->num = 0;
	p->md_len = 64;
	p->nl += e.nl;				/* "update": counters only, full blocks */
	if (memcmp(p, &e, CTXSZ))
		ctx_bad("context after init", p, &e, NULL);
	memcpy(q, p, CTXSZ);			/* *ret = *in */
	if (inject & M_CTX) {			/* -T: tail of the copy lost */
		inject &= ~M_CTX;
		memset((char *)q + 208, 0, 8);
	}
	if (memcmp(q, &e, CTXSZ))
		ctx_bad("copy of the context", q, &e, p);
	if (memcmp(p, &e, CTXSZ))		/* the source, read once more */
		ctx_bad("context after the copy", p, &e, NULL);
	memset(q, 0, CTXSZ);			/* OPENSSL_clear_free */
	free(q);
	memset(p, 0, CTXSZ);
	free(p);
	st[wid].ctx++;
}

/* ------------------------------------------------------------------ mem */

static uint64_t *region;
static uint32_t *blkgen;
static size_t nblk, curblk;
static uint64_t seed;

static inline uint64_t pat(const uint64_t *a, uint32_t gen)
{
	return ((uint64_t)(uintptr_t)a * 0x9e3779b97f4a7c15ULL) ^ seed ^ ((uint64_t)gen << 40) ^ gen;
}

static uint64_t pfn_of(const void *p)
{
	uint64_t v = 0;
	int fd = open("/proc/self/pagemap", O_RDONLY);

	if (fd < 0)
		return 0;
	if (pread(fd, &v, 8, ((uintptr_t)p / 4096) * 8) != 8)
		v = 0;
	close(fd);
	return v;	/* bits 0-54 pfn (root), 55 soft-dirty, 61 file/shmem, 63 present */
}

static void mem_bad(const char *when, uint64_t *blk, uint32_t gen)
{
	size_t n = BLK / 8, i, first = n, last = 0, cnt = 0, stale = 0, zero = 0, back = 0;

	for (i = 0; i < n; i++) {
		uint64_t v = blk[i];

		if (v == pat(&blk[i], gen))
			continue;
		if (first == n)
			first = i;
		last = i;
		cnt++;
		stale += gen && v == pat(&blk[i], gen - 1);
		zero += !v;
	}
	for (i = first; i <= last && first < n; i++)	/* read again */
		back += blk[i] == pat(&blk[i], gen);
	event("mem-bad", "%s: %zu words differ in block %zu, bytes %zu..%zu of the block, addr %p (line off %lu, page off %lu), %zu stale (previous generation) %zu zero, pagemap 0x%llx, second read: %zu of %zu words now good",
	      when, cnt, curblk, first * 8, last * 8 + 7, (void *)&blk[first],
	      (unsigned long)(uintptr_t)&blk[first] & 63, (unsigned long)(uintptr_t)&blk[first] & 4095,
	      stale, zero, (unsigned long long)pfn_of(&blk[first]), back, last - first + 1);
	if (first < n) {
		size_t a = first > 4 ? first - 4 : 0, len = (last - a + 5) * 8;

		if (len > 512)
			len = 512;
		hexdump("got (from 4 words before the first bad one)", &blk[a], len);
		logf_("  want at first bad word: %016llx (gen %u), previous gen %016llx\n",
		      (unsigned long long)pat(&blk[first], gen), gen,
		      (unsigned long long)pat(&blk[first], gen - 1));
	}
}

static void mem_setup(void)
{
	size_t sz = (size_t)o.mem_mib << 20, i;

	region = mmap(NULL, sz, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	if (region == MAP_FAILED)
		exit(2);
	if (o.hp)
		madvise(region, sz, o.hp > 0 ? MADV_HUGEPAGE : MADV_NOHUGEPAGE);
	nblk = sz / BLK;
	blkgen = calloc(nblk, sizeof(*blkgen));
	seed = 0x5851f42d4c957f2dULL * (wid + 1);
	for (i = 0; i < sz / 8; i++)
		region[i] = pat(&region[i], 0);
}

static void do_mem(void)
{
	uint64_t *blk = region + curblk * (BLK / 8);
	uint32_t g = blkgen[curblk];
	size_t n = BLK / 8, i;
	uint64_t bad = 0;

	if ((inject & M_MEM) && g) {		/* -T: one cache line back to the old data */
		inject &= ~M_MEM;
		for (i = 64; i < 72; i++)
			blk[i] = pat(&blk[i], g - 1);
	}
	for (i = 0; i < n; i++)			/* cold check: written long ago */
		bad |= blk[i] ^ pat(&blk[i], g);
	if (bad)
		mem_bad("cold check", blk, g);
	g++;
	for (i = 0; i < n; i++)
		blk[i] = pat(&blk[i], g);
	for (bad = 0, i = 0; i < n; i++)	/* hot check: just written */
		bad |= blk[i] ^ pat(&blk[i], g);
	if (bad)
		mem_bad("hot check", blk, g);
	blkgen[curblk] = g;
	curblk = (curblk + 1) % nblk;
	st[wid].mem++;
}

/* fresh anonymous memory: zero, takes a pattern, goes away */
static void do_fresh(size_t sz, int huge)
{
	size_t map = huge ? sz + (2 << 20) : sz, n = sz / 8, i, nz = 0, first = 0;
	uint64_t *m = mmap(NULL, map, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0), *p;
	uint64_t bad = 0;

	if (m == MAP_FAILED)
		return;
	p = huge ? (uint64_t *)(((uintptr_t)m + (2 << 20) - 1) & ~(uintptr_t)((2 << 20) - 1)) : m;
	if (huge)
		madvise(p, sz, MADV_HUGEPAGE);
	for (i = 0; i < n; i++)
		if (p[i]) {
			if (!nz)
				first = i;
			nz++;
		}
	if (nz) {
		event("fresh-nonzero", "%zu non-zero words in a new %s mapping of %zu KiB, first at byte %zu (page off %zu), pagemap 0x%llx",
		      nz, huge ? "MADV_HUGEPAGE" : "anonymous", sz >> 10, first * 8, (first * 8) & 4095,
		      (unsigned long long)pfn_of(&p[first]));
		hexdump("got", &p[first], 256);
	}
	for (i = 0; i < n; i++)
		p[i] = pat(&p[i], 7);
	for (i = 0; i < n; i++)
		bad |= p[i] ^ pat(&p[i], 7);
	if (bad) {
		for (i = 0; i < n && p[i] == pat(&p[i], 7); i++)
			;
		event("fresh-bad", "pattern lost in a new %s mapping, first bad byte %zu (page off %zu), value %016llx, pagemap 0x%llx",
		      huge ? "MADV_HUGEPAGE" : "anonymous", i * 8, (i * 8) & 4095,
		      (unsigned long long)p[i], (unsigned long long)pfn_of(&p[i]));
		hexdump("got", &p[i > 4 ? i - 4 : 0], 256);
	}
	munmap(m, map);
	st[wid].fresh++;
}

/* --------------------------------------------------------------- workers */

static void hex(char *out, const unsigned char *b, size_t n)
{
	size_t i;

	for (i = 0; i < n; i++)
		sprintf(out + 2 * i, "%02x", b[i]);
}

static int unhex(unsigned char *out, const char *s, size_t n)
{
	size_t i;
	unsigned int v;

	if (!s || strlen(s) != 2 * n)
		return -1;
	for (i = 0; i < n; i++) {
		if (sscanf(s + 2 * i, "%2x", &v) != 1)
			return -1;
		out[i] = v;
	}
	return 0;
}

/* the fresh process: argv = self --one <pub> <sig> <ref96> <ref261> */
static int one_shot(char **a)
{
	unsigned char pub[32], s[64], r1[64], r2[64], out[64];
	EVP_PKEY *k;
	EVP_MD_CTX *c;
	int i, r;

	if (unhex(pub, a[0], 32) || unhex(s, a[1], 64) || unhex(r1, a[2], 64) || unhex(r2, a[3], 64))
		return 2;
	for (i = 0; i < (int)sizeof(data); i++)
		data[i] = (unsigned char)(i * 131 + 7);
	memcpy(sigmsg, data + 5, sizeof(sigmsg));
	for (i = 0; i < 4; i++) {
		if (!EVP_Digest(data, 96, out, NULL, EVP_sha512(), NULL))
			return 10;		/* soft failure, the hashlib symptom */
		if (memcmp(out, r1, 64))
			return 11;
		if (!EVP_Digest(data + 3, 261, out, NULL, EVP_sha512(), NULL))
			return 12;
		if (memcmp(out, r2, 64))
			return 13;
	}
	k = EVP_PKEY_new_raw_public_key(EVP_PKEY_ED25519, NULL, pub, 32);
	c = EVP_MD_CTX_new();
	if (!k || !c || EVP_DigestVerifyInit(c, NULL, NULL, NULL, k) != 1)
		return 14;
	r = EVP_DigestVerify(c, s, 64, sigmsg, sizeof(sigmsg));
	return r == 1 ? 0 : 15;			/* 15: the ssh login symptom */
}

static void spawn_loop(double end)
{
	char pubh[65], sigh[129], r1[129], r2[129];
	unsigned char pub[32];
	size_t pl = sizeof(pub);
	char *argv[] = { (char *)o.self, "--one", pubh, sigh, r1, r2, NULL };

	EVP_PKEY_get_raw_public_key(pkey, pub, &pl);
	hex(pubh, pub, 32);
	hex(sigh, sig, 64);
	hex(r1, ref1a, 64);
	hex(r2, ref1b, 64);
	while (!stop && mono() < end) {
		pid_t pid;
		int status = 0;

		if (posix_spawn(&pid, o.self, NULL, NULL, argv, environ)) {
			event("spawn-error", "posix_spawn: %s", strerror(errno));
			sleep(1);
			continue;
		}
		while (waitpid(pid, &status, 0) < 0 && errno == EINTR)
			;
		if (!WIFEXITED(status) || WEXITSTATUS(status)) {
			static const char * const why[] = { "EVP_Digest 96 B returned 0", "sha512 96 B wrong",
				"EVP_Digest 261 B returned 0", "sha512 261 B wrong", "verify setup failed",
				"Ed25519 signature rejected" };
			int c = WIFEXITED(status) ? WEXITSTATUS(status) : -WTERMSIG(status);

			event("spawn-fail", "fresh process: %s (code %d)",
			      c >= 10 && c <= 15 ? why[c - 10] : c < 0 ? "killed by a signal" : "?", c);
		}
		st[wid].spawn++;
		st[wid].bursts++;
		if (o.sleep_us)
			usleep(o.sleep_us);
	}
}

static void on_sig(int s)
{
	(void)s;
	stop = 1;
}

static void worker(int w, int cpu, double end)
{
	struct timespec ts = { o.sleep_us / 1000000, (o.sleep_us % 1000000) * 1000L };
	unsigned long n = 0;
	int i;

	wid = w;
	st[w].pid = getpid();
	st[w].pin = cpu;
	if (cpu >= 0) {
		cpu_set_t set;

		CPU_ZERO(&set);
		CPU_SET(cpu, &set);
		if (sched_setaffinity(0, sizeof(set), &set)) {
			fprintf(stderr, "cpu%d: %s\n", cpu, strerror(errno));
			_exit(2);
		}
	}
	if (o.exec_mode) {
		spawn_loop(end);
		_exit(0);
	}
	if (o.modes & M_MEM)
		mem_setup();
	if (w)
		inject = 0;
	while (!stop && mono() < end) {
		for (i = 0; i < o.burst; i++) {
			if (o.modes & M_EVP)
				do_evp(i);
			if (o.modes & M_CTX)
				do_ctx();
		}
		if (o.modes & M_SIG)
			do_sig();
		if (o.modes & M_MEM)
			do_mem();
		if ((o.modes & M_FRESH) && !(n & 3))
			do_fresh(64 * 1024, 0);
		if ((o.modes & M_THP) && !(n & 63))
			do_fresh(4 << 20, 1);
		n++;
		st[w].bursts++;
		if (o.sleep_us)
			nanosleep(&ts, NULL);
	}
	_exit(0);
}

/* ---------------------------------------------------------------- parent */

static const char * const vmkeys[] = { "pgmigrate_success", "pgmigrate_fail", "compact_stall",
	"compact_success", "compact_daemon_wake", "thp_fault_alloc", "thp_fault_fallback",
	"thp_collapse_alloc", "thp_split_page", "pgscan_kswapd", "pgscan_direct",
	"pgsteal_kswapd", "pgsteal_direct", "pgfault", "pgmajfault", "pswpin", "pswpout" };
#define NVM (sizeof(vmkeys) / sizeof(vmkeys[0]))

static void vmstat(unsigned long long *v)
{
	static char b[1 << 16];
	size_t i;

	memset(v, 0, NVM * sizeof(*v));
	if (slurp("/proc/vmstat", b, sizeof(b)) <= 0)
		return;
	for (i = 0; i < NVM; i++) {
		char key[64], *p;

		snprintf(key, sizeof(key), "\n%s ", vmkeys[i]);
		p = strstr(b, key);
		if (p)
			v[i] = strtoull(p + strlen(key), NULL, 10);
	}
}

static void sysline(char *out, size_t sz)
{
	static const int pol[] = { 0, 4, 7 };
	char p[160], g[64], m[4096], *q;
	size_t k = 0;
	int i;

	for (i = 0; i < 3; i++) {
		snprintf(p, sizeof(p), "/sys/devices/system/cpu/cpufreq/policy%d/scaling_governor", pol[i]);
		if (slurp(p, g, sizeof(g)) <= 0)
			strcpy(g, "?");
		g[strcspn(g, "\n")] = 0;
		snprintf(p, sizeof(p), "/sys/devices/system/cpu/cpufreq/policy%d/stats/total_trans", pol[i]);
		k += snprintf(out + k, sz - k, "p%d %s trans %ld; ", pol[i], g, readlong(p));
	}
	if (slurp("/sys/kernel/mm/transparent_hugepage/enabled", g, sizeof(g)) > 0) {
		g[strcspn(g, "\n")] = 0;
		k += snprintf(out + k, sz - k, "thp %s; ", g);
	}
	if (slurp("/proc/meminfo", m, sizeof(m)) > 0) {
		q = strstr(m, "MemFree:");
		if (q)
			k += snprintf(out + k, sz - k, "MemFree %ld kB ", atol(q + 8));
		q = strstr(m, "\nCached:");
		if (q)
			k += snprintf(out + k, sz - k, "Cached %ld kB ", atol(q + 8));
		q = strstr(m, "\nDirty:");
		if (q)
			k += snprintf(out + k, sz - k, "Dirty %ld kB", atol(q + 7));
	}
}

static int parse_cpus(const char *s)
{
	char *dup = strdup(s), *tok, *sv;

	o.ncpu = 0;
	for (tok = strtok_r(dup, ",", &sv); tok; tok = strtok_r(NULL, ",", &sv)) {
		int a, b, n = sscanf(tok, "%d-%d", &a, &b);

		if (n < 1)
			return -1;
		if (n == 1)
			b = a;
		for (; a <= b && o.ncpu < MAXW; a++)
			o.cpus[o.ncpu++] = a;
	}
	free(dup);
	return o.ncpu ? 0 : -1;
}

static int parse_modes(const char *s)
{
	static const struct { const char *n; int m; } tab[] = { { "evp", M_EVP }, { "sig", M_SIG },
		{ "ctx", M_CTX }, { "mem", M_MEM }, { "fresh", M_FRESH }, { "thp", M_THP },
		{ "all", M_EVP | M_SIG | M_CTX | M_MEM | M_FRESH | M_THP } };
	char *dup = strdup(s), *tok, *sv;
	size_t i;

	o.modes = 0;
	for (tok = strtok_r(dup, ",", &sv); tok; tok = strtok_r(NULL, ",", &sv)) {
		for (i = 0; i < sizeof(tab) / sizeof(tab[0]); i++)
			if (!strcmp(tok, tab[i].n))
				break;
		if (i == sizeof(tab) / sizeof(tab[0]))
			return -1;
		o.modes |= tab[i].m;
	}
	free(dup);
	return o.modes ? 0 : -1;
}

static void usage(void)
{
	fputs("glitchprobe [-t SECONDS=120] [-c CPULIST=all] [-u] [-m MODES=evp,sig,ctx,mem]\n"
	      "            [-s SLEEP_US=2000] [-b PER_BURST=16] [-M MIB=8] [-H always|never]\n"
	      "            [-l LOG=/tmp/glitchprobe.log] [-x]\n"
	      " -c 4-7 or 0,4,7: one pinned worker per CPU;  -u: that many workers, not pinned\n"
	      " -m evp,sig,ctx,mem,fresh,thp or all;  -s 0: no sleep between bursts\n"
	      " -H madvise the mem region (THP on / off for this process only)\n"
	      " -x fresh-process test: each iteration fork+execs a SHA-512 + Ed25519 check\n"
	      " -T self-test: worker 0 fakes one fault per check (expect 3 EVENT lines)\n"
	      " EVENT lines on stdout, details (dumps, firmware DVFS log) in the log file\n", stderr);
	exit(2);
}

int main(int argc, char **argv)
{
	unsigned long long v0[NVM], v1[NVM];
	unsigned long tot[8] = { 0 };
	char line[1024];
	cpu_set_t aff;
	double t0, end;
	size_t k;
	int c, i, status, bad = 0;

	nullfd = open("/dev/null", O_WRONLY);
	if (argc == 6 && !strcmp(argv[1], "--one"))
		return one_shot(argv + 2);
	o.self = "/proc/self/exe";
	while ((c = getopt(argc, argv, "t:c:um:s:b:M:H:l:xTh")) != -1) {
		switch (c) {
		case 't': o.secs = atoi(optarg); break;
		case 'c': if (parse_cpus(optarg)) usage(); break;
		case 'u': o.unpinned = 1; break;
		case 'm': if (parse_modes(optarg)) usage(); break;
		case 's': o.sleep_us = atoi(optarg); break;
		case 'b': o.burst = atoi(optarg); break;
		case 'M': o.mem_mib = atoi(optarg); break;
		case 'H': o.hp = !strcmp(optarg, "always") ? 1 : !strcmp(optarg, "never") ? -1 : 0;
			  if (!o.hp) usage();
			  break;
		case 'l': o.log = optarg; break;
		case 'x': o.exec_mode = 1; break;
		case 'T': inject = M_EVP | M_CTX | M_MEM; break;
		default: usage();
		}
	}
	if (o.secs < 1 || o.burst < 1 || o.mem_mib < 1 || o.sleep_us < 0)
		usage();
	if (!o.ncpu) {
		sched_getaffinity(0, sizeof(aff), &aff);
		for (i = 0; i < CPU_SETSIZE && o.ncpu < MAXW; i++)
			if (CPU_ISSET(i, &aff))
				o.cpus[o.ncpu++] = i;
	}
	logfd = open(o.log, O_WRONLY | O_CREAT | O_APPEND, 0644);
	st = mmap(NULL, sizeof(*st) * MAXW, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
	if (st == MAP_FAILED)
		return 2;
	evp_setup();
	signal(SIGINT, on_sig);
	signal(SIGTERM, on_sig);

	sysline(line, sizeof(line));
	{
		char head[1400];
		int n = snprintf(head, sizeof(head),
				 "START glitchprobe %s%s modes 0x%x sleep %d us burst %d mem %d MiB hp %d, %d worker(s), %d s\n  %s\n",
				 o.exec_mode ? "-x " : "", o.unpinned ? "unpinned" : "pinned", o.modes,
				 o.sleep_us, o.burst, o.mem_mib, o.hp, o.ncpu, o.secs, line);

		out(head, n);
	}
	vmstat(v0);
	t0 = mono();
	end = t0 + o.secs;
	for (i = 0; i < o.ncpu; i++) {
		pid_t p = fork();

		if (p < 0)
			return 2;
		if (!p)
			worker(i, o.unpinned ? -1 : o.cpus[i], end);
	}
	for (i = 0; i < o.ncpu; i++) {
		pid_t p;

		while ((p = wait(&status)) < 0 && errno == EINTR)
			;
		if (p > 0 && (!WIFEXITED(status) || WEXITSTATUS(status))) {
			int n = snprintf(line, sizeof(line), "WORKER pid %d DIED: %s %d\n", (int)p,
					 WIFSIGNALED(status) ? "signal" : "exit",
					 WIFSIGNALED(status) ? WTERMSIG(status) : WEXITSTATUS(status));

			out(line, n);
			bad = 1;
		}
	}
	vmstat(v1);
	for (i = 0; i < o.ncpu; i++) {
		int n = snprintf(line, sizeof(line),
				 "w%d %s%d: %lu bursts, evp %lu sig %lu ctx %lu mem %lu fresh %lu spawn %lu, EVENTS %lu\n",
				 i, st[i].pin < 0 ? "unpinned" : "cpu", st[i].pin < 0 ? i : st[i].pin,
				 st[i].bursts, st[i].evp, st[i].sig, st[i].ctx, st[i].mem, st[i].fresh,
				 st[i].spawn, st[i].events);

		out(line, n);
		tot[0] += st[i].bursts; tot[1] += st[i].evp; tot[2] += st[i].sig; tot[3] += st[i].ctx;
		tot[4] += st[i].mem; tot[5] += st[i].fresh; tot[6] += st[i].spawn; tot[7] += st[i].events;
	}
	k = snprintf(line, sizeof(line), "vmstat delta:");
	for (i = 0; i < (int)NVM; i++)
		if (v1[i] != v0[i])
			k += snprintf(line + k, sizeof(line) - k, " %s %llu", vmkeys[i], v1[i] - v0[i]);
	k += snprintf(line + k, sizeof(line) - k, "\n");
	out(line, k);
	sysline(line, sizeof(line));
	{
		char tail[1400];
		int n = snprintf(tail, sizeof(tail),
				 "  %s\nTOTAL %.0f s: %lu bursts, evp %lu sig %lu ctx %lu mem %lu fresh %lu spawn %lu, EVENTS %lu%s\n",
				 line, mono() - t0, tot[0], tot[1], tot[2], tot[3], tot[4], tot[5], tot[6],
				 tot[7], bad ? " (a worker died)" : "");

		out(tail, n);
	}
	return tot[7] || bad ? 1 : 0;
}
