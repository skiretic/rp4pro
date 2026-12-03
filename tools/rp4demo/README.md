# rp4demo

Small original graphical demo for the Retroid Pocket 4 Pro on the mainline busybox
initramfs: one static arm64 binary, C + libc only, draws to `/dev/fb0`, reads evdev.

- Title menu (warp starfield) -> GAMEPAD TEST or VOID DRIFTER or QUIT.
- GAMEPAD TEST: every button lights up, sticks as dots in circles with a deadzone ring
  and a motion trail, trigger bars with raw values, last-event log (axis events are
  coalesced per axis). Also shows VOL+/VOL- (mtk-kpd) and POWER (mtk-pmic-keys).
- VOID DRIFTER: twin-stick arcade. Seekers (green), bouncing darts (orange), splitters
  (magenta, split into three). Score multiplier, bombs, boost energy, particles, shake.
- Bottom-right corner on every screen: FPS, CPU work per frame (ms), CPU temp from
  `/sys/class/thermal/thermal_zone9/temp` (cpu-big0).

## Build (OrbStack "debian" VM, native aarch64)

    orb -m debian bash -c 'cd /Volumes/external2/rp4pro/tools/rp4demo && make && make shots'

Output: `/Volumes/rp4build/demo/rp4demo` (gcc -O2 -static, stripped). `make shots` writes
PPMs to `/Volumes/rp4build/demo/shots/`; `python3 -I ppm2png.py in.ppm out.png` converts
them (stdlib only). PNGs are in `shots/` here.

## Run

    rp4demo [--rotate N] [--invert-y] [--fb /dev/fb0] [--thermal PATH] [--fps 60]
    rp4demo --headless FRAMES --screen menu|pad|game [--rotate N] --out PREFIX

On start it writes `0` to `/sys/class/graphics/fbcon/cursor_blink` and sets
`KDSETMODE KD_GRAPHICS` on `/dev/tty1` (fallback `/dev/tty0`). On exit (SELECT+START,
menu QUIT, SIGINT/SIGTERM/SIGHUP, or a crash signal) it restores `KD_TEXT` and the old
cursor_blink value. Input devices are found by name in
`/sys/class/input/event*/device/name` and re-scanned every 2 s while one is missing.

## Controls

| Where | Input | Action |
|---|---|---|
| anywhere | SELECT+START | quit to shell |
| menu | D-pad up/down or left stick, A (or START) | choose |
| gamepad test | hold B for 1 s | back to menu |
| game | left stick or D-pad | move |
| game | right stick | aim + auto-fire |
| game | A | fire where the ship faces |
| game | R2 (or R1) | boost (uses the energy bar) |
| game | L2 (or L1) | bomb: shockwave clears nearby enemies (3 to start, +1 per 10000 pts) |
| game | START | pause (A resume, B menu) |
| game over | A / B | play again / menu |

## Display and rotation

The fb is portrait 750x1334, 32 bpp a8r8g8b8 (BGRA in memory). `line_length` is read from
FBIOGET_FSCREENINFO (3072 bytes = 768 px, not 750*4), and `yoffset`/channel offsets from
FBIOGET_VSCREENINFO (non-standard channel layouts get a slow generic pack path). The demo
draws into a RAM canvas, rotates it into a RAM shadow laid out like the fb, then copies
each row into the mmap'd fb (no vsync available; frames are paced by an absolute 60 Hz
`clock_nanosleep`).

`--rotate N` turns the canvas N*90 degrees clockwise onto the panel (FW=750, FH=1334):

| N | canvas | mapping canvas (x,y) -> fb | use |
|---|---|---|---|
| 0 | 750x1334 | fbx = x, fby = y | portrait (debug; layout is landscape-tuned) |
| 1 | 1334x750 | fbx = FW-1-y, fby = x | **default**: landscape, D-pad on the LEFT |
| 2 | 750x1334 | fbx = FW-1-x, fby = FH-1-y | portrait upside down |
| 3 | 1334x750 | fbx = y, fby = FH-1-x | landscape, D-pad on the RIGHT |

Why 1: with the device held landscape and the D-pad on the left, the panel's top edge is
on the user's left and the user's "up" is the panel's right edge, the same reasoning as
`fbcon=rotate:1` in research/first-boot.md. So canvas x=0 (user's left) maps to fb row 0
(panel top) and canvas y=0 (user's top) maps to fb column 749 (panel right edge). Checked
headless: `shots/menu_fb.png` shows the title along the panel's right edge, text reading
top to bottom. If the picture is upside down on the device, run with `--rotate 3`.

## Stick Y sign

`kernel/retroid-pocket-gamepad.c` reports `ABS_Y = -ly` / `ABS_RY = -ry` by default
(`invert_y=1`, mirroring the vendor driver). The demo assumes the Linux/Android
convention that this produces: stick up = negative ABS_Y. Not yet verified on the device:
check on the GAMEPAD TEST screen (the dot should go up when the stick goes up, raw Y
negative). If it is inverted, run with `--invert-y` (or load the module with
`invert_y=0`). Normalisation: sticks /1300 (clamped), triggers /1250 (R2 reaches ~1450,
L2 ~1290 raw per FINDINGS C15), radial deadzone 0.12.

## Headless test

`--headless N` needs no device: a fake 750x1334 fb with line_length 3072 is used, N frames
are simulated with scripted input fed through the real evdev event handler (game: a bot
steers, aims at the nearest enemy, boosts and drops a bomb near the end; invulnerable),
then `PREFIX_logical.ppm` (canvas) and `PREFIX_fb.ppm` (rotated fb buffer, visible 750
columns) are written.

## Credits

All code, graphics and the game are original. Font: font8x8_basic by Daniel Hepper,
public domain (https://github.com/dhepper/font8x8), from the public-domain IBM PC 8x8 set.
