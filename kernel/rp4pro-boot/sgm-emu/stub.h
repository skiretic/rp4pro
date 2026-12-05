/* userspace stubs for the rp4pro-sgm41513 emulation test (check30) */
#pragma once
#include <stdio.h>
#include <stdint.h>
#include <stdarg.h>
#include <errno.h>
#include <stdbool.h>
typedef uint8_t u8;
typedef uint32_t u32;
#define BIT(n) (1u << (n))
#define GENMASK(h, l) (((~0u) << (l)) & (~0u >> (31 - (h))))
#define __bf_shf(x) (__builtin_ffs(x) - 1)
#define FIELD_PREP(m, v) (((u32)(v) << __bf_shf(m)) & (m))
#define FIELD_GET(m, r) (((u32)(r) & (m)) >> __bf_shf(m))
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
struct device { int dummy; };
struct i2c_client { struct device dev; unsigned short addr; };
struct of_device_id { char compatible[128]; };
struct device_driver { const char *name; const struct of_device_id *of_match_table; int suppress_bind_attrs; };
struct i2c_driver { struct device_driver driver; int (*probe)(struct i2c_client *); };
int i2c_smbus_read_byte_data(struct i2c_client *c, u8 reg);
int i2c_smbus_write_byte_data(struct i2c_client *c, u8 reg, u8 val);
void emu_log(const char *lvl, const char *fmt, ...);
#define dev_info(d, ...) emu_log("info", __VA_ARGS__)
#define dev_crit(d, ...) emu_log("crit", __VA_ARGS__)
static inline int scnprintf(char *b, size_t n, const char *f, ...)
{ va_list a; int r; if (!n) return 0; va_start(a, f); r = vsnprintf(b, n, f, a); va_end(a); return r < 0 ? 0 : ((size_t)r >= n ? (int)n - 1 : r); }
#define MODULE_DEVICE_TABLE(a, b)
#define MODULE_DESCRIPTION(x)
#define MODULE_LICENSE(x)
#define module_i2c_driver(d) void *emu_drv_ref = &d;
