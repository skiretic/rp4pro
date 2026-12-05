/* ut31.c = ut.c (the 28e test, unchanged) with the image-31 bound: invariant "within 200 mV", T2 at 250 mV under */
#include "stub.h"
#include "extracted.c"
static void eem_fail_dom(struct device *dev, int d, const char *fmt, ...)
{ va_list ap; va_start(ap, fmt); vsnprintf(E.d[d].why, sizeof(E.d[d].why), fmt, ap); va_end(ap); E.d[d].ok=false; fails++; printf("  FALLBACK %s: %s\n", eem_cfg[d].name, E.d[d].why); }
/* fy_26g26g {MHz, steps} copied from the driver by the Makefile step */
#include "fy.h"
static void setup(void){ memset(&E,0,sizeof(E)); for(int d=0;d<4;d++)for(int i=0;i<16;i++){E.d[d].mhz[i]=fy[d*16+i][0];E.d[d].nom[i]=fy[d*16+i][1];E.d[d].eff[i]=fy[d*16+i][1];} for(int d=0;d<4;d++)eem_segments(d);}
/* fake INIT02: per segment v_hi/v_lo given in EEM units; fill raw like eem_init02_det */
static void fake(int d, const u8 hi[3], const u8 lo[3], int guard){
 struct eem_dom *dm=&E.d[d]; const struct eem_det_cfg *c=&eem_cfg[d];
 for(int s=c->nsegs-1;s>=0;s--){ struct eem_seg_res *r=&dm->seg[s]; if(!r->used)continue;
  u32 vh=hi[s], vl=lo[s]; if(vh<vl)vh=vl; dm->raw[r->str]=vh; dm->raw[r->end]=vl;
  for(int i=r->str+1;i<r->end;i++) dm->raw[i]=eem_interp(dm->pct[r->str],dm->pct[r->end],vh,vl,dm->pct[i]); }
 if(c->copy14) dm->raw[15]=dm->raw[14];
 dm->ok=true; dm->guard=guard; eem_clamp(NULL,d);
}
static void dump(int d){ struct eem_dom *dm=&E.d[d];
 for(int s=0;s<3;s++) if(dm->seg[s].used) printf("  %s seg%d OPP%u..%u pct %u..%u\n",eem_cfg[d].name,s,dm->seg[s].str,dm->seg[s].end,dm->pct[dm->seg[s].str],dm->pct[dm->seg[s].end]);
 for(int i=0;i<16;i++) printf("  %s OPP%02d %4u MHz nom %4u raw 0x%02x (%u) eff %4u mV\n",eem_cfg[d].name,i,dm->mhz[i],dm->nom[i]*625/100,dm->raw[i],dm->raw[i]?(dm->raw[i]+64)*625/100:0,dm->eff[i]*625/100);}
static int check_invariants(int d){ struct eem_dom *dm=&E.d[d]; for(int i=0;i<16;i++){ if(dm->eff[i]>dm->nom[i]) return 1; if(dm->eff[i]<96) return 2; if(dm->eff[i]+32<dm->nom[i]) return 3; if(i&&dm->eff[i]>dm->eff[i-1]) return 4;} return 0;}
int main(void){
 int bad=0;
 /* T1: plausible values (nominal minus ~30-60 mV) on every domain */
 setup();
 u8 hiLL[3]={0x5a,0x48,0}, loLL[3]={0x4b,0x22,0};      /* seg0 2000..1625, seg1 1525..500 */
 u8 hiL[3]={0,0x63,0x4a}, loL[3]={0,0x50,0x1c};
 u8 hiB[3]={0,0x63,0x4c}, loB[3]={0,0x52,0x1c};
 u8 hiC[3]={0x5a,0x55,0x48}, loC[3]={0x57,0x4d,0x22};
 fake(0,hiLL,loLL,3); fake(1,hiL,loL,3); fake(2,hiB,loB,3); fake(3,hiC,loC,3);
 for(int d=0;d<4;d++){ dump(d); int r=check_invariants(d); printf("T1 %s invariants %s ok=%d\n",eem_cfg[d].name, r?"FAIL":"pass", E.d[d].ok); bad|=r|!E.d[d].ok; }
 /* T2 (must fall back): B 300 mV under nominal at the top OPP (raw 0x38; image 31: 200 mV nonsense bound) */
 setup(); u8 hiB2[3]={0,0x38,0x30}, loB2[3]={0,0x30,0x1c}; fake(2,hiB2,loB2,3);
 printf("T2 B ok=%d (expect 0), eff==nom: %d\n",E.d[2].ok, !memcmp(E.d[2].eff,E.d[2].nom,sizeof(E.d[2].nom)));
 bad |= E.d[2].ok || memcmp(E.d[2].eff,E.d[2].nom,sizeof(E.d[2].nom));
 /* T2b (image 31): B ~156 mV under nominal at the top OPP (raw 0x4c + guard) no longer falls back */
 setup(); u8 hiB3[3]={0,0x4c,0x3a}, loB3[3]={0,0x44,0x1c}; fake(2,hiB3,loB3,3);
 printf("T2b B ok=%d (expect 1), invariants %d\n",E.d[2].ok, check_invariants(2)); bad |= !E.d[2].ok || check_invariants(2);
 /* T3: raw above nominal -> eff = nominal (never above) */
 setup(); u8 hiH[3]={0xa0,0x90,0}, loH[3]={0x90,0x80,0}; fake(0,hiH,loH,8);
 printf("T3 LL ok=%d eff==nom %d\n",E.d[0].ok,!memcmp(E.d[0].eff,E.d[0].nom,32)); bad|=!E.d[0].ok||memcmp(E.d[0].eff,E.d[0].nom,32);
 /* T4: cold guard +8 raises eff by 5 steps where not capped */
 setup(); fake(0,hiLL,loLL,8); u16 e8[16]; memcpy(e8,E.d[0].eff,32); setup(); fake(0,hiLL,loLL,3);
 int up=0; for(int i=0;i<16;i++){ if(e8[i]<E.d[0].eff[i]) bad|=8; up+= e8[i]-E.d[0].eff[i]; } printf("T4 cold-warm total +%d steps\n",up);
 printf(bad? "UT FAIL %d\n":"UT PASS\n", bad); return bad!=0;
}
