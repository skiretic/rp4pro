#!/usr/bin/python3 -I
"""rp4-rumble.py [ms] [magnitude 0-65535] [repeat]: play an FF_RUMBLE effect on the
"regulator-haptic" input device (MT6359 VIBR LDO, image 18m+).  Defaults: 300 ms, 0xc000, 1.
Same effect path as fftest / SDL / RetroArch rumble.  Stops and erases the effect on exit."""
import sys, time
import evdev
from evdev import ecodes as e, ff

ms = int(sys.argv[1]) if len(sys.argv) > 1 else 300
mag = int(sys.argv[2], 0) if len(sys.argv) > 2 else 0xc000
rep = int(sys.argv[3]) if len(sys.argv) > 3 else 1
dev = next((evdev.InputDevice(p) for p in evdev.list_devices()
            if evdev.InputDevice(p).name == "regulator-haptic"), None)
if dev is None:
    sys.exit("no regulator-haptic input device (modprobe regulator-haptic?)")
print("%s %s ff=%s" % (dev.path, dev.name, dev.capabilities().get(e.EV_FF)))
effect = ff.Effect(e.FF_RUMBLE, -1, 0, ff.Trigger(0, 0), ff.Replay(ms, 0),
                   ff.EffectType(ff_rumble_effect=ff.Rumble(strong_magnitude=mag, weak_magnitude=mag)))
eid = dev.upload_effect(effect)
try:
    dev.write(e.EV_FF, eid, rep)
    time.sleep(rep * ms / 1000.0 + 0.2)
finally:
    dev.write(e.EV_FF, eid, 0)
    dev.erase_effect(eid)
print("done: %d ms x%d at %#x" % (ms, rep, mag))
