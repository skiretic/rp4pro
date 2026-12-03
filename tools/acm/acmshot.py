# Usage: acmshot.py out.png  -- grim screenshot of the kiosk sway over ACM (logged-in shell assumed)
import subprocess
if b'RP4 Pro mainline console' not in subprocess.run(['ioreg','-p','IOUSB','-l','-w0'],capture_output=True).stdout:
    sys.exit('rp4pro Linux console not on USB (preloader/fastboot/off): not touching the port')
import os,sys,termios,time,select,glob,base64,re
fd=os.open(sorted(glob.glob('/dev/cu.usbmodem*'))[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def rd(t,until=None):
    out=b''; end=time.time()+t
    while time.time()<end:
        if select.select([fd],[],[],0.1)[0]:
            out+=os.read(fd,65536)
            if until and until in out: break
    return out
os.write(fd,b'\n'); rd(1)
os.write(fd,b"XDG_RUNTIME_DIR=/run/rp4-kiosk WAYLAND_DISPLAY=wayland-1 grim -s 0.5 /tmp/s.png && echo SHOT''B; base64 /tmp/s.png; echo SHOT''E\n")
o=rd(60,b'SHOTE\r\n')
m=re.search(rb'SHOTB\r?\n(.*?)SHOTE',o,re.S)
if not m: print(o[-500:]); sys.exit(1)
open(sys.argv[1],'wb').write(base64.b64decode(re.sub(rb'[^A-Za-z0-9+/=]',b'',m.group(1))))
print('ok',sys.argv[1])
