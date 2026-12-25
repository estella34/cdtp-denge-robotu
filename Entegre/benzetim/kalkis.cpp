// Kalkis kalibrasyonunun denemesi: yerde yasliyken baslamamali, elde dik tutulunca o aciyla baslamali.
#include "../DengeKontrol_CDTP/kalkis.h"
#include "../DengeKontrol_CDTP/pil.h"
#include <cstdio>
#include <functional>
#include <random>
int main(){ int hata=0; std::mt19937 r(3); std::normal_distribution<double> N(0,1); std::uniform_real_distribution<double> U(0,1);
  struct S{const char*ad; double kayitli; std::function<double(double,double,double)> aci; bool baslar; double yeni,tol;};
  // el: titreme genligi e, frekans f. gurultu: duran sensor
  auto el=[](double t,double e,double f){return e*(sin(2*M_PI*f*t)+.6*sin(2*M_PI*2.3*f*t+1));};
  S L[]={
   {"blokta yasli, hic dokunulmuyor (kayitli 5 derece yanda)",22,[&](double t,double,double){return 27.2+.008*N(r);},false,0,0},
   {"blokta yasli, masaya vuruluyor",22,[&](double t,double,double){return 27.2+.008*N(r)+(fmod(t,3)<.3&&t>2?.8*sin(40*t):0);},false,0,0},
   {"yaslidan kaldirip dik tutma, denge ayni",22,[&](double t,double e,double f){return t<3?27.2+.008*N(r):t<4?27.2-5.2*(t-3):22+el(t,e,f);},true,22,.01},
   {"kaldirip dik tutma, denge 6 derece kaymis",22,[&](double t,double e,double f){return t<3?-48+.008*N(r):t<4?-48+64*(t-3):16+el(t,e,f);},true,16,.8},
   {"elde egik tasiniyor (12 derece)",22,[&](double t,double e,double f){return 34+el(t,e,f);},false,0,0},
   {"elde sallaniyor",22,[&](double t,double e,double f){return 22+3*sin(2*M_PI*1.1*t);},false,0,0},
   {"cok sabit el, dik",22,[&](double t,double,double){return t<2?27.2+.008*N(r):t<3?27.2-5*(t-2):22.2+.02*sin(9*t);},true,22,.01},
  };
  for(auto&s:L){ int bas=0,yan=0; double g=0; for(int k=0;k<200;k++){ Kalkis K; double e=.1+.5*U(r),f=.5+3*U(r); float yeni=0; const char*y=""; bool b=false; double T=0; for(int i=0;i<2400;i++){ double t=i*.005; if(K.adim(uint32_t(i*5)+1,s.aci(t,e,f),s.kayitli,yeni,y)){b=true;T=t;break;} } bas+=b; g+=T; if(b&&s.baslar&&fabs(yeni-s.yeni)>s.tol)yan++; }
    bool ok=s.baslar?bas==200&&!yan:bas==0; hata+=!ok; printf("%-4s %-58s basladi %3d/200, yanlis aci %d, ort %.1f sn\n",ok?"OK":"KOTU",s.ad,bas,yan,bas?g/bas:0); }
  auto sarj=[&](const char*ad,std::function<bool(double)> f,bool son,double T){ SarjAlgi A; double ilk=-1; for(int i=0;i<int(T/.005);i++){ A.adim(uint32_t(i*5)+1,f(i*.005)); if(A.sarjda&&ilk<0)ilk=i*.005; } bool ok=A.sarjda==son&&A.takili==(ilk>=0)&&(son||ilk<0||T>5); hata+=!ok; printf("%-4s sarj: %-51s son %d, ilk algi %.2f sn\n",ok?"OK":"KOTU",ad,A.sarjda,ilk); };
  sarj("kablo yok, motor gurultusu",[&](double){return U(r)<.3;},false,4);
  sarj("istasyona kondu, temas zipliyor",[&](double t){return t>1&&(t>1.4||U(r)<.6);},true,4);
  sarj("cekildi",[&](double t){return t>1&&t<4;},false,6);
  { PilTahmin p; auto say=[&](const char*ad,bool ok){ hata+=!ok; printf("%-4s pil: %s (%.1f)\n",ok?"OK":"KOTU",ad,p.yuzde); };
    auto gec=[&](double saat,bool s){ for(long i=0;i<long(saat*3600*200);i++)p.adim(.005f,s); };
    gec(.1,false); say("dolu denmeden bilinmiyor",p.yuzde==-1); p.dolu(); gec(1.25,false); say("yari surede yarisi",fabs(p.yuzde-50)<2);
    gec(.75,true); say("sarjda artar",fabs(p.yuzde-75)<3); gec(3,true); say("100'u gecmez",p.yuzde==100); gec(4,false); say("0'in altina inmez",p.yuzde==0); }
  return hata; }
