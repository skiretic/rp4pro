/* emu.c: runs rp4pro_sgm41513_probe() against an emulated SGM41513 register file (check30).  Prints one line per scenario. */
#include <stdlib.h>
#include <string.h>
#include <linux/bitfield.h>
#include DRV
static u8 regs[16]; static int rd_fail, wr_fail, wr_ignore, nwr, nrd09, crit;
static char wlog[256];
int i2c_smbus_read_byte_data(struct i2c_client *c, u8 reg)
{ if (reg == 0x09 || reg == 0x0e) nrd09++; if (rd_fail || reg > 0x0f) return -ENXIO; return regs[reg]; }
int i2c_smbus_write_byte_data(struct i2c_client *c, u8 reg, u8 v)
{ char t[16]; if (wr_fail) return -EIO; snprintf(t, sizeof t, "%02x:%02x ", reg, v); strcat(wlog, t); nwr++;
  if (reg > 0x0f)
		return -ENXIO;
	if (!wr_ignore)
		regs[reg] = v;
	return 0; }
void emu_log(const char *lvl, const char *fmt, ...) { if (!strcmp(lvl, "crit")) crit++; }
static void run(const char *name, const char *init, int rf, int wf, int wi)
{
	struct i2c_client c = { .addr = 0x1a }; int i, ret;
	for (i = 0; i < 16; i++) regs[i] = (u8)strtoul(init + 3 * i, NULL, 16);
	rd_fail = rf; wr_fail = wf; wr_ignore = wi; nwr = nrd09 = crit = 0; wlog[0] = 0;
	ret = rp4pro_sgm41513_probe(&c);
	printf("%s ret=%d writes=[%s] final=", name, ret, wlog);
	for (i = 0; i < 16; i++) printf("%02x%s", regs[i], i < 15 ? " " : "");
	printf(" rd09_0e=%d crit=%d\n", nrd09, crit);
}
int main(void)
{
	/* 00..0f; 09/0e = latched (left as stock's) */
	run("stock", "04 9b b0 fd 88 87 e0 4c 34 00 a0 00 75 01 80 00", 0, 0, 0);
	run("handoff", "04 8b b0 fd 88 87 e0 4c 24 00 a0 00 75 01 80 00", 0, 0, 0);
	run("por", "17 1a b4 aa 58 bf 66 4c 34 80 a0 00 75 01 80 00", 0, 0, 0);
	run("sgm41513ad", "04 9b b0 fd 88 87 e0 4c 34 00 a0 08 75 01 80 00", 0, 0, 0);
	run("foreignpn", "04 9b b0 fd 88 87 e0 4c 34 00 a0 10 75 01 80 00", 0, 0, 0);
	run("nack", "04 9b b0 fd 88 87 e0 4c 34 00 a0 00 75 01 80 00", 1, 0, 0);
	run("wrfail", "04 9b b0 fd 88 87 e0 4c 34 00 a0 00 75 01 80 00", 0, 1, 0);
	run("stuck", "04 9b b0 fd 88 87 e0 4c 34 00 a0 00 75 01 80 00", 0, 0, 1);
	run("otgon", "04 bb b0 fd 8f 97 e0 4c 34 00 a0 00 75 01 80 00", 0, 0, 0);
	return 0;
}
