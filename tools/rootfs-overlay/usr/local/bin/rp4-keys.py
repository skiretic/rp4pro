#!/usr/bin/env python3
# Virtual keyboard via /dev/uinput for unattended tests.
# Usage: rp4-keys.py KEY[:hold_ms] ... ; "sleep:ms" waits. Keys: enter x z a s up down left right esc f1 space
import os,fcntl,struct,time,sys
K={'esc':1,'enter':28,'x':45,'z':44,'a':30,'s':31,'q':16,'w':17,'up':103,'down':108,'left':105,'right':106,'f1':59,'space':57}
UI_SET_EVBIT=0x40045564; UI_SET_KEYBIT=0x40045565; UI_DEV_CREATE=0x5501; UI_DEV_DESTROY=0x5502
fd=os.open('/dev/uinput',os.O_WRONLY|os.O_NONBLOCK)
fcntl.ioctl(fd,UI_SET_EVBIT,1)
for c in range(1,128): fcntl.ioctl(fd,UI_SET_KEYBIT,c)
name=b'rp4-test-keyboard'.ljust(80,b'\0')
os.write(fd,name+struct.pack('HHHHi',3,1,1,1,0)+b'\0'*(4*64*4))
fcntl.ioctl(fd,UI_DEV_CREATE); time.sleep(1.5)
def ev(t,c,v): os.write(fd,struct.pack('llHHi',0,0,t,c,v))
for a in sys.argv[1:]:
    k,_,ms=a.partition(':'); ms=int(ms or 120)
    if k=='sleep': time.sleep(ms/1000); continue
    ev(1,K[k],1); ev(0,0,0); time.sleep(ms/1000); ev(1,K[k],0); ev(0,0,0); time.sleep(0.25)
time.sleep(0.5); fcntl.ioctl(fd,UI_DEV_DESTROY)
