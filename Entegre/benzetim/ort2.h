#include "sim.h"
#include <thread>
#include <atomic>
struct Puan { double dus=0,tit=0,var=0,asim=0,geri=0,kay=0,ceza=0; int n=0; int d[5]={0,0,0,0,0}; };
inline std::vector<Govde> robotlar(int n,bool zor=false){ std::mt19937 r(7); auto u=[&](double a,double b){return std::uniform_real_distribution<double>(a,b)(r);}; std::vector<Govde> v; for(int i=0;i<n;i++){ Govde g; g.m=u(.9,1.6); g.L=u(.035,.08); g.Jaks=g.m*g.L*g.L+u(.002,.005); g.son=u(.02,.07); g.Tmot=u(.08,.16); g.dus=u(.2,.8); g.off=u(-1,1); if(zor){g.h=u(.02,.1); g.yokus=u(-3,3); g.gecik=int(u(0,2.99));} v.push_back(g);} return v; }
// 5 senaryo: ileri-dur, yavas, ileri->geri, oynak el, tam hizda itme
inline Puan dene(const Ayar& p,const std::vector<Govde>& R){ Puan q; 
  for(auto&g:R) for(int k=0;k<5;k++){ Sonuc s; double V=p.dv;
    if(k==0) s=sim(g,p,[](double t){return t>2&&t<6?1.:0.;},9,2,6,V);
    if(k==1) s=sim(g,p,[](double t){return t>2&&t<6?.25:0.;},8,2,6,.25*V);
    if(k==2) s=sim(g,p,[](double t){return t>1.5&&t<4?1.:t>=4&&t<7?-1.:0.;},9.5,4,7,-V);
    if(k==3) s=sim(g,p,[](double t){return t>1.5?.5+.5*sin(2*M_PI*.6*t)*(sin(t*1.7)>0?1:-1):0.;},9,1.5,9,V);
    if(k==4) s=sim(g,p,[](double t){return t>1.5&&t<6?1.:0.;},8,1.5,6,V,1,nullptr,g.off>0?30:-30,4.5);
    q.n++; if(s.dustu){q.dus++;q.d[k]++;} if(k<2){ q.tit+=s.titr; q.var+=s.tVar<0?4:s.tVar; q.geri-=s.geri; if(k==0)q.asim+=s.asim; } q.kay+=s.kayma>1.5; }
  int N=R.size(); q.tit/=2*N;q.var/=2*N;q.geri/=2*N;q.asim/=N; q.dus*=100./q.n; q.kay*=100./q.n; return q; }
inline void yaz(const char* a,Puan q){ printf("%-34s dusme %%%4.1f [dur %d yavas %d geri %d oynak %d itme %d] titreme %.2f varis %.2fs asim %4.0f geri kacma %3.0f\n",a,q.dus,q.d[0],q.d[1],q.d[2],q.d[3],q.d[4],q.tit,q.var,q.asim,q.geri); fflush(stdout);}
