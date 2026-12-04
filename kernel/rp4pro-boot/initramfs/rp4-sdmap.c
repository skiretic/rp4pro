/*
 * rp4-sdmap: map a contiguous file on the (read-only mounted) microSD exFAT
 * partition to its raw byte extent, so the initramfs can use it without ever
 * mounting the exFAT read-write (research/sd-install.md).
 *
 *   rp4-sdmap map FILE           print "DEV OFFSET SIZE" (bytes) when FILE is one
 *                                contiguous run on DEV and its content read through
 *                                the filesystem equals the raw bytes at OFFSET
 *   rp4-sdmap loop FILE [ro]     map, then attach a loop device on DEV with
 *                                lo_offset=OFFSET lo_sizelimit=SIZE (direct I/O
 *                                when the kernel accepts it); print /dev/loopN
 *   rp4-sdmap pread EXT [LEN]    raw read of the first LEN (default 4096) bytes
 *   rp4-sdmap pwrite EXT         write stdin (<= 4096 bytes, zero padded) at the
 *                                start of the extent, O_DIRECT + O_SYNC.  Refuses
 *                                unless the current raw bytes AND the new data
 *                                start with the bootstate magic "RP4BS1".
 *   rp4-sdmap key CODE...        exit 0 (and print "CODE eventN NAME") if any
 *                                input device reports one of the key codes held
 *                                now (EVIOCGKEY); 114 = VOLUMEDOWN, 115 = VOLUMEUP
 *
 * EXT is either a FILE (mapped as above) or "@DEV:OFFSET:SIZE" (as printed by
 * map; used after switch_root, where the file is not re-mapped).
 *
 * Why the checks: FIBMAP is asked for one block per exFAT cluster (cluster size
 * from the boot sector) plus the last block; every answer must be first + i,
 * a zero answer (hole, or beyond the exFAT valid data length) fails.  Then 4 KiB
 * at the start, the middle and the end are read through the file (O_DIRECT) and
 * from the device and compared.  A file that was moved, truncated, fragmented
 * or rewritten elsewhere (by Android or a PC) fails one of the two, and the
 * caller falls back to the rescue shell instead of writing over other data.
 *
 * Build (OrbStack VM, native aarch64): gcc -static -Os -Wall -o rp4-sdmap rp4-sdmap.c && strip rp4-sdmap
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/fs.h>
#include <linux/input.h>
#include <linux/loop.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

#define MAGIC "RP4BS1"
#define CHUNK 4096

static const char *prog = "rp4-sdmap";

static int die(const char *fmt, const char *a, int err)
{
	fprintf(stderr, "%s: ", prog);
	fprintf(stderr, fmt, a);
	if (err)
		fprintf(stderr, ": %s", strerror(err));
	fputc('\n', stderr);
	return 1;
}

struct ext {
	char dev[PATH_MAX];
	unsigned long long off, size;
};

static int dev_of(dev_t d, char *out, size_t n)
{
	char p[128], line[256];
	FILE *f;

	snprintf(p, sizeof(p), "/sys/dev/block/%u:%u/uevent", major(d), minor(d));
	f = fopen(p, "r");
	if (!f)
		return -1;
	while (fgets(line, sizeof(line), f)) {
		if (!strncmp(line, "DEVNAME=", 8)) {
			line[strcspn(line, "\n")] = 0;
			snprintf(out, n, "/dev/%s", line + 8);
			fclose(f);
			return 0;
		}
	}
	fclose(f);
	return -1;
}

static void *abuf(size_t n)
{
	void *p = NULL;

	if (posix_memalign(&p, 4096, n))
		return NULL;
	memset(p, 0, n);
	return p;
}

/* read len bytes at pos; try O_DIRECT first (bypasses stale page cache) */
static int read_at(const char *path, unsigned long long pos, void *buf, size_t len)
{
	int fd = open(path, O_RDONLY | O_DIRECT);
	ssize_t r;

	if (fd < 0)
		fd = open(path, O_RDONLY);
	if (fd < 0)
		return -1;
	r = pread(fd, buf, len, pos);
	if (r < 0 && errno == EINVAL) {	/* O_DIRECT refused: buffered, drop cache first */
		close(fd);
		fd = open(path, O_RDONLY);
		if (fd < 0)
			return -1;
		posix_fadvise(fd, pos, len, POSIX_FADV_DONTNEED);
		r = pread(fd, buf, len, pos);
	}
	close(fd);
	return r == (ssize_t)len ? 0 : -1;
}

static int do_map(const char *file, struct ext *e)
{
	struct stat st;
	int fd, bs = 0, step = 1;
	unsigned long long nblk, i, devsize = 0;
	int b0, b;
	unsigned char *vbr, *x, *y;
	int dfd;

	fd = open(file, O_RDONLY);
	if (fd < 0)
		return die("open %s", file, errno);
	if (fstat(fd, &st) || !S_ISREG(st.st_mode)) {
		close(fd);
		return die("%s is not a regular file", file, 0);
	}
	if (st.st_size < CHUNK || st.st_size % 512) {
		close(fd);
		return die("%s: size must be >= 4096 and a multiple of 512", file, 0);
	}
	if (dev_of(st.st_dev, e->dev, sizeof(e->dev))) {
		close(fd);
		return die("%s: cannot find the block device it lives on", file, 0);
	}
	if (ioctl(fd, FIGETBSZ, &bs) || bs < 512) {
		close(fd);
		return die("FIGETBSZ %s", file, errno);
	}
	/* exFAT boot sector: cluster = 2^(BytesPerSectorShift + SectorsPerClusterShift) */
	vbr = abuf(4096);
	dfd = open(e->dev, O_RDONLY);
	if (!vbr || dfd < 0) {
		close(fd);
		return die("open %s", e->dev, errno);
	}
	if (pread(dfd, vbr, 512, 0) == 512 && !memcmp(vbr + 3, "EXFAT   ", 8)) {
		unsigned long long cl = 1ULL << (vbr[108] + vbr[109]);

		if (cl >= (unsigned)bs && cl % bs == 0)
			step = cl / bs;
	} else {
		fprintf(stderr, "%s: %s is not exFAT, checking every block\n", prog, e->dev);
	}
	ioctl(dfd, BLKGETSIZE64, &devsize);
	close(dfd);
	free(vbr);

	nblk = (st.st_size + bs - 1) / bs;
	if (nblk > INT_MAX) {
		close(fd);
		return die("%s too large for FIBMAP", file, 0);
	}
	b0 = 0;
	if (ioctl(fd, FIBMAP, &b0) || b0 <= 0) {
		close(fd);
		return die("FIBMAP %s block 0 (unmapped, or no CAP_SYS_RAWIO)", file, errno);
	}
	/* one block per cluster, then the last block */
	for (i = 0;; i += step) {
		if (i >= nblk)
			i = nblk - 1;
		b = (int)i;
		if (ioctl(fd, FIBMAP, &b) || b != b0 + (int)i) {
			close(fd);
			fprintf(stderr, "%s: %s is not contiguous (block %llu -> %d, expected %llu)\n",
				prog, file, i, b, (unsigned long long)b0 + i);
			return 1;
		}
		if (i == nblk - 1)
			break;
	}
	close(fd);
	e->off = (unsigned long long)b0 * bs;
	e->size = st.st_size;
	if (devsize && e->off + e->size > devsize)
		return die("%s: extent past the end of the device", file, 0);

	/* content check: start, middle, end */
	x = abuf(CHUNK);
	y = abuf(CHUNK);
	if (!x || !y)
		return die("out of memory", "", 0);
	{
		unsigned long long pos[3] = { 0, (e->size / 2) & ~4095ULL, e->size - CHUNK };
		int k;

		for (k = 0; k < 3; k++) {
			if (read_at(file, pos[k], x, CHUNK) || read_at(e->dev, e->off + pos[k], y, CHUNK)) {
				free(x);
				free(y);
				return die("read for the content check failed (%s)", file, errno);
			}
			if (memcmp(x, y, CHUNK)) {
				free(x);
				free(y);
				fprintf(stderr, "%s: %s: file bytes at %llu differ from %s at %llu\n",
					prog, file, pos[k], e->dev, e->off + pos[k]);
				return 1;
			}
		}
	}
	free(x);
	free(y);
	return 0;
}

static int get_ext(const char *arg, struct ext *e)
{
	if (arg[0] == '@') {
		char dev[PATH_MAX];
		unsigned long long off, size;

		if (sscanf(arg + 1, "%4095[^:]:%llu:%llu", dev, &off, &size) != 3 || off % 512 || size < CHUNK)
			return die("bad extent %s (want @DEV:OFFSET:SIZE)", arg, 0);
		snprintf(e->dev, sizeof(e->dev), "%s", dev);
		e->off = off;
		e->size = size;
		return 0;
	}
	return do_map(arg, e);
}

static int do_loop(const char *file, int ro)
{
	struct ext e;
	struct loop_config cfg;
	int ctl, n, lfd, bfd, rc;
	char lp[64];

	if (do_map(file, &e))
		return 1;
	ctl = open("/dev/loop-control", O_RDWR);
	if (ctl < 0)
		return die("open /dev/loop-control", "", errno);
	n = ioctl(ctl, LOOP_CTL_GET_FREE);
	close(ctl);
	if (n < 0)
		return die("LOOP_CTL_GET_FREE", "", errno);
	snprintf(lp, sizeof(lp), "/dev/loop%d", n);
	for (rc = 0; rc < 50 && (lfd = open(lp, O_RDWR)) < 0; rc++)
		usleep(100000);
	if (lfd < 0)
		return die("open %s", lp, errno);
	bfd = open(e.dev, ro ? O_RDONLY : O_RDWR);
	if (bfd < 0)
		return die("open %s", e.dev, errno);
	memset(&cfg, 0, sizeof(cfg));
	cfg.fd = bfd;
	cfg.info.lo_offset = e.off;
	cfg.info.lo_sizelimit = e.size;
	cfg.info.lo_flags = LO_FLAGS_DIRECT_IO | (ro ? LO_FLAGS_READ_ONLY : 0);
	snprintf((char *)cfg.info.lo_file_name, LO_NAME_SIZE, "%s", file);
	rc = ioctl(lfd, LOOP_CONFIGURE, &cfg);
	if (rc && errno == EINVAL) {
		cfg.info.lo_flags &= ~LO_FLAGS_DIRECT_IO;
		rc = ioctl(lfd, LOOP_CONFIGURE, &cfg);
	}
	if (rc)
		return die("LOOP_CONFIGURE %s", lp, errno);
	close(bfd);
	close(lfd);
	printf("%s\n", lp);
	fprintf(stderr, "%s: %s = %s offset %llu size %llu\n", prog, lp, e.dev, e.off, e.size);
	return 0;
}

static int do_pread(const char *arg, const char *lenarg)
{
	struct ext e;
	size_t len = lenarg ? strtoul(lenarg, NULL, 0) : CHUNK;
	unsigned char *b;

	if (get_ext(arg, &e))
		return 1;
	if (len == 0 || len > CHUNK || len > e.size)
		return die("bad length %s", lenarg, 0);
	b = abuf(CHUNK);
	if (!b || read_at(e.dev, e.off, b, CHUNK))
		return die("raw read %s", e.dev, errno);
	return fwrite(b, 1, len, stdout) == len ? 0 : 1;
}

static int do_pwrite(const char *arg)
{
	struct ext e;
	unsigned char *nb, *cur;
	size_t n = 0, r;
	int fd;

	if (get_ext(arg, &e))
		return 1;
	nb = abuf(CHUNK);
	cur = abuf(CHUNK);
	if (!nb || !cur)
		return die("out of memory", "", 0);
	while (n < CHUNK && (r = fread(nb + n, 1, CHUNK - n, stdin)) > 0)
		n += r;
	if (fgetc(stdin) != EOF)
		return die("more than %s bytes on stdin", "4096", 0);
	if (n < 6 || memcmp(nb, MAGIC, 6))
		return die("new data does not start with %s", MAGIC, 0);
	if (read_at(e.dev, e.off, cur, CHUNK))
		return die("raw read %s", e.dev, errno);
	if (memcmp(cur, MAGIC, 6))
		return die("raw bytes at the extent do not start with %s: refusing to write", MAGIC, 0);
	fd = open(e.dev, O_WRONLY | O_DIRECT | O_SYNC);
	if (fd < 0)
		return die("open %s for writing", e.dev, errno);
	if (pwrite(fd, nb, CHUNK, e.off) != CHUNK) {
		close(fd);
		return die("raw write %s", e.dev, errno);
	}
	fsync(fd);
	close(fd);
	if (read_at(e.dev, e.off, cur, CHUNK) || memcmp(cur, nb, CHUNK))
		return die("read-back after write differs (%s)", e.dev, 0);
	return 0;
}

#define NBITS(x) ((((x) - 1) / (8 * sizeof(long))) + 1)
static int test_bit(int b, const unsigned long *a)
{
	return (a[b / (8 * sizeof(long))] >> (b % (8 * sizeof(long)))) & 1;
}

static int do_key(int argc, char **argv)
{
	DIR *d = opendir("/dev/input");
	struct dirent *de;
	int i;

	if (!d)
		return 1;
	while ((de = readdir(d))) {
		unsigned long have[NBITS(KEY_MAX + 1)], down[NBITS(KEY_MAX + 1)];
		char p[300], name[128] = "?";
		int fd;

		if (strncmp(de->d_name, "event", 5))
			continue;
		snprintf(p, sizeof(p), "/dev/input/%s", de->d_name);
		fd = open(p, O_RDONLY | O_NONBLOCK);
		if (fd < 0)
			continue;
		memset(have, 0, sizeof(have));
		memset(down, 0, sizeof(down));
		if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(have)), have) < 0 ||
		    ioctl(fd, EVIOCGKEY(sizeof(down)), down) < 0) {
			close(fd);
			continue;
		}
		ioctl(fd, EVIOCGNAME(sizeof(name)), name);
		close(fd);
		for (i = 0; i < argc; i++) {
			int c = atoi(argv[i]);

			if (c > 0 && c <= KEY_MAX && test_bit(c, have) && test_bit(c, down)) {
				printf("%d %s %s\n", c, de->d_name, name);
				closedir(d);
				return 0;
			}
		}
	}
	closedir(d);
	return 1;
}

int main(int argc, char **argv)
{
	struct ext e;

	if (argc >= 3 && !strcmp(argv[1], "map")) {
		if (do_map(argv[2], &e))
			return 1;
		printf("%s %llu %llu\n", e.dev, e.off, e.size);
		return 0;
	}
	if (argc >= 3 && !strcmp(argv[1], "loop"))
		return do_loop(argv[2], argc >= 4 && !strcmp(argv[3], "ro"));
	if (argc >= 3 && !strcmp(argv[1], "pread"))
		return do_pread(argv[2], argc >= 4 ? argv[3] : NULL);
	if (argc == 3 && !strcmp(argv[1], "pwrite"))
		return do_pwrite(argv[2]);
	if (argc >= 3 && !strcmp(argv[1], "key"))
		return do_key(argc - 2, argv + 2);
	fprintf(stderr, "usage: %s map FILE | loop FILE [ro] | pread EXT [LEN] | pwrite EXT | key CODE...\n"
		"  EXT = FILE or @DEV:OFFSET:SIZE\n", prog);
	return 2;
}
