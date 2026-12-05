/* userspace stubs for the rp4pro-dpxbar emulation test (check32dp).  Every kernel header the driver includes maps here. */
#pragma once
#include <stdio.h>
#include <stdint.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <stdbool.h>
#include <sys/types.h>
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
#define GFP_KERNEL 0
#define EPROBE_DEFER 517
#define IS_ERR(p) ((unsigned long)(p) >= (unsigned long)-4095)
#define PTR_ERR(p) ((long)(p))
#define ERR_PTR(e) ((void *)(long)(e))
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
struct fwnode_handle { int dummy; };
struct device { void *drvdata; struct fwnode_handle *fwnode; };
struct i2c_adapter { unsigned long func; };
struct i2c_client { struct device dev; struct i2c_adapter *adapter; unsigned short addr; };
#define I2C_FUNC_I2C 0x1
#define I2C_FUNC_SMBUS_READ_I2C_BLOCK 0x04000000
static inline int i2c_check_functionality(struct i2c_adapter *a, unsigned long f) { return (a->func & f) == f; }
int i2c_smbus_read_i2c_block_data(const struct i2c_client *c, u8 cmd, u8 len, u8 *vals);
int i2c_master_send(const struct i2c_client *c, const char *buf, int count);
static inline void i2c_set_clientdata(struct i2c_client *c, void *d) { c->dev.drvdata = d; }
static inline void *i2c_get_clientdata(const struct i2c_client *c) { return c->dev.drvdata; }
static inline void *dev_get_drvdata(const struct device *d) { return d->drvdata; }
static inline struct fwnode_handle *dev_fwnode(struct device *d) { return d->fwnode; }
struct gpio_desc { int id; };
enum gpiod_flags { GPIOD_ASIS = 0 };
struct gpio_desc *devm_gpiod_get(struct device *dev, const char *con, enum gpiod_flags f);
int gpiod_get_direction(struct gpio_desc *d);
int gpiod_get_value_cansleep(const struct gpio_desc *d);
int gpiod_direction_output(struct gpio_desc *d, int v);
int gpiod_set_value_cansleep(struct gpio_desc *d, int v);
static inline void *devm_kzalloc(struct device *d, size_t n, int f) { return calloc(1, n); }
struct mutex { int locked; };
void emu_mutex_lock(struct mutex *m);
void emu_mutex_unlock(struct mutex *m);
#define mutex_init(m) ((m)->locked = 0)
#define mutex_lock(m) emu_mutex_lock(m)
#define mutex_unlock(m) emu_mutex_unlock(m)
extern unsigned long jiffies;		/* 1 jiffy = 1 ms in the emulation */
#define msecs_to_jiffies(m) ((unsigned long)(m))
#define jiffies_to_msecs(j) ((unsigned int)(j))
#define time_before(a, b) ((long)((a) - (b)) < 0)
void msleep(unsigned int ms);
void emu_log(const char *lvl, const char *fmt, ...);
#define dev_info(d, ...) ((void)(d), emu_log("info", __VA_ARGS__))
#define dev_warn(d, ...) ((void)(d), emu_log("warn", __VA_ARGS__))
#define dev_err(d, ...) ((void)(d), emu_log("err", __VA_ARGS__))
#define dev_dbg(d, ...) ((void)(d), emu_log("dbg", __VA_ARGS__))
static inline int dev_err_probe(struct device *d, int e, const char *f, ...) { return e; }
static inline int scnprintf(char *b, size_t n, const char *f, ...)
{ va_list a; int r; if (!n) return 0; va_start(a, f); r = vsnprintf(b, n, f, a); va_end(a); return r < 0 ? 0 : ((size_t)r >= n ? (int)n - 1 : r); }
static inline int sysfs_emit(char *b, const char *f, ...)
{ va_list a; int r; va_start(a, f); r = vsnprintf(b, 4096, f, a); va_end(a); return r; }
struct attribute { const char *name; };
struct device_attribute { struct attribute attr; ssize_t (*show)(struct device *, struct device_attribute *, char *); };
#define DEVICE_ATTR_RO(n) struct device_attribute dev_attr_##n = { { #n }, n##_show }
#define DEVICE_ATTR_ADMIN_RO(n) struct device_attribute dev_attr_##n = { { #n }, n##_show }
#define ATTRIBUTE_GROUPS(n) static void *n##_groups[] = { n##_attrs }
enum typec_orientation { TYPEC_ORIENTATION_NONE, TYPEC_ORIENTATION_NORMAL, TYPEC_ORIENTATION_REVERSE };
enum { TYPEC_STATE_SAFE, TYPEC_STATE_USB, TYPEC_STATE_MODAL };
enum { TYPEC_DP_STATE_A = TYPEC_STATE_MODAL, TYPEC_DP_STATE_B, TYPEC_DP_STATE_C, TYPEC_DP_STATE_D, TYPEC_DP_STATE_E, TYPEC_DP_STATE_F };
#define USB_TYPEC_DP_SID 0xff01
struct typec_altmode { u16 svid; };
struct typec_mux_state { struct typec_altmode *alt; unsigned long mode; void *data; };
struct typec_switch_dev { void *drvdata; };
struct typec_mux_dev { void *drvdata; };
typedef int (*typec_switch_set_fn_t)(struct typec_switch_dev *, enum typec_orientation);
typedef int (*typec_mux_set_fn_t)(struct typec_mux_dev *, struct typec_mux_state *);
struct typec_switch_desc { struct fwnode_handle *fwnode; typec_switch_set_fn_t set; const char *name; void *drvdata; };
struct typec_mux_desc { struct fwnode_handle *fwnode; typec_mux_set_fn_t set; const char *name; void *drvdata; };
struct typec_switch_dev *typec_switch_register(struct device *p, const struct typec_switch_desc *d);
struct typec_mux_dev *typec_mux_register(struct device *p, const struct typec_mux_desc *d);
static inline void typec_switch_unregister(struct typec_switch_dev *s) { }
static inline void typec_mux_unregister(struct typec_mux_dev *m) { }
static inline void *typec_switch_get_drvdata(struct typec_switch_dev *s) { return s->drvdata; }
static inline void *typec_mux_get_drvdata(struct typec_mux_dev *m) { return m->drvdata; }
struct of_device_id { char compatible[128]; };
struct device_driver { const char *name; const struct of_device_id *of_match_table; void *dev_groups; int suppress_bind_attrs; };
struct i2c_driver { struct device_driver driver; int (*probe)(struct i2c_client *); void (*remove)(struct i2c_client *); };
#define MODULE_DEVICE_TABLE(a, b)
#define MODULE_DESCRIPTION(x)
#define MODULE_LICENSE(x)
#define module_i2c_driver(d) void *emu_drv_ref = &d;
