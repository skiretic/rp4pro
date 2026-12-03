import os,sys,termios,time,select,glob
import subprocess
if b'RP4 Pro mainline console' not in subprocess.run(['ioreg','-p','IOUSB','-l','-w0'],capture_output=True).stdout:
    sys.exit('rp4pro Linux console not on USB (preloader/fastboot/off): not touching the port')
fd=os.open(sorted(glob.glob('/dev/cu.usbmodem*'))[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def rd(t,until=None):
    out=b''; end=time.time()+t
    while time.time()<end:
        if select.select([fd],[],[],0.1)[0]:
            d=os.read(fd,65536); out+=d
            if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
            if until and until in out: break
    return out
os.write(fd,b'\n'); o=rd(3,b'# ')
for _ in range(3):
    if b'Password:' in o[-20:]:
        os.write(fd,b'x\n'); o=rd(6,b'login: ')
    if b'login: ' in o[-30:]:
        time.sleep(1); rd(0.5)  # agetty probes the terminal first; input typed then is lost
        os.write(fd,b'root\n'); o=rd(5,b'Password:')
        if b'Password:' not in o: o=rd(1); continue
        os.write(fd,b'rp4pro\n'); o=rd(6,b'# ')
    if o.rstrip().endswith(b'#') or b'# ' in o[-10:]: break
    os.write(fd,b'\n'); o=rd(3,b'login: ')
os.write(fd,(sys.argv[1]+'\n').encode())
sys.stdout.write(rd(float(sys.argv[2]) if len(sys.argv)>2 else 5).decode('utf-8','replace'))
