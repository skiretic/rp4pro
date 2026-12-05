import re,sys
src=open(sys.argv[1]).read()
def func(name):
    m=re.search(r'\n(static [^\n]*\b'+name+r'\([^)]*\)\n\{)', src) or re.search(r'\n(static [^\n]*\b'+name+r'\([^{]*\{)', src, re.S)
    start=m.start(1); i=src.index('{',start); depth=0
    for j in range(i,len(src)):
        if src[j]=='{': depth+=1
        elif src[j]=='}':
            depth-=1
            if depth==0: return src[start:j+1]+'\n'
a=src.index('#define EEM_NR_DVFS'); b=src.index('static void __printf(3, 4) eem_note')
out=src[a:b]
for f in ['eem_interp','eem_segments','eem_clamp']:
    out+=func(f)
print(out)
