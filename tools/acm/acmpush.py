import os,sys,termios,time,select,glob,base64,hashlib
import subprocess
if b'RP4 Pro mainline console' not in subprocess.run(['ioreg','-p','IOUSB','-l','-w0'],capture_output=True).stdout:
    sys.exit('rp4pro Linux console not on USB (preloader/fastboot/off): not touching the port')
src,dst=sys.argv[1],sys.argv[2]
data=open(src,'rb').read()
fd=os.open(sorted(glob.glob('/dev/cu.usbmodem*'))[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def drain(t):
    out=b''; end=time.time()+t
    while time.time()<end:
        if select.select([fd],[],[],0.05)[0]:
            d=os.read(fd,65536); out+=d
            if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
    return out
os.write(fd,b'\n'); drain(1)
os.write(fd,f'stty -echo; base64 -d > {dst}.tmp\n'.encode()); drain(1)
b=base64.encodebytes(data)
for i in range(0,len(b),4096):
    os.write(fd,b[i:i+4096]); drain(0.01)
os.write(fd,b'\x04'); drain(1)
os.write(fd,f'stty echo; mv {dst}.tmp {dst}; chmod +x {dst}; sha256sum {dst}\n'.encode())
print(drain(3).decode('utf-8','replace')[-200:]); print('local', hashlib.sha256(data).hexdigest())
