#!/usr/bin/env python3
"""Live input test over the mainline USB ACM shell: streams /dev/input/event0-2 as hex,
decodes struct input_event (arm64, 24 B), prints a summary. Usage: evtest-acm.py [seconds]"""
import os,sys,termios,time,select,glob,collections,json
SEC=float(sys.argv[1]) if len(sys.argv)>1 else 45
KEY={1:'ESC',114:'VOLDOWN',115:'VOLUP',116:'POWER',158:'BACK',304:'BTN_SOUTH(A)',305:'BTN_EAST(B)',307:'BTN_NORTH(X)',308:'BTN_WEST(Y)',
     310:'BTN_TL(L1)',311:'BTN_TR(R1)',314:'BTN_SELECT',315:'BTN_START',316:'BTN_MODE(Home)',317:'BTN_THUMBL(L3)',318:'BTN_THUMBR(R3)',
     544:'DPAD_UP',545:'DPAD_DOWN',546:'DPAD_LEFT',547:'DPAD_RIGHT'}
ABS={0:'ABS_X(LX)',1:'ABS_Y(LY)',2:'ABS_Z(L2)',3:'ABS_RX(RX)',4:'ABS_RY(RY)',5:'ABS_RZ(R2)'}
fd=os.open(glob.glob('/dev/cu.usbmodem*')[0],os.O_RDWR|os.O_NOCTTY)
a=termios.tcgetattr(fd); a[0]=0;a[1]=0;a[3]=0; a[2]|=termios.CLOCAL|termios.CREAD; termios.tcsetattr(fd,termios.TCSANOW,a)
def rd(t):
    out=b''; end=time.time()+t
    while time.time()<end:
        if select.select([fd],[],[],0.1)[0]:
            d=os.read(fd,65536); out+=d
            if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
    return out
os.write(fd,b'\n'); rd(1)
cmd=("for n in 0 1 2; do (hexdump -v -e '24/1 \"%02x\" \"\\n\"' /dev/input/event$n | sed \"s/^/E$n /\") & done; "
     f"sleep {int(SEC)}; kill $(jobs -p) 2>/dev/null; killall hexdump; echo ENDTEST\n")
os.write(fd,cmd.encode())
buf=b''; keys=collections.Counter(); lo={}; hi={}; t0=time.time(); last=0
print(f"Recording {SEC:.0f} s: press every button, move both sticks fully, pull both triggers, tap Vol+/Vol-.")
try:
  while time.time()-t0<SEC+5:
      buf+=rd(0.2)
      if b'ENDTEST\r\n' in buf.split(b'echo ENDTEST',1)[-1]: break
      lines=buf.split(b'\n'); buf=lines[-1]
      for l in lines[:-1]:
          p=l.strip().split()
          if len(p)!=2 or not p[0].startswith(b'E') or len(p[1])!=48: continue
          b=bytes.fromhex(p[1].decode()); typ=int.from_bytes(b[16:18],'little'); code=int.from_bytes(b[18:20],'little'); val=int.from_bytes(b[20:24],'little',signed=True)
          if typ==1 and val==1:
              keys[KEY.get(code,f'key{code}')]+=1; print('  press',KEY.get(code,code))
          elif typ==3:
              n=ABS.get(code,f'abs{code}'); lo[n]=min(lo.get(n,val),val); hi[n]=max(hi.get(n,val),val)
              if time.time()-last>1: print('  axes',{k:(lo[k],hi[k]) for k in sorted(lo)}); last=time.time()
except KeyboardInterrupt:
    print('stopped early, saving'); os.write(fd,b'\x03killall hexdump\n')
res={'keys':dict(keys),'axes':{k:[lo[k],hi[k]] for k in sorted(lo)},'missing':[v for v in KEY.values() if v not in keys and v!='ESC']}
print(json.dumps(res,indent=1))
out=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','research','captures',time.strftime('evtest-%Y%m%d-%H%M%S.json'))
json.dump(res,open(out,'w'),indent=1); print('saved',out)
