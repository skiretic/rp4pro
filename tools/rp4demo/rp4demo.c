/*
 * rp4demo - small original framebuffer + evdev demo for the Retroid Pocket 4 Pro
 * running a mainline Linux busybox initramfs. Single file, libc only, static.
 *
 * Screens: title menu, live gamepad visualizer, "VOID DRIFTER" twin-stick mini-game.
 *
 * Display: /dev/fb0, 32 bpp (a8r8g8b8 = BGRA in memory), portrait panel 750x1334.
 * We draw into a landscape canvas (1334x750 for --rotate 1/3) in RAM and rotate it
 * into a shadow buffer laid out like the fb (honouring line_length), then copy rows
 * to the mmap'd fb. No vsync is available, so frames are paced with a 60 Hz timer.
 *
 * Rotation (--rotate N, N*90 degrees clockwise, default 1):
 *   0: fbx = x,          fby = y            (portrait canvas, debug only)
 *   1: fbx = FW-1-y,     fby = x            (landscape, D-pad on the LEFT; default)
 *   2: fbx = FW-1-x,     fby = FH-1-y       (portrait upside down)
 *   3: fbx = y,          fby = FH-1-x       (landscape, D-pad on the RIGHT)
 * FW/FH = fb xres/yres (750/1334). Rotate 1 matches fbcon=rotate:1 from
 * research/first-boot.md: the panel top is on the user's left and "up" is the
 * panel's right edge.
 *
 * Font: font8x8_basic by Daniel Hepper, public domain
 * (https://github.com/dhepper/font8x8), itself from the public-domain IBM PC
 * 8x8 glyph set. Bit 0 of each row byte = leftmost pixel.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <stdarg.h>
#include <math.h>
#include <fcntl.h>
#include <unistd.h>
#include <signal.h>
#include <time.h>
#include <errno.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <linux/fb.h>
#include <linux/input.h>
#include <linux/kd.h>

#ifndef PI
#define PI 3.14159265f
#endif

/* ------------------------------------------------------------------ font */
static const uint8_t font8x8[95][8] = {
{0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00}, /*   */
{0x18,0x3C,0x3C,0x18,0x18,0x00,0x18,0x00}, /* ! */
{0x36,0x36,0x00,0x00,0x00,0x00,0x00,0x00}, /* " */
{0x36,0x36,0x7F,0x36,0x7F,0x36,0x36,0x00}, /* # */
{0x0C,0x3E,0x03,0x1E,0x30,0x1F,0x0C,0x00}, /* $ */
{0x00,0x63,0x33,0x18,0x0C,0x66,0x63,0x00}, /* % */
{0x1C,0x36,0x1C,0x6E,0x3B,0x33,0x6E,0x00}, /* & */
{0x06,0x06,0x03,0x00,0x00,0x00,0x00,0x00}, /* ' */
{0x18,0x0C,0x06,0x06,0x06,0x0C,0x18,0x00}, /* ( */
{0x06,0x0C,0x18,0x18,0x18,0x0C,0x06,0x00}, /* ) */
{0x00,0x66,0x3C,0xFF,0x3C,0x66,0x00,0x00}, /* * */
{0x00,0x0C,0x0C,0x3F,0x0C,0x0C,0x00,0x00}, /* + */
{0x00,0x00,0x00,0x00,0x00,0x0C,0x0C,0x06}, /* , */
{0x00,0x00,0x00,0x3F,0x00,0x00,0x00,0x00}, /* - */
{0x00,0x00,0x00,0x00,0x00,0x0C,0x0C,0x00}, /* . */
{0x60,0x30,0x18,0x0C,0x06,0x03,0x01,0x00}, /* / */
{0x3E,0x63,0x73,0x7B,0x6F,0x67,0x3E,0x00}, /* 0 */
{0x0C,0x0E,0x0C,0x0C,0x0C,0x0C,0x3F,0x00}, /* 1 */
{0x1E,0x33,0x30,0x1C,0x06,0x33,0x3F,0x00}, /* 2 */
{0x1E,0x33,0x30,0x1C,0x30,0x33,0x1E,0x00}, /* 3 */
{0x38,0x3C,0x36,0x33,0x7F,0x30,0x78,0x00}, /* 4 */
{0x3F,0x03,0x1F,0x30,0x30,0x33,0x1E,0x00}, /* 5 */
{0x1C,0x06,0x03,0x1F,0x33,0x33,0x1E,0x00}, /* 6 */
{0x3F,0x33,0x30,0x18,0x0C,0x0C,0x0C,0x00}, /* 7 */
{0x1E,0x33,0x33,0x1E,0x33,0x33,0x1E,0x00}, /* 8 */
{0x1E,0x33,0x33,0x3E,0x30,0x18,0x0E,0x00}, /* 9 */
{0x00,0x0C,0x0C,0x00,0x00,0x0C,0x0C,0x00}, /* : */
{0x00,0x0C,0x0C,0x00,0x00,0x0C,0x0C,0x06}, /* ; */
{0x18,0x0C,0x06,0x03,0x06,0x0C,0x18,0x00}, /* < */
{0x00,0x00,0x3F,0x00,0x00,0x3F,0x00,0x00}, /* = */
{0x06,0x0C,0x18,0x30,0x18,0x0C,0x06,0x00}, /* > */
{0x1E,0x33,0x30,0x18,0x0C,0x00,0x0C,0x00}, /* ? */
{0x3E,0x63,0x7B,0x7B,0x7B,0x03,0x1E,0x00}, /* @ */
{0x0C,0x1E,0x33,0x33,0x3F,0x33,0x33,0x00}, /* A */
{0x3F,0x66,0x66,0x3E,0x66,0x66,0x3F,0x00}, /* B */
{0x3C,0x66,0x03,0x03,0x03,0x66,0x3C,0x00}, /* C */
{0x1F,0x36,0x66,0x66,0x66,0x36,0x1F,0x00}, /* D */
{0x7F,0x46,0x16,0x1E,0x16,0x46,0x7F,0x00}, /* E */
{0x7F,0x46,0x16,0x1E,0x16,0x06,0x0F,0x00}, /* F */
{0x3C,0x66,0x03,0x03,0x73,0x66,0x7C,0x00}, /* G */
{0x33,0x33,0x33,0x3F,0x33,0x33,0x33,0x00}, /* H */
{0x1E,0x0C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00}, /* I */
{0x78,0x30,0x30,0x30,0x33,0x33,0x1E,0x00}, /* J */
{0x67,0x66,0x36,0x1E,0x36,0x66,0x67,0x00}, /* K */
{0x0F,0x06,0x06,0x06,0x46,0x66,0x7F,0x00}, /* L */
{0x63,0x77,0x7F,0x7F,0x6B,0x63,0x63,0x00}, /* M */
{0x63,0x67,0x6F,0x7B,0x73,0x63,0x63,0x00}, /* N */
{0x1C,0x36,0x63,0x63,0x63,0x36,0x1C,0x00}, /* O */
{0x3F,0x66,0x66,0x3E,0x06,0x06,0x0F,0x00}, /* P */
{0x1E,0x33,0x33,0x33,0x3B,0x1E,0x38,0x00}, /* Q */
{0x3F,0x66,0x66,0x3E,0x36,0x66,0x67,0x00}, /* R */
{0x1E,0x33,0x07,0x0E,0x38,0x33,0x1E,0x00}, /* S */
{0x3F,0x2D,0x0C,0x0C,0x0C,0x0C,0x1E,0x00}, /* T */
{0x33,0x33,0x33,0x33,0x33,0x33,0x3F,0x00}, /* U */
{0x33,0x33,0x33,0x33,0x33,0x1E,0x0C,0x00}, /* V */
{0x63,0x63,0x63,0x6B,0x7F,0x77,0x63,0x00}, /* W */
{0x63,0x63,0x36,0x1C,0x1C,0x36,0x63,0x00}, /* X */
{0x33,0x33,0x33,0x1E,0x0C,0x0C,0x1E,0x00}, /* Y */
{0x7F,0x63,0x31,0x18,0x4C,0x66,0x7F,0x00}, /* Z */
{0x1E,0x06,0x06,0x06,0x06,0x06,0x1E,0x00}, /* [ */
{0x03,0x06,0x0C,0x18,0x30,0x60,0x40,0x00}, /* \ */
{0x1E,0x18,0x18,0x18,0x18,0x18,0x1E,0x00}, /* ] */
{0x08,0x1C,0x36,0x63,0x00,0x00,0x00,0x00}, /* ^ */
{0x00,0x00,0x00,0x00,0x00,0x00,0x00,0xFF}, /* _ */
{0x0C,0x0C,0x18,0x00,0x00,0x00,0x00,0x00}, /* ` */
{0x00,0x00,0x1E,0x30,0x3E,0x33,0x6E,0x00}, /* a */
{0x07,0x06,0x06,0x3E,0x66,0x66,0x3B,0x00}, /* b */
{0x00,0x00,0x1E,0x33,0x03,0x33,0x1E,0x00}, /* c */
{0x38,0x30,0x30,0x3E,0x33,0x33,0x6E,0x00}, /* d */
{0x00,0x00,0x1E,0x33,0x3F,0x03,0x1E,0x00}, /* e */
{0x1C,0x36,0x06,0x0F,0x06,0x06,0x0F,0x00}, /* f */
{0x00,0x00,0x6E,0x33,0x33,0x3E,0x30,0x1F}, /* g */
{0x07,0x06,0x36,0x6E,0x66,0x66,0x67,0x00}, /* h */
{0x0C,0x00,0x0E,0x0C,0x0C,0x0C,0x1E,0x00}, /* i */
{0x30,0x00,0x30,0x30,0x30,0x33,0x33,0x1E}, /* j */
{0x07,0x06,0x66,0x36,0x1E,0x36,0x67,0x00}, /* k */
{0x0E,0x0C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00}, /* l */
{0x00,0x00,0x33,0x7F,0x7F,0x6B,0x63,0x00}, /* m */
{0x00,0x00,0x1F,0x33,0x33,0x33,0x33,0x00}, /* n */
{0x00,0x00,0x1E,0x33,0x33,0x33,0x1E,0x00}, /* o */
{0x00,0x00,0x3B,0x66,0x66,0x3E,0x06,0x0F}, /* p */
{0x00,0x00,0x6E,0x33,0x33,0x3E,0x30,0x78}, /* q */
{0x00,0x00,0x3B,0x6E,0x66,0x06,0x0F,0x00}, /* r */
{0x00,0x00,0x3E,0x03,0x1E,0x30,0x1F,0x00}, /* s */
{0x08,0x0C,0x3E,0x0C,0x0C,0x2C,0x18,0x00}, /* t */
{0x00,0x00,0x33,0x33,0x33,0x33,0x6E,0x00}, /* u */
{0x00,0x00,0x33,0x33,0x33,0x1E,0x0C,0x00}, /* v */
{0x00,0x00,0x63,0x6B,0x7F,0x7F,0x36,0x00}, /* w */
{0x00,0x00,0x63,0x36,0x1C,0x36,0x63,0x00}, /* x */
{0x00,0x00,0x33,0x33,0x33,0x3E,0x30,0x1F}, /* y */
{0x00,0x00,0x3F,0x19,0x0C,0x26,0x3F,0x00}, /* z */
{0x38,0x0C,0x0C,0x07,0x0C,0x0C,0x38,0x00}, /* { */
{0x18,0x18,0x18,0x00,0x18,0x18,0x18,0x00}, /* | */
{0x07,0x0C,0x0C,0x38,0x0C,0x0C,0x07,0x00}, /* } */
{0x6E,0x3B,0x00,0x00,0x00,0x00,0x00,0x00}, /* ~ */
};

/* ------------------------------------------------------------- options */
static int opt_rotate = 1;
static int opt_headless = 0;          /* frames to render headless, 0 = live */
static const char *opt_screen = "menu";
static const char *opt_out = "shot";
static const char *opt_fb = "/dev/fb0";
static const char *opt_thermal = "/sys/class/thermal/thermal_zone9/temp";
static int opt_invert_y = 0;
static int opt_fps = 60;

static volatile sig_atomic_t quit_flag;

/* ------------------------------------------------------------- canvas */
static int W, H;                       /* logical canvas */
static uint32_t *cv;                   /* 0x00RRGGBB */

#define RGB(r, g, b) ((uint32_t)(((r) << 16) | ((g) << 8) | (b)))

static inline uint32_t cscale(uint32_t c, float f)
{
	if (f <= 0) return 0;
	if (f > 1) f = 1;
	int k = (int)(f * 256);
	return (((((c >> 16) & 255) * k) >> 8) << 16) | (((((c >> 8) & 255) * k) >> 8) << 8) |
	       (((c & 255) * k) >> 8);
}

static inline uint32_t cmix(uint32_t a, uint32_t b, float t)
{
	if (t < 0) t = 0;
	if (t > 1) t = 1;
	int k = (int)(t * 256), j = 256 - k;
	return ((((a >> 16) & 255) * j + ((b >> 16) & 255) * k) >> 8 << 16) |
	       ((((a >> 8) & 255) * j + ((b >> 8) & 255) * k) >> 8 << 8) |
	       (((a & 255) * j + (b & 255) * k) >> 8);
}

static uint32_t hue(float h)
{
	h = h - floorf(h);
	float r = fabsf(h * 6 - 3) - 1, g = 2 - fabsf(h * 6 - 2), b = 2 - fabsf(h * 6 - 4);
	r = r < 0 ? 0 : r > 1 ? 1 : r;
	g = g < 0 ? 0 : g > 1 ? 1 : g;
	b = b < 0 ? 0 : b > 1 ? 1 : b;
	return RGB((int)(r * 255), (int)(g * 255), (int)(b * 255));
}

static inline void px(int x, int y, uint32_t c)
{
	if ((unsigned)x < (unsigned)W && (unsigned)y < (unsigned)H) cv[y * W + x] = c;
}

static inline void addpx(int x, int y, uint32_t c)
{
	if ((unsigned)x >= (unsigned)W || (unsigned)y >= (unsigned)H) return;
	uint32_t d = cv[y * W + x];
	uint32_t r = ((d >> 16) & 255) + ((c >> 16) & 255);
	uint32_t g = ((d >> 8) & 255) + ((c >> 8) & 255);
	uint32_t b = (d & 255) + (c & 255);
	cv[y * W + x] = RGB(r > 255 ? 255 : r, g > 255 ? 255 : g, b > 255 ? 255 : b);
}

static void clear(uint32_t c)
{
	for (int i = 0; i < W * H; i++) cv[i] = c;
}

static void fill_rect(int x, int y, int w, int h, uint32_t c)
{
	if (x < 0) { w += x; x = 0; }
	if (y < 0) { h += y; y = 0; }
	if (x + w > W) w = W - x;
	if (y + h > H) h = H - y;
	if (w <= 0 || h <= 0) return;
	for (int j = y; j < y + h; j++) {
		uint32_t *p = cv + j * W + x;
		for (int i = 0; i < w; i++) p[i] = c;
	}
}

static void dim_rect(int x, int y, int w, int h, int shift)
{
	if (x < 0) { w += x; x = 0; }
	if (y < 0) { h += y; y = 0; }
	if (x + w > W) w = W - x;
	if (y + h > H) h = H - y;
	uint32_t m = shift == 1 ? 0x7f7f7f : shift == 2 ? 0x3f3f3f : 0x1f1f1f;
	for (int j = y; j < y + h; j++)
		for (int i = x; i < x + w; i++) cv[j * W + i] = (cv[j * W + i] >> shift) & m;
}

static void fill_circle(int cx, int cy, int r, uint32_t c)
{
	for (int dy = -r; dy <= r; dy++) {
		int dx = (int)sqrtf((float)(r * r - dy * dy));
		fill_rect(cx - dx, cy + dy, 2 * dx + 1, 1, c);
	}
}

static void circle(int cx, int cy, int r, uint32_t c, int t)
{
	int ro = r + t / 2, ri = r - (t - 1) / 2;
	if (ri < 0) ri = 0;
	for (int dy = -ro; dy <= ro; dy++) {
		int xo = (int)sqrtf((float)(ro * ro - dy * dy));
		int xi = (abs(dy) <= ri) ? (int)sqrtf((float)(ri * ri - dy * dy)) : -1;
		if (xi < 0) {
			fill_rect(cx - xo, cy + dy, 2 * xo + 1, 1, c);
		} else {
			fill_rect(cx - xo, cy + dy, xo - xi + 1, 1, c);
			fill_rect(cx + xi, cy + dy, xo - xi + 1, 1, c);
		}
	}
}

/* additive ring, for shockwaves */
static void ring_add(float cx, float cy, float r, float w, uint32_t c)
{
	int ro = (int)(r + w) + 1;
	int x0 = (int)cx - ro, x1 = (int)cx + ro, y0 = (int)cy - ro, y1 = (int)cy + ro;
	if (x0 < 0) x0 = 0;
	if (y0 < 0) y0 = 0;
	if (x1 >= W) x1 = W - 1;
	if (y1 >= H) y1 = H - 1;
	for (int y = y0; y <= y1; y++)
		for (int x = x0; x <= x1; x++) {
			float d = sqrtf((x - cx) * (x - cx) + (y - cy) * (y - cy)) - r;
			if (d < 0) d = -d;
			if (d < w) addpx(x, y, cscale(c, 1 - d / w));
		}
}

/* soft additive glow, quadratic falloff */
static void glow(float cx, float cy, float r, uint32_t c)
{
	int ir = (int)r + 1;
	int x0 = (int)cx - ir, x1 = (int)cx + ir, y0 = (int)cy - ir, y1 = (int)cy + ir;
	if (x0 < 0) x0 = 0;
	if (y0 < 0) y0 = 0;
	if (x1 >= W) x1 = W - 1;
	if (y1 >= H) y1 = H - 1;
	float r2 = r * r;
	for (int y = y0; y <= y1; y++)
		for (int x = x0; x <= x1; x++) {
			float d2 = (x - cx) * (x - cx) + (y - cy) * (y - cy);
			if (d2 < r2) {
				float f = 1 - d2 / r2;
				addpx(x, y, cscale(c, f * f));
			}
		}
}

static void line(float x0, float y0, float x1, float y1, uint32_t c, int t)
{
	float dx = x1 - x0, dy = y1 - y0;
	int n = (int)fmaxf(fabsf(dx), fabsf(dy)) + 1;
	int h = t / 2;
	for (int i = 0; i <= n; i++) {
		float f = (float)i / n;
		int x = (int)lroundf(x0 + dx * f) - h, y = (int)lroundf(y0 + dy * f) - h;
		if (t <= 1) px(x, y, c);
		else fill_rect(x, y, t, t, c);
	}
}

static void poly(float cx, float cy, float r, int n, float a, uint32_t c, int t)
{
	for (int i = 0; i < n; i++) {
		float a0 = a + 2 * PI * i / n, a1 = a + 2 * PI * (i + 1) / n;
		line(cx + cosf(a0) * r, cy + sinf(a0) * r, cx + cosf(a1) * r, cy + sinf(a1) * r, c, t);
	}
}

static void fill_rrect(int x, int y, int w, int h, int r, uint32_t c)
{
	if (r * 2 > h) r = h / 2;
	if (r * 2 > w) r = w / 2;
	fill_rect(x, y + r, w, h - 2 * r, c);
	for (int j = 0; j < r; j++) {
		float dy = r - j - 0.5f;
		int dx = r - (int)(sqrtf(r * r - dy * dy) + 0.5f);
		fill_rect(x + dx, y + j, w - 2 * dx, 1, c);
		fill_rect(x + dx, y + h - 1 - j, w - 2 * dx, 1, c);
	}
}

static void text(int x, int y, int s, uint32_t c, const char *str)
{
	for (; *str; str++, x += 8 * s) {
		unsigned ch = (unsigned char)*str;
		if (ch < 32 || ch > 126) ch = '?';
		const uint8_t *g = font8x8[ch - 32];
		for (int r = 0; r < 8; r++)
			for (int b = 0; b < 8; b++)
				if (g[r] & (1 << b)) {
					if (s == 1) px(x + b, y + r, c);
					else fill_rect(x + b * s, y + r * s, s, s, c);
				}
	}
}

static int text_w(const char *s, int sc) { return (int)strlen(s) * 8 * sc; }

static void textf(int x, int y, int s, uint32_t c, const char *fmt, ...)
{
	char buf[256];
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(buf, sizeof buf, fmt, ap);
	va_end(ap);
	text(x, y, s, c, buf);
}

static void text_c(int cx, int y, int s, uint32_t c, const char *str)
{
	text(cx - text_w(str, s) / 2, y, s, c, str);
}

/* -------------------------------------------------------------- random */
static uint32_t rng_state = 0x1234567u;
static uint32_t rnd(void)
{
	uint32_t x = rng_state;
	x ^= x << 13;
	x ^= x >> 17;
	x ^= x << 5;
	return rng_state = x;
}
static float frand(void) { return (rnd() >> 8) * (1.0f / 16777216.0f); }
static float frange(float a, float b) { return a + (b - a) * frand(); }

/* ------------------------------------------------------------ fb output */
static int fb_fd = -1;
static uint8_t *fb_mem;                /* mmap base + y/xoffset */
static size_t fb_maplen;
static int FW, FH, fb_stride;           /* stride in pixels */
static uint32_t *shadow;               /* fb-shaped RAM buffer */
static struct fb_var_screeninfo vinfo;
static int fb_std;                     /* 1 = r16 g8 b0 layout */

static int fb_open(void)
{
	struct fb_fix_screeninfo finfo;
	fb_fd = open(opt_fb, O_RDWR | O_CLOEXEC);
	if (fb_fd < 0) { perror(opt_fb); return -1; }
	if (ioctl(fb_fd, FBIOGET_VSCREENINFO, &vinfo) || ioctl(fb_fd, FBIOGET_FSCREENINFO, &finfo)) {
		perror("FBIOGET_*SCREENINFO");
		return -1;
	}
	if (vinfo.bits_per_pixel != 32) {
		fprintf(stderr, "fb: %u bpp unsupported (need 32)\n", vinfo.bits_per_pixel);
		return -1;
	}
	FW = vinfo.xres;
	FH = vinfo.yres;
	fb_stride = finfo.line_length / 4;
	fb_maplen = finfo.smem_len ? finfo.smem_len : (size_t)finfo.line_length * vinfo.yres_virtual;
	uint8_t *m = mmap(NULL, fb_maplen, PROT_READ | PROT_WRITE, MAP_SHARED, fb_fd, 0);
	if (m == MAP_FAILED) { perror("mmap fb"); return -1; }
	fb_mem = m + (size_t)vinfo.yoffset * finfo.line_length + vinfo.xoffset * 4;
	fb_std = vinfo.red.offset == 16 && vinfo.green.offset == 8 && vinfo.blue.offset == 0 &&
		 vinfo.red.length == 8 && vinfo.green.length == 8 && vinfo.blue.length == 8;
	fprintf(stderr, "fb: %dx%d line_length %u (%d px) r%u g%u b%u a%u/%u smem %zu\n", FW, FH,
		finfo.line_length, fb_stride, vinfo.red.offset, vinfo.green.offset, vinfo.blue.offset,
		vinfo.transp.offset, vinfo.transp.length, fb_maplen);
	return 0;
}

static void rotate_to_shadow(void)
{
	const uint32_t A = 0xff000000u;
	switch (opt_rotate) {
	case 0:
		for (int y = 0; y < H; y++)
			for (int x = 0; x < W; x++) shadow[y * fb_stride + x] = cv[y * W + x] | A;
		break;
	case 2:
		for (int y = 0; y < H; y++)
			for (int x = 0; x < W; x++)
				shadow[(FH - 1 - y) * fb_stride + (FW - 1 - x)] = cv[y * W + x] | A;
		break;
	case 1: /* fbx = FW-1-y, fby = x ; tiled 16 columns at a time */
		for (int x0 = 0; x0 < W; x0 += 16) {
			int xn = x0 + 16 > W ? W - x0 : 16;
			for (int y = 0; y < H; y++) {
				const uint32_t *s = cv + y * W + x0;
				uint32_t *d = shadow + x0 * fb_stride + (FW - 1 - y);
				for (int i = 0; i < xn; i++) d[i * fb_stride] = s[i] | A;
			}
		}
		break;
	case 3: /* fbx = y, fby = FH-1-x */
		for (int x0 = 0; x0 < W; x0 += 16) {
			int xn = x0 + 16 > W ? W - x0 : 16;
			for (int y = 0; y < H; y++) {
				const uint32_t *s = cv + y * W + x0;
				uint32_t *d = shadow + (FH - 1 - x0) * fb_stride + y;
				for (int i = 0; i < xn; i++) d[-i * fb_stride] = s[i] | A;
			}
		}
		break;
	}
	if (!fb_std) { /* generic channel packing */
		for (int y = 0; y < FH; y++)
			for (int x = 0; x < FW; x++) {
				uint32_t c = shadow[y * fb_stride + x];
				uint32_t r = (c >> 16) & 255, g = (c >> 8) & 255, b = c & 255;
				uint32_t o = (r >> (8 - vinfo.red.length)) << vinfo.red.offset |
					     (g >> (8 - vinfo.green.length)) << vinfo.green.offset |
					     (b >> (8 - vinfo.blue.length)) << vinfo.blue.offset;
				if (vinfo.transp.length)
					o |= ((1u << vinfo.transp.length) - 1) << vinfo.transp.offset;
				shadow[y * fb_stride + x] = o;
			}
	}
}

static void present(void)
{
	rotate_to_shadow();
	if (fb_mem)
		for (int y = 0; y < FH; y++)
			memcpy(fb_mem + (size_t)y * fb_stride * 4, shadow + (size_t)y * fb_stride, FW * 4);
}

/* -------------------------------------------------------- console state */
static int tty_fd = -1;
static char blink_saved[16];
#define BLINK_PATH "/sys/class/graphics/fbcon/cursor_blink"

static void write_file(const char *p, const char *s)
{
	int fd = open(p, O_WRONLY | O_CLOEXEC);
	if (fd >= 0) {
		if (write(fd, s, strlen(s)) < 0) {}
		close(fd);
	}
}

static int read_file(const char *p, char *buf, int n)
{
	int fd = open(p, O_RDONLY | O_CLOEXEC);
	if (fd < 0) return -1;
	int r = read(fd, buf, n - 1);
	close(fd);
	if (r < 0) return -1;
	buf[r] = 0;
	while (r > 0 && (buf[r - 1] == '\n' || buf[r - 1] == ' ')) buf[--r] = 0;
	return r;
}

static void console_grab(void)
{
	if (read_file(BLINK_PATH, blink_saved, sizeof blink_saved) < 0) blink_saved[0] = 0;
	write_file(BLINK_PATH, "0");
	tty_fd = open("/dev/tty1", O_RDWR | O_CLOEXEC | O_NOCTTY);
	if (tty_fd < 0) tty_fd = open("/dev/tty0", O_RDWR | O_CLOEXEC | O_NOCTTY);
	if (tty_fd >= 0 && ioctl(tty_fd, KDSETMODE, KD_GRAPHICS) < 0) perror("KDSETMODE KD_GRAPHICS");
	if (tty_fd < 0) perror("open /dev/tty1");
}

static void console_restore(void)
{
	if (tty_fd >= 0) {
		ioctl(tty_fd, KDSETMODE, KD_TEXT);
		close(tty_fd);
		tty_fd = -1;
	}
	if (blink_saved[0]) {
		write_file(BLINK_PATH, blink_saved);
		blink_saved[0] = 0;
	}
}

static void on_quit(int sig) { (void)sig; quit_flag = 1; }
static void on_fatal(int sig)
{
	console_restore();
	signal(sig, SIG_DFL);
	raise(sig);
}

/* ---------------------------------------------------------------- input */
enum { DEV_PAD, DEV_KPD, DEV_PMIC, DEV_N };
static const char *dev_names[DEV_N] = { "Retroid Pocket Controller", "mtk-kpd", "mtk-pmic-keys" };
static int dev_fd[DEV_N] = { -1, -1, -1 };
static int dev_ev[DEV_N] = { -1, -1, -1 };

static uint8_t key[KEY_CNT], hit[KEY_CNT];
static int absraw[ABS_CNT];
static float stick_lx, stick_ly, stick_rx, stick_ry, trig_l, trig_r; /* normalized, raw (no dz) */
#define STICK_RANGE 1300.0f
#define TRIG_RANGE 1250.0f
#define DEADZONE 0.12f

static void input_scan(void)
{
	char p[96], name[128];
	for (int i = 0; i < 64; i++) {
		snprintf(p, sizeof p, "/sys/class/input/event%d/device/name", i);
		if (read_file(p, name, sizeof name) < 0) continue;
		for (int k = 0; k < DEV_N; k++) {
			if (dev_fd[k] >= 0 || strcmp(name, dev_names[k])) continue;
			snprintf(p, sizeof p, "/dev/input/event%d", i);
			int fd = open(p, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
			if (fd < 0) { perror(p); continue; }
			dev_fd[k] = fd;
			dev_ev[k] = i;
			fprintf(stderr, "input: %s -> %s\n", name, p);
		}
	}
}

/* event log */
#define LOGN 14
static struct { char s[48]; int type, code; double t; } evlog[LOGN];
static int logn;
static double now_s;

static const char *key_name(int c)
{
	switch (c) {
	case BTN_SOUTH: return "BTN_SOUTH (A)";
	case BTN_EAST: return "BTN_EAST (B)";
	case BTN_NORTH: return "BTN_NORTH (X)";
	case BTN_WEST: return "BTN_WEST (Y)";
	case BTN_TL: return "BTN_TL (L1)";
	case BTN_TR: return "BTN_TR (R1)";
	case BTN_TL2: return "BTN_TL2";
	case BTN_TR2: return "BTN_TR2";
	case BTN_SELECT: return "BTN_SELECT";
	case BTN_START: return "BTN_START";
	case BTN_MODE: return "BTN_MODE (HOME)";
	case BTN_THUMBL: return "BTN_THUMBL (L3)";
	case BTN_THUMBR: return "BTN_THUMBR (R3)";
	case BTN_DPAD_UP: return "DPAD_UP";
	case BTN_DPAD_DOWN: return "DPAD_DOWN";
	case BTN_DPAD_LEFT: return "DPAD_LEFT";
	case BTN_DPAD_RIGHT: return "DPAD_RIGHT";
	case KEY_BACK: return "KEY_BACK";
	case KEY_VOLUMEUP: return "KEY_VOLUMEUP";
	case KEY_VOLUMEDOWN: return "KEY_VOLUMEDOWN";
	case KEY_POWER: return "KEY_POWER";
	}
	static char b[16];
	snprintf(b, sizeof b, "KEY 0x%03x", c);
	return b;
}

static const char *abs_name(int c)
{
	static const char *n[] = { "ABS_X", "ABS_Y", "ABS_Z", "ABS_RX", "ABS_RY", "ABS_RZ" };
	if (c < 6) return n[c];
	static char b[16];
	snprintf(b, sizeof b, "ABS 0x%02x", c);
	return b;
}

static void log_add(int type, int code, const char *s)
{
	if (type == EV_ABS) /* coalesce recent entries for the same axis */
		for (int i = 0; i < 6 && i < logn; i++) {
			int j = logn - 1 - i;
			if (evlog[j].type == EV_ABS && evlog[j].code == code && now_s - evlog[j].t < 1.5) {
				snprintf(evlog[j].s, sizeof evlog[j].s, "%s", s);
				evlog[j].t = now_s;
				return;
			}
		}
	if (logn == LOGN) {
		memmove(evlog, evlog + 1, sizeof evlog[0] * (LOGN - 1));
		logn--;
	}
	snprintf(evlog[logn].s, sizeof evlog[0].s, "%s", s);
	evlog[logn].type = type;
	evlog[logn].code = code;
	evlog[logn].t = now_s;
	logn++;
}

static void update_axes(void)
{
	stick_lx = absraw[ABS_X] / STICK_RANGE;
	stick_ly = absraw[ABS_Y] / STICK_RANGE * (opt_invert_y ? -1 : 1);
	stick_rx = absraw[ABS_RX] / STICK_RANGE;
	stick_ry = absraw[ABS_RY] / STICK_RANGE * (opt_invert_y ? -1 : 1);
	trig_l = absraw[ABS_Z] / TRIG_RANGE;
	trig_r = absraw[ABS_RZ] / TRIG_RANGE;
#define CL(v, a, b) v = v < a ? a : v > b ? b : v
	CL(stick_lx, -1, 1); CL(stick_ly, -1, 1); CL(stick_rx, -1, 1); CL(stick_ry, -1, 1);
	CL(trig_l, 0, 1); CL(trig_r, 0, 1);
}

static void handle_event(const struct input_event *e)
{
	char b[48];
	if (e->type == EV_KEY && e->code < KEY_CNT) {
		key[e->code] = e->value != 0;
		if (e->value == 1) hit[e->code] = 1;
		if (e->value != 2) {
			snprintf(b, sizeof b, "%-16s %s", key_name(e->code), e->value ? "DOWN" : "up");
			log_add(EV_KEY, e->code, b);
		}
	} else if (e->type == EV_ABS && e->code < ABS_CNT) {
		absraw[e->code] = e->value;
		snprintf(b, sizeof b, "%-16s %6d", abs_name(e->code), e->value);
		log_add(EV_ABS, e->code, b);
	}
}

static void input_poll(void)
{
	static double last_scan;
	struct input_event ev[64];
	for (int k = 0; k < DEV_N; k++) {
		if (dev_fd[k] < 0) continue;
		for (;;) {
			ssize_t r = read(dev_fd[k], ev, sizeof ev);
			if (r <= 0) {
				if (r < 0 && errno != EAGAIN && errno != EINTR) {
					close(dev_fd[k]);
					dev_fd[k] = -1;
				}
				break;
			}
			for (size_t i = 0; i < r / sizeof ev[0]; i++) handle_event(&ev[i]);
		}
	}
	if ((dev_fd[DEV_PAD] < 0 || dev_fd[DEV_KPD] < 0 || dev_fd[DEV_PMIC] < 0) && now_s - last_scan > 2) {
		last_scan = now_s;
		input_scan();
	}
	update_axes();
}

static void apply_dz(float x, float y, float *ox, float *oy)
{
	float m = sqrtf(x * x + y * y);
	if (m < DEADZONE) { *ox = *oy = 0; return; }
	float mc = m > 1 ? 1 : m;
	float s = (mc - DEADZONE) / (1 - DEADZONE) / m;
	*ox = x * s;
	*oy = y * s;
}

/* menu navigation: d-pad or left stick with repeat */
static int nav_dir(void)
{
	static int held_dir;
	static double next_rep;
	int d = 0;
	if (hit[BTN_DPAD_UP]) return -1;
	if (hit[BTN_DPAD_DOWN]) return 1;
	if (key[BTN_DPAD_UP] || stick_ly < -0.5f) d = -1;
	else if (key[BTN_DPAD_DOWN] || stick_ly > 0.5f) d = 1;
	if (!d) { held_dir = 0; return 0; }
	if (d != held_dir) { held_dir = d; next_rep = now_s + 0.35; return key[BTN_DPAD_UP] || key[BTN_DPAD_DOWN] ? 0 : d; }
	if (now_s >= next_rep) { next_rep = now_s + 0.12; return d; }
	return 0;
}

/* ------------------------------------------------------------ app state */
enum { SCR_MENU, SCR_PAD, SCR_GAME };
static int screen = SCR_MENU;
static double frame_ms, fps_val;
static float temp_c = -1000;
static uint32_t frame_no;

static void read_temp(void)
{
	char b[32];
	if (read_file(opt_thermal, b, sizeof b) > 0) temp_c = atoi(b) / 1000.0f;
	else temp_c = -1000;
}

static void overlay(void)
{
	char b[64];
	if (temp_c > -999) snprintf(b, sizeof b, "%3.0f FPS %4.1fms CPU %4.1fC", fps_val, frame_ms, temp_c);
	else snprintf(b, sizeof b, "%3.0f FPS %4.1fms CPU --.-C", fps_val, frame_ms);
	int w = text_w(b, 2) + 16;
	dim_rect(W - w, H - 26, w, 26, 2);
	uint32_t tc = temp_c > 80 ? RGB(255, 90, 80) : temp_c > 65 ? RGB(255, 200, 80) : RGB(150, 230, 255);
	text(W - w + 8, H - 21, 2, tc, b);
}

/* ------------------------------------------------------------------ menu */
#define NSTARS 360
static struct { float x, y, z; } stars[NSTARS];
static int menu_sel;
static const char *menu_items[] = { "GAMEPAD TEST", "VOID DRIFTER", "QUIT" };
static const char *menu_desc[] = {
	"live view of every button, stick and trigger",
	"twin-stick arcade: survive the swarm",
	"back to the shell (or SELECT+START anywhere)",
};

static void stars_init(void)
{
	for (int i = 0; i < NSTARS; i++) {
		stars[i].x = frange(-1, 1);
		stars[i].y = frange(-1, 1);
		stars[i].z = frange(0.05f, 1);
	}
}

static void game_start(void);

static void menu_update(float dt)
{
	for (int i = 0; i < NSTARS; i++) {
		stars[i].z -= dt * 0.25f;
		if (stars[i].z < 0.03f) { stars[i].x = frange(-1, 1); stars[i].y = frange(-1, 1); stars[i].z = 1; }
	}
	int d = nav_dir();
	if (d) menu_sel = (menu_sel + d + 3) % 3;
	if (hit[BTN_SOUTH] || hit[BTN_START]) {
		if (menu_sel == 0) { screen = SCR_PAD; logn = 0; }
		else if (menu_sel == 1) { screen = SCR_GAME; game_start(); }
		else quit_flag = 1;
	}
}

static void menu_draw(void)
{
	clear(RGB(4, 5, 14));
	float t = (float)now_s;
	for (int i = 0; i < NSTARS; i++) {
		float z = stars[i].z, f = 1 - z;
		float sx = W / 2 + stars[i].x / z * W * 0.5f, sy = H / 2 + stars[i].y / z * W * 0.5f;
		float z2 = z + 0.02f;
		float tx = W / 2 + stars[i].x / z2 * W * 0.5f, ty = H / 2 + stars[i].y / z2 * W * 0.5f;
		uint32_t c = cscale(cmix(RGB(120, 160, 255), RGB(255, 255, 255), f), f * 1.3f);
		line(tx, ty, sx, sy, c, f > 0.7f ? 2 : 1);
	}
	/* title: per-letter wave + hue sweep */
	const char *title = "RP4 PRO";
	int s = 12, tw = text_w(title, s), x = W / 2 - tw / 2;
	for (int i = 0; title[i]; i++) {
		char ch[2] = { title[i], 0 };
		int y = 70 + (int)(sinf(t * 2.5f + i * 0.6f) * 10);
		uint32_t c = hue(t * 0.08f + i * 0.07f);
		text(x + i * 8 * s + 6, y + 6, s, RGB(20, 10, 40), ch);
		text(x + i * 8 * s, y, s, c, ch);
	}
	text_c(W / 2, 190, 2, RGB(170, 180, 220), "mainline linux  //  busybox initramfs  //  /dev/fb0 + evdev");

	for (int i = 0; i < 3; i++) {
		int y = 270 + i * 90, sel = i == menu_sel;
		int bw = 560, bx = W / 2 - bw / 2;
		if (sel) {
			float p = 0.6f + 0.4f * sinf(t * 6);
			fill_rrect(bx - 4, y - 4, bw + 8, 72, 16, cscale(RGB(90, 200, 255), p));
			fill_rrect(bx, y, bw, 64, 14, RGB(16, 30, 60));
		} else {
			fill_rrect(bx, y, bw, 64, 14, RGB(14, 16, 30));
		}
		text_c(W / 2, y + 16, 4, sel ? RGB(255, 255, 255) : RGB(110, 120, 150), menu_items[i]);
	}
	text_c(W / 2, 545, 2, RGB(140, 220, 160), menu_desc[menu_sel]);

	char b[160];
	snprintf(b, sizeof b, "fb %dx%d stride %d  rotate %d  canvas %dx%d", FW, FH, fb_stride, opt_rotate, W, H);
	text(24, H - 96, 2, RGB(90, 100, 130), b);
	snprintf(b, sizeof b, "pad %s  kpd %s  pmic %s",
		 dev_fd[DEV_PAD] >= 0 ? "ok" : "--", dev_fd[DEV_KPD] >= 0 ? "ok" : "--",
		 dev_fd[DEV_PMIC] >= 0 ? "ok" : "--");
	text(24, H - 70, 2, dev_fd[DEV_PAD] >= 0 ? RGB(90, 160, 110) : RGB(200, 90, 90), b);
	text(24, H - 30, 2, RGB(200, 200, 220), "D-PAD: MOVE   A: CHOOSE   SELECT+START: QUIT");
}

/* -------------------------------------------------------- pad visualizer */
#define TRAILN 32
static float trail[2][TRAILN][2];
static int trail_i;
static float b_hold;

static void pad_update(float dt)
{
	trail[0][trail_i][0] = stick_lx; trail[0][trail_i][1] = stick_ly;
	trail[1][trail_i][0] = stick_rx; trail[1][trail_i][1] = stick_ry;
	trail_i = (trail_i + 1) % TRAILN;
	if (key[BTN_EAST]) b_hold += dt; else b_hold = 0;
	if (b_hold > 1.0f) { b_hold = 0; screen = SCR_MENU; }
}

static uint32_t lit(int on, uint32_t c) { return on ? c : RGB(42, 46, 66); }

static void pill(int x, int y, int w, int h, int on, uint32_t c, const char *label)
{
	if (on) glow(x + w / 2, y + h / 2, w * 0.7f, cscale(c, 0.5f));
	fill_rrect(x, y, w, h, h / 2, lit(on, c));
	text_c(x + w / 2, y + h / 2 - 8, 2, on ? RGB(10, 10, 20) : RGB(150, 155, 180), label);
}

static void stick_view(int cx, int cy, int r, float sx, float sy, int pressed, int raw_x, int raw_y,
		       int idx, const char *lab)
{
	fill_circle(cx, cy, r, pressed ? RGB(40, 60, 40) : RGB(24, 27, 42));
	circle(cx, cy, r, pressed ? RGB(120, 255, 140) : RGB(80, 90, 130), 3);
	circle(cx, cy, (int)(r * DEADZONE), RGB(120, 60, 60), 1);
	line(cx - r, cy, cx + r, cy, RGB(40, 44, 64), 1);
	line(cx, cy - r, cx, cy + r, RGB(40, 44, 64), 1);
	for (int i = 1; i < TRAILN; i++) {
		int j = (trail_i + i) % TRAILN;
		float f = (float)i / TRAILN;
		fill_rect(cx + (int)(trail[idx][j][0] * r) - 1, cy + (int)(trail[idx][j][1] * r) - 1, 3, 3,
			  cscale(RGB(90, 160, 255), f * 0.7f));
	}
	float m = sqrtf(sx * sx + sy * sy);
	uint32_t dc = m < DEADZONE ? RGB(160, 160, 170) : RGB(90, 200, 255);
	int dx = cx + (int)(sx * r), dy = cy + (int)(sy * r);
	glow(dx, dy, 26, cscale(dc, 0.6f));
	fill_circle(dx, dy, 10, dc);
	char b[48];
	snprintf(b, sizeof b, "%s X%+5d Y%+5d", lab, raw_x, raw_y);
	text_c(cx, cy + r + 12, 2, RGB(170, 175, 200), b);
}

static void trig_view(int x, int y, int w, int h, float v, int raw, const char *lab)
{
	fill_rrect(x, y, w, h, 8, RGB(30, 33, 50));
	int fw = (int)(w * v);
	if (fw > 0) fill_rect(x + 3, y + 3, fw - 6 > 0 ? fw - 6 : 0, h - 6, cmix(RGB(40, 160, 255), RGB(255, 80, 120), v));
	char b[32];
	snprintf(b, sizeof b, "%s %4d", lab, raw);
	text(x + 10, y + h / 2 - 8, 2, RGB(235, 235, 245), b);
}

static void pad_draw(void)
{
	clear(RGB(8, 9, 18));
	const uint32_t body = RGB(22, 25, 40), edge = RGB(60, 66, 100);
	int bx = 40, by = 130, bw = W - 80, bh = H - 200;
	fill_rrect(bx - 3, by - 3, bw + 6, bh + 6, 70, edge);
	fill_rrect(bx, by, bw, bh, 68, body);

	text_c(W / 2, 12, 3, RGB(230, 235, 255), "GAMEPAD TEST");
	/* shoulders and triggers */
	trig_view(60, 16, 320, 40, trig_l, absraw[ABS_Z], "L2 ABS_Z");
	pill(60, 66, 320, 40, key[BTN_TL], RGB(255, 200, 80), "L1");
	trig_view(W - 380, 16, 320, 40, trig_r, absraw[ABS_RZ], "R2 ABS_RZ");
	pill(W - 380, 66, 320, 40, key[BTN_TR], RGB(255, 200, 80), "R1");
	/* top-centre side keys */
	pill(W / 2 - 250, 66, 150, 40, key[KEY_VOLUMEDOWN], RGB(200, 140, 255), "VOL-");
	pill(W / 2 - 75, 66, 150, 40, key[KEY_VOLUMEUP], RGB(200, 140, 255), "VOL+");
	pill(W / 2 + 100, 66, 150, 40, key[KEY_POWER], RGB(255, 110, 110), "POWER");

	/* left: stick + d-pad */
	int lx = 215, sy = 280, dy = 520;
	stick_view(lx, sy, 90, stick_lx, stick_ly, key[BTN_THUMBL], absraw[ABS_X], absraw[ABS_Y], 0, "L");
	{
		int a = 34, c = lx;
		uint32_t on = RGB(255, 220, 90);
		fill_rect(c - a / 2 - 2, dy - 3 * a / 2 - 2, a + 4, 3 * a + 4, RGB(50, 54, 80));
		fill_rect(c - 3 * a / 2 - 2, dy - a / 2 - 2, 3 * a + 4, a + 4, RGB(50, 54, 80));
		fill_rect(c - a / 2, dy - 3 * a / 2, a, a, lit(key[BTN_DPAD_UP], on));
		fill_rect(c - a / 2, dy + a / 2, a, a, lit(key[BTN_DPAD_DOWN], on));
		fill_rect(c - 3 * a / 2, dy - a / 2, a, a, lit(key[BTN_DPAD_LEFT], on));
		fill_rect(c + a / 2, dy - a / 2, a, a, lit(key[BTN_DPAD_RIGHT], on));
		fill_rect(c - a / 2, dy - a / 2, a, a, RGB(42, 46, 66));
	}
	/* right: face buttons + stick (positions follow evdev SOUTH/EAST/NORTH/WEST) */
	int rx = W - 215, fy = 280;
	struct { int code, ox, oy; const char *l; uint32_t c; } fb[4] = {
		{ BTN_SOUTH, 0, 62, "A", RGB(110, 230, 120) },
		{ BTN_EAST, 62, 0, "B", RGB(255, 100, 100) },
		{ BTN_NORTH, 0, -62, "X", RGB(100, 170, 255) },
		{ BTN_WEST, -62, 0, "Y", RGB(255, 220, 90) },
	};
	for (int i = 0; i < 4; i++) {
		int on = key[fb[i].code];
		if (on) glow(rx + fb[i].ox, fy + fb[i].oy, 60, cscale(fb[i].c, 0.5f));
		fill_circle(rx + fb[i].ox, fy + fb[i].oy, 30, lit(on, fb[i].c));
		circle(rx + fb[i].ox, fy + fb[i].oy, 30, cscale(fb[i].c, on ? 1 : 0.5f), 2);
		text_c(rx + fb[i].ox, fy + fb[i].oy - 12, 3, on ? RGB(10, 10, 20) : fb[i].c, fb[i].l);
	}
	stick_view(rx, dy, 90, stick_rx, stick_ry, key[BTN_THUMBR], absraw[ABS_RX], absraw[ABS_RY], 1, "R");

	/* centre "screen" with event log */
	int sx0 = 380, sy0 = 160, sw = W - 760, sh = 400;
	fill_rect(sx0 - 4, sy0 - 4, sw + 8, sh + 8, RGB(5, 5, 8));
	fill_rect(sx0, sy0, sw, sh, RGB(10, 14, 22));
	text(sx0 + 12, sy0 + 10, 2, RGB(120, 200, 255), "LAST EVENTS");
	for (int i = 0; i < logn; i++) {
		float age = (float)(now_s - evlog[i].t);
		float f = age < 0.25f ? 1 : age > 6 ? 0.35f : 1 - (age - 0.25f) * 0.65f / 5.75f;
		uint32_t c = evlog[i].type == EV_KEY ? RGB(255, 230, 150) : RGB(150, 220, 255);
		text(sx0 + 12, sy0 + 40 + i * 25, 2, cscale(c, f), evlog[i].s);
	}
	if (!logn) text_c(sx0 + sw / 2, sy0 + sh / 2 - 8, 2, RGB(90, 100, 130), "press something");

	/* bottom row: select / home / back / start */
	int py = 590;
	pill(sx0, py, 130, 40, key[BTN_SELECT], RGB(150, 230, 255), "SELECT");
	pill(sx0 + 150, py, 120, 40, key[BTN_MODE], RGB(150, 230, 255), "HOME");
	pill(sx0 + sw - 270, py, 120, 40, key[KEY_BACK], RGB(150, 230, 255), "BACK");
	pill(sx0 + sw - 130, py, 130, 40, key[BTN_START], RGB(150, 230, 255), "START");

	text(24, H - 24, 2, RGB(170, 170, 190), "HOLD B: MENU   SELECT+START: QUIT");
	if (b_hold > 0) fill_rect(24, H - 30, (int)(text_w("HOLD B: MENU", 2) * b_hold), 3, RGB(255, 100, 100));
	if (dev_fd[DEV_PAD] < 0 && !opt_headless)
		text_c(W / 2, sy0 + sh - 30, 2, RGB(255, 90, 90), "controller not found");
}

/* ------------------------------------------------------------------ game */
#define MAXE 200
#define MAXB 200
#define MAXP 4000
#define HUD_H 50
typedef struct { float x, y, vx, vy, life, max, size; uint32_t c; } Part;
typedef struct { float x, y, vx, vy, r, ang, spin, warn, flash; int type, hp, alive; } Enemy;
typedef struct { float x, y, vx, vy, life; int alive; } Bullet;

static Part parts[MAXP];
static int nparts;
static Enemy en[MAXE];
static Bullet bul[MAXB];
static struct {
	float x, y, vx, vy, fx, fy, ax, ay;   /* pos, vel, facing, aim */
	float energy, fire_cd, invuln, spawn_t, t, shake, shock_t, shock_x, shock_y, prev_lt, over_t;
	int lives, bombs, score, best, kills, mult, paused, over, god, next_bomb;
} g;
static struct { float x, y, d; } gstars[220];

static void part(float x, float y, float vx, float vy, float life, float size, uint32_t c)
{
	if (nparts >= MAXP) return;
	parts[nparts++] = (Part){ x, y, vx, vy, life, life, size, c };
}

static void burst(float x, float y, int n, float sp, uint32_t c, float life)
{
	for (int i = 0; i < n; i++) {
		float a = frand() * 2 * PI, s = sp * (0.2f + 0.8f * frand());
		part(x, y, cosf(a) * s, sinf(a) * s, life * (0.5f + 0.5f * frand()), frange(1.5f, 4), c);
	}
}

static const uint32_t ecol[3] = { RGB(80, 255, 170), RGB(255, 150, 50), RGB(240, 80, 255) };

static Enemy *enemy_new(int type, float x, float y, float warn)
{
	for (int i = 0; i < MAXE; i++)
		if (!en[i].alive) {
			Enemy *e = &en[i];
			memset(e, 0, sizeof *e);
			e->alive = 1;
			e->type = type;
			e->x = x;
			e->y = y;
			e->warn = warn;
			e->ang = frand() * 2 * PI;
			e->spin = frange(-3, 3);
			e->r = type == 2 ? 28 : type == 1 ? 15 : 15;
			e->hp = type == 2 ? 5 : 1;
			if (type == 1) {
				float a = frand() * 2 * PI, s = 300 + g.t * 2;
				e->vx = cosf(a) * s;
				e->vy = sinf(a) * s;
			}
			return e;
		}
	return NULL;
}

static void game_start(void)
{
	int best = g.best, god = g.god;
	memset(&g, 0, sizeof g);
	memset(en, 0, sizeof en);
	memset(bul, 0, sizeof bul);
	nparts = 0;
	g.best = best;
	g.god = god;
	g.x = W / 2;
	g.y = (H + HUD_H) / 2;
	g.fx = 1;
	g.lives = 3;
	g.bombs = 3;
	g.energy = 1;
	g.mult = 1;
	g.invuln = 2;
	g.spawn_t = 1.0f;
	g.next_bomb = 10000;
	for (int i = 0; i < 220; i++) { gstars[i].x = frand() * W; gstars[i].y = frand() * H; gstars[i].d = frange(0.1f, 1); }
}

static void kill_enemy(Enemy *e)
{
	static const int pts[3] = { 100, 150, 300 };
	e->alive = 0;
	g.kills++;
	g.mult = 1 + g.kills / 20;
	if (g.mult > 8) g.mult = 8;
	g.score += pts[e->type] * g.mult;
	if (g.score >= g.next_bomb) { g.bombs++; g.next_bomb += 10000; }
	burst(e->x, e->y, e->type == 2 ? 70 : 35, e->type == 2 ? 420 : 300, ecol[e->type], 0.8f);
	burst(e->x, e->y, 10, 120, RGB(255, 255, 255), 0.4f);
	g.shake += e->type == 2 ? 6 : 2;
	if (e->type == 2)
		for (int i = 0; i < 3; i++) {
			Enemy *s = enemy_new(0, e->x, e->y, 0);
			if (s) {
				float a = i * 2 * PI / 3 + frand();
				s->vx = cosf(a) * 260;
				s->vy = sinf(a) * 260;
				s->r = 11;
			}
		}
}

static void ship_hit(void)
{
	burst(g.x, g.y, 160, 520, RGB(120, 200, 255), 1.2f);
	burst(g.x, g.y, 60, 300, RGB(255, 255, 255), 0.6f);
	g.shake = 22;
	g.kills = 0;
	g.mult = 1;
	if (--g.lives <= 0) {
		g.over = 1;
		g.over_t = 0;
		if (g.score > g.best) g.best = g.score;
		return;
	}
	g.invuln = 2.5f;
	for (int i = 0; i < MAXE; i++) /* clear the area so the respawn is fair */
		if (en[i].alive && hypotf(en[i].x - g.x, en[i].y - g.y) < 200) kill_enemy(&en[i]);
}

static void bomb(void)
{
	if (g.bombs <= 0 || g.shock_t > 0) return;
	g.bombs--;
	g.shock_t = 0.0001f;
	g.shock_x = g.x;
	g.shock_y = g.y;
	g.shake = 16;
	burst(g.x, g.y, 120, 700, RGB(255, 240, 160), 0.9f);
}

static void game_update(float dt)
{
	/* particles always run (also behind pause/game over) */
	for (int i = 0; i < nparts;) {
		Part *p = &parts[i];
		p->life -= dt;
		if (p->life <= 0) { parts[i] = parts[--nparts]; continue; }
		p->x += p->vx * dt;
		p->y += p->vy * dt;
		float d = expf(-2.2f * dt);
		p->vx *= d;
		p->vy *= d;
		i++;
	}
	g.shake *= expf(-8 * dt);

	if (g.over) {
		g.over_t += dt;
		if (g.over_t > 0.8f && (hit[BTN_SOUTH] || hit[BTN_START])) game_start();
		else if (hit[BTN_EAST]) screen = SCR_MENU;
		return;
	}
	if (hit[BTN_START]) g.paused = !g.paused;
	if (g.paused) {
		if (hit[BTN_SOUTH]) g.paused = 0;
		if (hit[BTN_EAST]) { g.paused = 0; screen = SCR_MENU; }
		return;
	}
	g.t += dt;

	/* movement: left stick (with deadzone) or d-pad */
	float mx, my;
	apply_dz(stick_lx, stick_ly, &mx, &my);
	if (key[BTN_DPAD_LEFT]) mx = -1;
	if (key[BTN_DPAD_RIGHT]) mx = 1;
	if (key[BTN_DPAD_UP]) my = -1;
	if (key[BTN_DPAD_DOWN]) my = 1;
	float mm = hypotf(mx, my);
	if (mm > 1) { mx /= mm; my /= mm; }
	int boosting = (trig_r > 0.3f || key[BTN_TR]) && g.energy > 0.02f && mm > 0.1f;
	float acc = boosting ? 4200 : 2600, maxsp = boosting ? 880 : 500;
	if (boosting) g.energy -= dt * 0.55f;
	else g.energy += dt * 0.22f;
	if (g.energy > 1) g.energy = 1;
	if (g.energy < 0) g.energy = 0;
	g.vx += mx * acc * dt;
	g.vy += my * acc * dt;
	float fr = expf(-(mm > 0.1f ? 2.0f : 5.0f) * dt);
	g.vx *= fr;
	g.vy *= fr;
	float sp = hypotf(g.vx, g.vy);
	if (sp > maxsp) { g.vx *= maxsp / sp; g.vy *= maxsp / sp; }
	g.x += g.vx * dt;
	g.y += g.vy * dt;
	if (g.x < 16) { g.x = 16; g.vx = 0; }
	if (g.x > W - 16) { g.x = W - 16; g.vx = 0; }
	if (g.y < HUD_H + 16) { g.y = HUD_H + 16; g.vy = 0; }
	if (g.y > H - 16) { g.y = H - 16; g.vy = 0; }
	if (mm > 0.1f && sp > 40) {
		float bx = -g.vx / sp, by = -g.vy / sp;
		int n = boosting ? 4 : 1;
		for (int i = 0; i < n; i++)
			part(g.x + bx * 14, g.y + by * 14, bx * frange(100, 300) + frange(-60, 60),
			     by * frange(100, 300) + frange(-60, 60), frange(0.2f, 0.45f), 2,
			     boosting ? RGB(255, 170, 60) : RGB(60, 140, 255));
	}

	/* aiming / firing: right stick, or A fires where the ship faces */
	float ax, ay;
	apply_dz(stick_rx, stick_ry, &ax, &ay);
	float am = hypotf(ax, ay);
	int firing = 0;
	if (am > 0.25f) { ax /= am; ay /= am; firing = 1; }
	else if (key[BTN_SOUTH]) { ax = g.fx; ay = g.fy; firing = 1; }
	if (firing) { g.fx = ax; g.fy = ay; }
	else if (sp > 60) { g.fx = g.vx / sp; g.fy = g.vy / sp; }
	g.fire_cd -= dt;
	if (firing && g.fire_cd <= 0) {
		g.fire_cd = 0.075f;
		for (int k = -1; k <= 1; k += 2) {
			for (int i = 0; i < MAXB; i++)
				if (!bul[i].alive) {
					float a = atan2f(ay, ax) + k * 0.04f;
					bul[i] = (Bullet){ g.x + ax * 18 - ay * k * 6, g.y + ay * 18 + ax * k * 6,
							   cosf(a) * 1250 + g.vx * 0.3f, sinf(a) * 1250 + g.vy * 0.3f,
							   0.8f, 1 };
					break;
				}
		}
	}

	/* bomb: L2 edge or L1 */
	if ((trig_l > 0.5f && g.prev_lt <= 0.5f) || hit[BTN_TL]) bomb();
	g.prev_lt = trig_l;
	if (g.shock_t > 0) {
		g.shock_t += dt;
		float rr = g.shock_t / 0.5f * 420;
		for (int i = 0; i < MAXE; i++)
			if (en[i].alive && en[i].warn <= 0 && hypotf(en[i].x - g.shock_x, en[i].y - g.shock_y) < rr)
				kill_enemy(&en[i]);
		if (g.shock_t > 0.5f) g.shock_t = 0;
	}

	/* spawning */
	g.spawn_t -= dt;
	if (g.spawn_t <= 0) {
		float interval = 1.5f - g.t * 0.015f;
		if (interval < 0.35f) interval = 0.35f;
		g.spawn_t = interval;
		int n = 1 + (int)(g.t / 25) + (frand() < 0.3f);
		for (int k = 0; k < n; k++) {
			float x, y;
			int tries = 0;
			do {
				x = frange(40, W - 40);
				y = frange(HUD_H + 40, H - 40);
			} while (hypotf(x - g.x, y - g.y) < 280 && ++tries < 20);
			float r = frand();
			int type = r < 0.55f ? 0 : r < (g.t > 20 ? 0.85f : 1.0f) ? 1 : 2;
			if (g.t < 8) type = 0;
			enemy_new(type, x, y, 0.8f);
		}
	}

	/* enemies */
	for (int i = 0; i < MAXE; i++) {
		Enemy *e = &en[i];
		if (!e->alive) continue;
		e->ang += e->spin * dt;
		e->flash -= dt;
		if (e->warn > 0) { e->warn -= dt; continue; }
		float dx = g.x - e->x, dy = g.y - e->y, d = hypotf(dx, dy) + 0.01f;
		if (e->type == 0) {
			float s = 170 + g.t * 1.5f;
			if (s > 330) s = 330;
			e->vx += dx / d * 600 * dt;
			e->vy += dy / d * 600 * dt;
			float v = hypotf(e->vx, e->vy);
			if (v > s) { e->vx *= s / v; e->vy *= s / v; }
		} else if (e->type == 2) {
			e->vx += (dx / d * 90 - e->vx) * dt;
			e->vy += (dy / d * 90 - e->vy) * dt;
		}
		e->x += e->vx * dt;
		e->y += e->vy * dt;
		if (e->x < e->r) { e->x = e->r; e->vx = fabsf(e->vx); }
		if (e->x > W - e->r) { e->x = W - e->r; e->vx = -fabsf(e->vx); }
		if (e->y < HUD_H + e->r) { e->y = HUD_H + e->r; e->vy = fabsf(e->vy); }
		if (e->y > H - e->r) { e->y = H - e->r; e->vy = -fabsf(e->vy); }
		/* soft separation between seekers */
		if (e->type == 0)
			for (int j = i + 1; j < MAXE; j++) {
				Enemy *o = &en[j];
				if (!o->alive || o->warn > 0 || o->type != 0) continue;
				float ox = o->x - e->x, oy = o->y - e->y, od = ox * ox + oy * oy;
				if (od < 900 && od > 0.01f) {
					od = sqrtf(od);
					float push = (30 - od) * 0.5f / od;
					e->x -= ox * push; e->y -= oy * push;
					o->x += ox * push; o->y += oy * push;
				}
			}
		if (g.invuln <= 0 && !g.god && d < e->r + 12) { ship_hit(); if (g.over) return; }
	}
	if (g.invuln > 0) g.invuln -= dt;

	/* bullets */
	for (int i = 0; i < MAXB; i++) {
		Bullet *b = &bul[i];
		if (!b->alive) continue;
		b->life -= dt;
		b->x += b->vx * dt;
		b->y += b->vy * dt;
		if (b->life <= 0 || b->x < 0 || b->x > W || b->y < HUD_H || b->y > H) {
			if (b->life > 0) burst(b->x, b->y, 3, 120, RGB(255, 230, 120), 0.2f);
			b->alive = 0;
			continue;
		}
		for (int j = 0; j < MAXE; j++) {
			Enemy *e = &en[j];
			if (!e->alive || e->warn > 0) continue;
			float dx = b->x - e->x, dy = b->y - e->y;
			if (dx * dx + dy * dy < (e->r + 4) * (e->r + 4)) {
				b->alive = 0;
				e->flash = 0.06f;
				e->vx += b->vx * 0.02f;
				e->vy += b->vy * 0.02f;
				burst(b->x, b->y, 4, 160, ecol[e->type], 0.25f);
				if (--e->hp <= 0) kill_enemy(e);
				break;
			}
		}
	}
}

static void draw_ship(float x, float y, float fx, float fy, float s, uint32_t c)
{
	float px_ = -fy, py_ = fx;
	float nx = x + fx * s * 1.4f, ny = y + fy * s * 1.4f;
	float lx = x - fx * s + px_ * s, ly = y - fy * s + py_ * s;
	float rx = x - fx * s - px_ * s, ry = y - fy * s - py_ * s;
	float cx = x - fx * s * 0.4f, cy = y - fy * s * 0.4f;
	line(nx, ny, lx, ly, c, 3);
	line(nx, ny, rx, ry, c, 3);
	line(lx, ly, cx, cy, c, 3);
	line(rx, ry, cx, cy, c, 3);
}

static void game_draw(void)
{
	int ox = (int)(frange(-1, 1) * g.shake), oy = (int)(frange(-1, 1) * g.shake);
	clear(RGB(4, 5, 12));
	/* grid with a ripple from the shockwave */
	for (int x = (ox % 64 + 64) % 64; x < W; x += 64) fill_rect(x, HUD_H, 1, H - HUD_H, RGB(14, 18, 36));
	for (int y = HUD_H + (oy % 64 + 64) % 64; y < H; y += 64) fill_rect(0, y, W, 1, RGB(14, 18, 36));
	for (int i = 0; i < 220; i++) {
		float sx = gstars[i].x - g.x * gstars[i].d * 0.15f, sy = gstars[i].y - g.y * gstars[i].d * 0.15f;
		sx = fmodf(sx + W * 10, W);
		sy = HUD_H + fmodf(sy + H * 10, H - HUD_H);
		px((int)sx + ox, (int)sy + oy, cscale(RGB(170, 190, 255), gstars[i].d * 0.8f));
	}

	if (g.shock_t > 0) {
		float f = g.shock_t / 0.5f;
		ring_add(g.shock_x + ox, g.shock_y + oy, f * 420, 18 * (1 - f) + 4, cscale(RGB(255, 230, 150), 1 - f));
	}

	for (int i = 0; i < MAXE; i++) {
		Enemy *e = &en[i];
		if (!e->alive) continue;
		float x = e->x + ox, y = e->y + oy;
		uint32_t c = ecol[e->type];
		if (e->warn > 0) {
			float p = 0.5f + 0.5f * sinf(e->warn * 30);
			circle((int)x, (int)y, (int)(e->r + e->warn * 40), cscale(c, 0.3f + 0.4f * p), 2);
			continue;
		}
		if (e->flash > 0) c = RGB(255, 255, 255);
		glow(x, y, e->r * 2.2f, cscale(c, 0.35f));
		if (e->type == 0) {
			poly(x, y, e->r, 4, e->ang, c, 3);
			poly(x, y, e->r * 0.45f, 4, -e->ang, c, 2);
		} else if (e->type == 1) {
			float a = atan2f(e->vy, e->vx);
			poly(x, y, e->r, 3, a, c, 3);
		} else {
			poly(x, y, e->r, 6, e->ang, c, 3);
			poly(x, y, e->r * 0.55f, 6, -e->ang * 1.5f, c, 2);
		}
	}

	for (int i = 0; i < MAXB; i++) {
		if (!bul[i].alive) continue;
		float x = bul[i].x + ox, y = bul[i].y + oy;
		glow(x, y, 9, RGB(140, 120, 40));
		float l = 1.0f / 1250 * 14;
		line(x - bul[i].vx * l, y - bul[i].vy * l, x, y, RGB(255, 250, 200), 3);
	}

	for (int i = 0; i < nparts; i++) {
		Part *p = &parts[i];
		float f = p->life / p->max;
		uint32_t c = cscale(p->c, f);
		int s = (int)(p->size * (0.5f + f));
		int x = (int)p->x + ox, y = (int)p->y + oy;
		for (int j = 0; j < s; j++)
			for (int k = 0; k < s; k++) addpx(x + k, y + j, c);
	}

	if (!g.over && (g.invuln <= 0 || ((int)(g.invuln * 12) & 1))) {
		glow(g.x + ox, g.y + oy, 44, RGB(30, 70, 110));
		draw_ship(g.x + ox, g.y + oy, g.fx, g.fy, 14, RGB(150, 225, 255));
	}

	/* HUD */
	fill_rect(0, 0, W, HUD_H, RGB(10, 12, 26));
	fill_rect(0, HUD_H - 2, W, 2, RGB(40, 60, 110));
	textf(16, 9, 4, RGB(255, 255, 255), "%08d", g.score);
	textf(290, 17, 2, g.mult > 1 ? RGB(255, 200, 80) : RGB(120, 120, 150), "x%d", g.mult);
	for (int i = 0; i < g.lives && i < 6; i++) draw_ship(370 + i * 34, 25, 0, -1, 9, RGB(150, 225, 255));
	text(590, 17, 2, RGB(255, 230, 150), "BOMB");
	for (int i = 0; i < g.bombs && i < 8; i++) fill_circle(674 + i * 22, 25, 7, RGB(255, 200, 90));
	text(870, 17, 2, RGB(120, 200, 255), "BOOST");
	fill_rect(960, 16, 160, 18, RGB(30, 34, 60));
	fill_rect(962, 18, (int)(156 * g.energy), 14, g.energy > 0.3f ? RGB(255, 170, 60) : RGB(255, 80, 80));
	textf(W - 190, 17, 2, RGB(150, 150, 180), "BEST %06d", g.best > g.score ? g.best : g.score);

	if (g.paused) {
		dim_rect(0, HUD_H, W, H - HUD_H, 1);
		text_c(W / 2, H / 2 - 70, 6, RGB(255, 255, 255), "PAUSED");
		text_c(W / 2, H / 2 + 10, 2, RGB(200, 200, 220), "A / START: RESUME    B: MENU");
		text_c(W / 2, H / 2 + 50, 2, RGB(150, 150, 180),
		       "L-STICK MOVE  R-STICK AIM+FIRE  A FIRE  R2/R1 BOOST  L2/L1 BOMB");
	}
	if (g.over) {
		dim_rect(0, HUD_H, W, H - HUD_H, 1);
		float t = g.over_t;
		text_c(W / 2, H / 2 - 90, 8, hue(t * 0.3f), "GAME OVER");
		textf(W / 2 - text_w("SCORE 00000000", 3) / 2, H / 2 + 10, 3, RGB(255, 255, 255), "SCORE %08d", g.score);
		if (g.score >= g.best && g.score > 0) text_c(W / 2, H / 2 + 50, 2, RGB(255, 220, 90), "NEW BEST!");
		text_c(W / 2, H / 2 + 90, 2, RGB(200, 200, 220), "A: AGAIN    B: MENU");
	}
	if (g.t < 4 && !g.paused && !g.over) {
		text_c(W / 2, H - 120, 3, cscale(RGB(220, 230, 255), (4 - g.t) / 2), "VOID DRIFTER");
		text_c(W / 2, H - 80, 2, cscale(RGB(170, 180, 210), (4 - g.t) / 2),
		       "L-STICK MOVE  R-STICK AIM+FIRE  R2 BOOST  L2 BOMB  START PAUSE");
	}
}

/* ------------------------------------------------------- headless driver */
static void sim_key(int code, int v)
{
	struct input_event e = { .type = EV_KEY, .code = code, .value = v };
	handle_event(&e);
}
static void sim_abs(int code, int v)
{
	struct input_event e = { .type = EV_ABS, .code = code, .value = v };
	handle_event(&e);
}

static void sim_frame(int f, int n)
{
	float t = f / 60.0f;
	if (screen == SCR_MENU) {
		if (f == n / 2) { sim_key(BTN_DPAD_DOWN, 1); sim_key(BTN_DPAD_DOWN, 0); }
	} else if (screen == SCR_PAD) {
		if (f == 10) { sim_key(BTN_SOUTH, 1); sim_key(BTN_SOUTH, 0); }
		if (f == 20) { sim_key(BTN_DPAD_LEFT, 1); sim_key(KEY_VOLUMEUP, 1); sim_key(KEY_VOLUMEUP, 0); }
		if (f == 30) { sim_key(BTN_NORTH, 1); sim_key(BTN_TR, 1); sim_key(KEY_POWER, 1); sim_key(KEY_POWER, 0); }
		if (f == 40) { sim_key(BTN_SELECT, 1); sim_key(BTN_SELECT, 0); sim_key(BTN_THUMBR, 1); }
		sim_abs(ABS_X, (int)(cosf(t * 2) * 900));
		sim_abs(ABS_Y, (int)(sinf(t * 2) * 900));
		sim_abs(ABS_RX, (int)(cosf(t * 3) * 1250));
		sim_abs(ABS_RY, (int)(-0.4f * 1300));
		sim_abs(ABS_Z, (int)(f * 20 % 1500));
		sim_abs(ABS_RZ, 1350);
	} else {
		/* steer towards a point wandering around the arena */
		float tx = W / 2 + cosf(t * 0.6f) * W * 0.3f, ty = (H + HUD_H) / 2 + sinf(t * 0.9f) * H * 0.3f;
		float sx = (tx - g.x) / 150, sy = (ty - g.y) / 150, sm = hypotf(sx, sy);
		if (sm > 1) { sx /= sm; sy /= sm; }
		sim_abs(ABS_X, (int)(sx * 1300));
		sim_abs(ABS_Y, (int)(sy * 1300) * (opt_invert_y ? -1 : 1));
		float bd = 1e9f, bx = 1, by = 0;
		for (int i = 0; i < MAXE; i++)
			if (en[i].alive && en[i].warn <= 0) {
				float d = hypotf(en[i].x - g.x, en[i].y - g.y);
				if (d < bd) { bd = d; bx = (en[i].x - g.x) / d; by = (en[i].y - g.y) / d; }
			}
		sim_abs(ABS_RX, (int)(bx * 1300));
		sim_abs(ABS_RY, (int)(by * 1300) * (opt_invert_y ? -1 : 1));
		sim_abs(ABS_RZ, (f % 240) < 60 ? 1400 : 0);
		sim_abs(ABS_Z, f == n - 12 ? 1400 : 0);
	}
}

static int write_ppm(const char *path, const uint32_t *buf, int w, int h, int stride)
{
	FILE *f = fopen(path, "wb");
	if (!f) { perror(path); return -1; }
	fprintf(f, "P6\n%d %d\n255\n", w, h);
	uint8_t *row = malloc(w * 3);
	for (int y = 0; y < h; y++) {
		for (int x = 0; x < w; x++) {
			uint32_t c = buf[y * stride + x];
			row[x * 3] = c >> 16;
			row[x * 3 + 1] = c >> 8;
			row[x * 3 + 2] = c;
		}
		fwrite(row, 1, w * 3, f);
	}
	free(row);
	fclose(f);
	return 0;
}

/* ------------------------------------------------------------------ main */
static double mono(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return ts.tv_sec + ts.tv_nsec * 1e-9;
}

static void usage(void)
{
	fprintf(stderr,
		"usage: rp4demo [--rotate N] [--invert-y] [--fb DEV] [--thermal PATH] [--fps N]\n"
		"               [--headless FRAMES --screen menu|pad|game --out PREFIX]\n"
		"  --rotate N   canvas->fb rotation, N*90 deg clockwise (default 1 = D-pad left)\n"
		"  --invert-y   flip both stick Y axes\n"
		"  --headless   render FRAMES with scripted input to PREFIX_logical.ppm and\n"
		"               PREFIX_fb.ppm (fake 750x1334 fb, line_length 3072); no device access\n"
		"  Exit: SELECT+START, menu QUIT, SIGINT/SIGTERM\n");
}

int main(int argc, char **argv)
{
	for (int i = 1; i < argc; i++) {
		const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
		if (!strcmp(a, "--rotate") && v) { opt_rotate = atoi(v) & 3; i++; }
		else if (!strcmp(a, "--headless") && v) { opt_headless = atoi(v); i++; }
		else if (!strcmp(a, "--screen") && v) { opt_screen = v; i++; }
		else if (!strcmp(a, "--out") && v) { opt_out = v; i++; }
		else if (!strcmp(a, "--fb") && v) { opt_fb = v; i++; }
		else if (!strcmp(a, "--thermal") && v) { opt_thermal = v; i++; }
		else if (!strcmp(a, "--fps") && v) { opt_fps = atoi(v); if (opt_fps < 10) opt_fps = 10; i++; }
		else if (!strcmp(a, "--invert-y")) opt_invert_y = 1;
		else { usage(); return a[2] == 'h' && a[3] == 'e' ? 0 : 2; }
	}

	if (opt_headless) {
		FW = 750;
		FH = 1334;
		fb_stride = 3072 / 4;
		fb_std = 1;
	} else if (fb_open()) {
		return 1;
	}
	if (opt_rotate & 1) { W = FH; H = FW; } else { W = FW; H = FH; }
	cv = calloc((size_t)W * H, 4);
	shadow = calloc((size_t)fb_stride * FH, 4);
	if (!cv || !shadow) { fprintf(stderr, "out of memory\n"); return 1; }
	stars_init();

	if (opt_headless) {
		g.god = 1;
		screen = !strcmp(opt_screen, "pad") ? SCR_PAD : !strcmp(opt_screen, "game") ? SCR_GAME : SCR_MENU;
		if (screen == SCR_GAME) game_start();
		temp_c = 47.5f;
		fps_val = 60;
		frame_ms = 3.2;
		dev_fd[DEV_PAD] = dev_fd[DEV_KPD] = dev_fd[DEV_PMIC] = -1;
		double bench_t0 = mono();
		for (int f = 0; f < opt_headless; f++) {
			now_s = f / 60.0;
			memset(hit, 0, sizeof hit);
			sim_frame(f, opt_headless);
			update_axes();
			if (screen == SCR_MENU) menu_update(1 / 60.0f);
			else if (screen == SCR_PAD) pad_update(1 / 60.0f);
			else game_update(1 / 60.0f);
			/* draw every frame: exercises the renderer and gives a cost estimate */
			if (screen == SCR_MENU) menu_draw();
			else if (screen == SCR_PAD) pad_draw();
			else game_draw();
			overlay();
			rotate_to_shadow();
		}
		double el = mono() - bench_t0;
		char p[512];
		snprintf(p, sizeof p, "%s_logical.ppm", opt_out);
		write_ppm(p, cv, W, H, W);
		snprintf(p, sizeof p, "%s_fb.ppm", opt_out);
		write_ppm(p, shadow, FW, FH, fb_stride);
		fprintf(stderr, "wrote %s_logical.ppm (%dx%d) and %s_fb.ppm (%dx%d stride %d); %.2f ms/frame\n",
			opt_out, W, H, opt_out, FW, FH, fb_stride, el * 1000 / opt_headless);
		return 0;
	}

	signal(SIGINT, on_quit);
	signal(SIGTERM, on_quit);
	signal(SIGHUP, on_quit);
	signal(SIGSEGV, on_fatal);
	signal(SIGBUS, on_fatal);
	signal(SIGABRT, on_fatal);
	signal(SIGFPE, on_fatal);
	atexit(console_restore);
	console_grab();
	input_scan();
	read_temp();
	rng_state ^= (uint32_t)(mono() * 1e6);

	double frame_dt = 1.0 / opt_fps;
	double t0 = mono(), last = t0, deadline = t0 + frame_dt, fps_t = t0, temp_t = t0;
	int fps_n = 0;
	double work_acc = 0;
	while (!quit_flag) {
		double t = mono();
		now_s = t - t0;
		float dt = (float)(t - last);
		if (dt > 0.05f) dt = 0.05f;
		last = t;

		memset(hit, 0, sizeof hit);
		input_poll();
		if (key[BTN_SELECT] && key[BTN_START]) break;

		if (screen == SCR_MENU) { menu_update(dt); }
		else if (screen == SCR_PAD) { pad_update(dt); }
		else { game_update(dt); }
		if (quit_flag) break;
		if (screen == SCR_MENU) menu_draw();
		else if (screen == SCR_PAD) pad_draw();
		else game_draw();
		overlay();
		present();
		frame_no++;

		double t1 = mono();
		work_acc += t1 - t;
		fps_n++;
		if (t1 - fps_t >= 0.5) {
			fps_val = fps_n / (t1 - fps_t);
			frame_ms = work_acc / fps_n * 1000;
			fps_n = 0;
			work_acc = 0;
			fps_t = t1;
		}
		if (t1 - temp_t >= 1.0) { read_temp(); temp_t = t1; }

		/* pace: sleep to the next 1/fps deadline; resync if we fell behind */
		if (t1 > deadline + frame_dt) deadline = t1;
		struct timespec ts = { (time_t)deadline, (long)((deadline - (time_t)deadline) * 1e9) };
		clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &ts, NULL);
		deadline += frame_dt;
	}
	console_restore();
	fprintf(stderr, "rp4demo: bye (%u frames)\n", frame_no);
	return 0;
}
