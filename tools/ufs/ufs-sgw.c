/*
 * ufs-sgw: negative test of the rp4pro UFS write guard on a LUN without a
 * write window (image 28w write proof, tools/ufs/ufs-wproof.sh).
 *
 *   ufs-sgw /dev/sdX LBA
 *
 * Reads logical block LBA of the disk (read only, plain pread), then sends
 * ONE SCSI WRITE(10) of exactly those bytes to that same LBA through SG_IO.
 * The block-layer read-only flag of a write-protected disk does not stop
 * SG_IO for root (CAP_SYS_RAWIO), so the command reaches the UFS host,
 * where the guard must complete it with CHECK CONDITION / DATA PROTECT
 * (sense key 7, ASC 0x27) without sending it to the device.  Because the
 * payload is the block's own content, even a broken guard changes nothing.
 *
 * Exit: 0 = refused with DATA PROTECT/0x27 (expected), 1 = the write
 * completed GOOD (guard did not refuse it), 2 = anything else / usage.
 * Build (static aarch64): gcc -static -O2 -Wall -o ufs-sgw ufs-sgw.c
 */
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <linux/fs.h>
#include <scsi/sg.h>

/* 0 = refused with DATA PROTECT / ASC 0x27, 1 = completed GOOD, 2 = other */
static int verdict(const char *dev, unsigned long long lba, int bs,
		   const struct sg_io_hdr *io, const unsigned char *sense)
{
	int key = 0, asc = 0, ascq = 0;

	if (io->sb_len_wr >= 14 && (sense[0] & 0x7f) >= 0x70 && (sense[0] & 0x7f) <= 0x71) {
		key = sense[2] & 0xf; asc = sense[12]; ascq = sense[13];
	} else if (io->sb_len_wr >= 4 && (sense[0] & 0x7f) >= 0x72 && (sense[0] & 0x7f) <= 0x73) {
		key = sense[1] & 0xf; asc = sense[2]; ascq = sense[3];
	}
	printf("ufs-sgw %s LBA %llu (%d B, own content): status 0x%02x host 0x%x driver 0x%x sense key 0x%x asc 0x%02x ascq 0x%02x\n",
	       dev, lba, bs, io->status, io->host_status, io->driver_status, key, asc, ascq);
	if (io->status == 0 && io->host_status == 0 && io->driver_status == 0) {
		printf("ufs-sgw: WRITE COMPLETED (not refused)\n");
		return 1;
	}
	if (io->status == 0x02 && key == 0x7 && asc == 0x27) {
		printf("ufs-sgw: refused with DATA PROTECT / write protected (expected)\n");
		return 0;
	}
	printf("ufs-sgw: unexpected result\n");
	return 2;
}

#ifdef UFS_SGW_SELFTEST
/* verdict() on canned results: each case must give its expected code */
int main(void)
{
	struct { unsigned char st, s0, k, asc; int len, want; const char *what; } t[] = {
		{ 0x02, 0x70, 0x7, 0x27, 18, 0, "fixed sense DATA PROTECT/27 (the guard)" },
		{ 0x02, 0x72, 0x7, 0x27, 8, 0, "descriptor sense DATA PROTECT/27" },
		{ 0x00, 0x00, 0x0, 0x00, 0, 1, "GOOD (write went through)" },
		{ 0x02, 0x70, 0x5, 0x20, 18, 2, "ILLEGAL REQUEST/20" },
		{ 0x02, 0x70, 0x7, 0x24, 18, 2, "DATA PROTECT with another ASC" },
		{ 0x02, 0x70, 0x7, 0x27, 0, 2, "CHECK CONDITION without sense" },
		{ 0x18, 0x00, 0x0, 0x00, 0, 2, "RESERVATION CONFLICT" },
	};
	unsigned int i, bad = 0;

	for (i = 0; i < sizeof(t) / sizeof(t[0]); i++) {
		struct sg_io_hdr io;
		unsigned char sense[32];
		int r;

		memset(&io, 0, sizeof(io));
		memset(sense, 0, sizeof(sense));
		io.status = t[i].st;
		io.sb_len_wr = t[i].len;
		sense[0] = t[i].s0;
		if (t[i].s0 == 0x72) {
			sense[1] = t[i].k; sense[2] = t[i].asc;
		} else {
			sense[2] = t[i].k; sense[12] = t[i].asc;
		}
		r = verdict("selftest", i, 4096, &io, sense);
		printf("selftest %u %s: got %d want %d %s\n", i, t[i].what, r, t[i].want, r == t[i].want ? "ok" : "MISMATCH");
		bad += r != t[i].want;
	}
	printf("selftest: %u mismatches\n", bad);
	return bad ? 1 : 0;
}
#else
int main(int argc, char **argv)
{
	unsigned char cdb[10], sense[32], *buf;
	struct sg_io_hdr io;
	unsigned long long lba, nsect;
	char *end;
	int fd, bs = 0;
	ssize_t n;

	if (argc != 3) {
		fprintf(stderr, "usage: ufs-sgw /dev/sdX LBA\n");
		return 2;
	}
	errno = 0;
	lba = strtoull(argv[2], &end, 10);
	if (errno || *end || end == argv[2] || lba > 0xffffffffULL) {
		fprintf(stderr, "bad LBA %s\n", argv[2]);
		return 2;
	}
	fd = open(argv[1], O_RDONLY);
	if (fd < 0) {
		perror(argv[1]);
		return 2;
	}
	if (ioctl(fd, BLKSSZGET, &bs) || bs <= 0 || bs > 65536 ||
	    ioctl(fd, BLKGETSIZE64, &nsect)) {
		perror("BLKSSZGET/BLKGETSIZE64");
		return 2;
	}
	if (lba >= nsect / bs) {
		fprintf(stderr, "LBA %llu beyond the disk (%llu blocks)\n", lba, nsect / bs);
		return 2;
	}
	buf = malloc(bs);
	if (!buf)
		return 2;
	n = pread(fd, buf, bs, (off_t)(lba * bs));
	if (n != bs) {
		fprintf(stderr, "read of LBA %llu failed (%zd): %s\n", lba, n, strerror(errno));
		return 2;
	}
	memset(cdb, 0, sizeof(cdb));
	cdb[0] = 0x2a;			/* WRITE(10) */
	cdb[2] = lba >> 24;
	cdb[3] = lba >> 16;
	cdb[4] = lba >> 8;
	cdb[5] = lba;
	cdb[8] = 1;			/* one block */
	memset(&io, 0, sizeof(io));
	memset(sense, 0, sizeof(sense));
	io.interface_id = 'S';
	io.dxfer_direction = SG_DXFER_TO_DEV;
	io.cmd_len = sizeof(cdb);
	io.cmdp = cdb;
	io.dxfer_len = bs;
	io.dxferp = buf;
	io.mx_sb_len = sizeof(sense);
	io.sbp = sense;
	io.timeout = 10000;
	if (ioctl(fd, SG_IO, &io) < 0) {
		fprintf(stderr, "SG_IO: %s\n", strerror(errno));
		return 2;
	}
	return verdict(argv[1], lba, bs, &io, sense);
}
#endif
