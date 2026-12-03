/*
 * reboot-mode: restart with a reboot-mode argument (LINUX_REBOOT_CMD_RESTART2).
 * Installed as /bin/reboot-bootloader and /bin/reboot-recovery (mode taken from
 * the program name) or called as "reboot-mode <mode>".  The kernel's
 * syscon-reboot-mode driver writes the mode into the RGU nonrst register
 * (0x10007024, mask 0xf; bootloader = 3, recovery = 2) as the stock kernel did.
 */
#include <linux/reboot.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	const char *mode = NULL, *p = strrchr(argv[0], '/');

	p = p ? p + 1 : argv[0];
	if (!strncmp(p, "reboot-", 7) && strcmp(p, "reboot-mode"))
		mode = p + 7;
	if (argc > 1)
		mode = argv[1];
	if (!mode || !*mode) {
		fprintf(stderr, "usage: reboot-mode <bootloader|recovery|...>\n");
		return 2;
	}
	sync();
	syscall(SYS_reboot, LINUX_REBOOT_MAGIC1, LINUX_REBOOT_MAGIC2,
		LINUX_REBOOT_CMD_RESTART2, mode);
	perror("reboot");
	return 1;
}
