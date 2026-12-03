import os,sys,termios,time,select,glob
fd=os.open(glob.glob('/dev/cu.usbmodem*')[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def rd(t,until=None):
    out=b''; end=time.time()+t
    while time.time()<end:
        if select.select([fd],[],[],0.1)[0]:
            d=os.read(fd,65536); out+=d
            if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
            if until and until in out: break
    return out
os.write(fd,b'\n'); o=rd(2)
if b'login:' in o:
    os.write(fd,b'root\n'); rd(3,b'assword')
    os.write(fd,b'rp4pro\n'); rd(4,b'#')
os.write(fd,(sys.argv[1]+'\n').encode())
sys.stdout.write(rd(float(sys.argv[2]) if len(sys.argv)>2 else 5).decode('utf-8','replace'))
