/* emu.c: runs rp4pro-dpxbar (the committed driver source, -DDRV) against an emulated i2c6 0x50 crossbar (check32dp).
 * Chip model (stock capture, research/dp-altmode.md S0.3): answers only while GPIO112 AND GPIO113 are high and at least
 * EMU_READY_MS after GPIO112 went high; GPIO112 low -> high resets it to the power-on bytes; no register pointer: a read
 * returns bytes 0.. (the I2C-block read's command byte must be 0), a write stores bytes from byte 0 on (0..2 read-only).
 * One line per scenario: transfers in order, GPIO112 history, final bytes, warn/err counts, return values. */
#include <linux/bitfield.h>
#include DRV
#define EMU_READY_MS 5
static const u8 por[13] = { 0x13, 0x12, 0x20, 0x02, 0x00, 0x07, 0x07, 0x07, 0x07, 0xe0, 0xfc, 0xfc, 0x71 };
static u8 regs[13];
static int g112 = -1, g113 = -1, g112_dir = 1, g113_dir = 1, nack_always, wr_ignore, gpio_err, nwarn, nerr, badcmd, locked, lockerr;
static unsigned long t_on, minage;
unsigned long jiffies = 100000;
static char xlog[2048], ghist[128];
static struct gpio_desc d112 = { 112 }, d113 = { 113 };
static struct typec_switch_dev swdev; static struct typec_mux_dev muxdev;
static typec_switch_set_fn_t sw_set; static typec_mux_set_fn_t mux_set;
static int rets_nonzero;
static void lg(const char *s) { strcat(xlog, s); }
void msleep(unsigned int ms) { jiffies += ms; }
void emu_mutex_lock(struct mutex *m) { if (m->locked) lockerr++; m->locked = 1; locked = 1; }
void emu_mutex_unlock(struct mutex *m) { if (!m->locked) lockerr++; m->locked = 0; locked = 0; }
void emu_log(const char *lvl, const char *fmt, ...) { if (!strcmp(lvl, "warn")) nwarn++; if (!strcmp(lvl, "err")) nerr++; }
static void age(void) { if (g112 == 1 && jiffies - t_on < minage) minage = jiffies - t_on; }
static int answers(void) { age(); return !nack_always && g112 == 1 && g113 == 1 && jiffies - t_on >= EMU_READY_MS; }
int i2c_smbus_read_i2c_block_data(const struct i2c_client *c, u8 cmd, u8 len, u8 *v)
{
	char t[16];
	if (cmd != 0) badcmd++;
	if (!answers()) { lg("NACK-R "); return -ENXIO; }
	if (len > 13) len = 13;
	memcpy(v, regs, len);
	snprintf(t, sizeof t, "R%u ", len); lg(t);
	return len;
}
int i2c_master_send(const struct i2c_client *c, const char *buf, int n)
{
	char t[8]; int i;
	if (!answers()) { lg("NACK-W "); return -ENXIO; }
	lg("W[");
	for (i = 0; i < n; i++) { snprintf(t, sizeof t, i ? " %02x" : "%02x", (u8)buf[i]); lg(t); }
	lg("] ");
	if (!wr_ignore)
		for (i = 3; i < n && i < 13; i++) regs[i] = (u8)buf[i];
	return n;
}
struct gpio_desc *devm_gpiod_get(struct device *dev, const char *con, enum gpiod_flags f)
{
	if (!strcmp(con, "power")) return gpio_err ? ERR_PTR(-EBUSY) : &d113;
	if (!strcmp(con, "enable")) return &d112;
	return ERR_PTR(-ENOENT);
}
int gpiod_get_direction(struct gpio_desc *d) { return d->id == 112 ? g112_dir : g113_dir; }
int gpiod_get_value_cansleep(const struct gpio_desc *d) { return d->id == 112 ? g112 : g113; }
static void set112(int v)
{
	char t[4];
	if (v && g112 != 1) { t_on = jiffies; memcpy(regs, por, 13); }
	if (v != g112) { snprintf(t, sizeof t, "%d", v); strcat(ghist, t); }
	g112 = v;
}
int gpiod_direction_output(struct gpio_desc *d, int v)
{ if (d->id == 112) { g112_dir = 0; set112(v); } else { g113_dir = 0; g113 = v; } return 0; }
int gpiod_set_value_cansleep(struct gpio_desc *d, int v)
{ if (!d) return 0; if (d->id == 112) set112(v); else g113 = v; return 0; }
struct typec_switch_dev *typec_switch_register(struct device *p, const struct typec_switch_desc *d)
{ swdev.drvdata = d->drvdata; sw_set = d->set; return &swdev; }
struct typec_mux_dev *typec_mux_register(struct device *p, const struct typec_mux_desc *d)
{ muxdev.drvdata = d->drvdata; mux_set = d->set; return &muxdev; }
static struct typec_altmode dpalt = { USB_TYPEC_DP_SID };
static void mux(struct typec_altmode *a, unsigned long m)
{ struct typec_mux_state s = { a, m, NULL }; if (mux_set(&muxdev, &s)) rets_nonzero++; if (locked) lockerr++; }
static void sw(enum typec_orientation o) { if (sw_set(&swdev, o)) rets_nonzero++; if (locked) lockerr++; }
static void run(const char *name, const char *acts, int nack, int wri, int boot112, int gerr)
{
	struct i2c_adapter ad = { I2C_FUNC_I2C | I2C_FUNC_SMBUS_READ_I2C_BLOCK };
	struct i2c_client c = { .adapter = &ad, .addr = 0x50 };
	char buf[256], out[512] = "";
	const char *p;
	int i, pr = -999;
	g112 = boot112; g113 = 0; minage = 999999; g112_dir = 1; g113_dir = 1; nack_always = nack; wr_ignore = wri; gpio_err = gerr;
	nwarn = nerr = badcmd = lockerr = rets_nonzero = 0; xlog[0] = 0; ghist[0] = 0; jiffies += 100000; t_on = 0;
	memcpy(regs, por, 13);
	for (p = acts; *p; p++) {
		switch (*p) {
		case 'p': pr = rp4pro_dpxbar_driver.probe(&c); lg("| "); break;
		case 'n': sw(TYPEC_ORIENTATION_NORMAL); break;
		case 'v': sw(TYPEC_ORIENTATION_REVERSE); break;
		case '0': sw(TYPEC_ORIENTATION_NONE); break;
		case 's': mux(NULL, TYPEC_STATE_SAFE); break;
		case 'u': mux(NULL, TYPEC_STATE_USB); break;
		case 'S': mux(&dpalt, TYPEC_STATE_SAFE); break;
		case 'U': mux(&dpalt, TYPEC_STATE_USB); break;
		case 'c': mux(&dpalt, TYPEC_DP_STATE_C); break;
		case 'd': mux(&dpalt, TYPEC_DP_STATE_D); break;
		case 'e': mux(&dpalt, TYPEC_DP_STATE_E); break;
		case 'w': jiffies += 1000; break;
		case 'r': dev_attr_regs.show(&c.dev, &dev_attr_regs, buf); buf[strcspn(buf, "\n")] = 0;
			  strcat(out, "{"); strcat(out, buf); strcat(out, "}"); break;
		}
	}
	printf("%s probe=%d g113=%d g112=%d:%s minage=%lu i2c=[%s] final=", name, pr, g113, boot112, ghist, minage == 999999 ? 0 : minage, xlog);
	for (i = 0; i < 13; i++) printf("%02x%s", regs[i], i < 12 ? " " : "");
	printf(" warn=%d err=%d badcmd=%d lockerr=%d retnz=%d regs=%s\n", nwarn, nerr, badcmd, lockerr, rets_nonzero, out);
}
int main(void)
{
	/* a: probe; n/v/0 orientation normal/reverse/none; s/u mux safe/usb (no altmode); S/U safe/usb with the DP altmode;
	 * c/d/e DP pin C/D/E; w = 1 s passes; r = sysfs regs read */
	run("probe-nochip", "p", 1, 0, 0, 0);
	run("lk-left-high", "p", 1, 0, 1, 0);
	run("mac", "prwnuwr0sr", 0, 0, 0, 0);
	run("pm1562", "pnuwnuwScwrnU0s", 0, 0, 0, 0);
	run("pm1562-hold", "pnuwScwnunuwr0snuwr", 0, 0, 0, 0);
	run("reverse", "pvuwScwr0s", 0, 0, 0, 0);
	run("pin-d", "pnuwSdwr0s", 0, 0, 0, 0);
	run("pin-e", "pnuwSewr0s", 0, 0, 0, 0);
	run("early-dp", "pnc", 0, 0, 0, 0);
	run("dp-twice", "pnuwScwScw", 0, 0, 0, 0);
	run("detached-mux", "pscuS", 0, 0, 0, 0);
	run("chip-dead", "pnuwScwr0", 1, 0, 0, 0);
	run("writes-ignored", "pnuwScw0", 0, 1, 0, 0);
	run("no-power-gpio", "pnuwScw0", 0, 0, 0, 1);
	return 0;
}
