import re,sys
s=open(sys.argv[1]).read()
m=re.search(r'\n\t(?:\w+: )?pwm-fan \{(.*?)\n\t\};',s,re.S); fan=m.group(1)
ph=re.search(r'phandle = <(0x[0-9a-f]+)>',fan).group(1); print('fan',re.search(r'cooling-levels = <[^>]*>',fan).group(0))
i=s.index('thermal-zones {'); tz=s[i:]
for z in re.finditer(r'\n\t\t(?:\w+: )?([a-z0-9-]+-thermal) \{(.*?)\n\t\t\};',tz,re.S):
    name,body=z.group(1),z.group(2)
    maps=re.findall(r'cooling-device = <'+ph+r' (0x[0-9a-f]+) ',body)
    trips=re.findall(r'temperature = <(0x[0-9a-f]+)>;\s*hysteresis = <0x[0-9a-f]+>;\s*type = "(\w+)"',body)
    act=[t for t,ty in trips if ty=='active']
    if maps or act or name.startswith(('cpu-big','gpu')):
        print(name,[(int(t,16)//1000,ty) for t,ty in trips],'fan states',[int(x,16) for x in maps])
