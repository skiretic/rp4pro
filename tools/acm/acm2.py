import os,sys,termios,time,select,glob
import subprocess
if b'RP4 Pro mainline console' not in subprocess.run(['ioreg','-p','IOUSB','-l','-w0'],capture_output=True).stdout:
    sys.exit('rp4pro Linux console not on USB (preloader/fastboot/off): not touching the port')
fd=os.open(sorted(glob.glob('/dev/cu.usbmodem*'))[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def rd(t):
    out=b''; end=time.time()+t
    while time.time()<end:
        r,_,_=select.select([fd],[],[],0.2)
        if r:
            d=os.read(fd,65536); out+=d
            if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
    return out
os.write(fd,b'\n'); rd(1.5)
os.write(fd,(sys.argv[1]+'\n').encode())
sys.stdout.write(rd(float(sys.argv[2]) if len(sys.argv)>2 else 4).decode('utf-8','replace'))
