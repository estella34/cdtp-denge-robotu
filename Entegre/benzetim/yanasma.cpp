// Yanasma denemesi: robotun gercek kontrol kodu + duzlemde yer/yon + iki IR alici + istasyon duvari.
// python3 gercek.py ../DengeKontrol_CDTP/DengeKontrol_CDTP.ino <eski .ino> ; clang++ -O2 -std=c++20 yanasma.cpp -o yanasma && ./yanasma [iz]
#define main gercek_main
#include "gercek.cpp"
#undef main
#include <cstring>
#include <map>
#include <string>
using namespace yeni;
double DK=2000,DC=60,MIK=0,hb=.03,HB2=.03; // hb: temas yuksekligi (aksa gore, m)   // karton: yumusak ve soner; ikinci tur sert duvar
struct Olay { double mesafe, bearing, kafa, gen[2], menzil, parazit; double alici[2]={-40,0}; bool acik=true; double oran=1, kopma=0; }; // kopma: alicinin gordugu halde sustugu surenin payi, 0,2 sn'lik parcalarla
double BAS=5; // yanasma emrinin verildigi an (sn)
struct Netice { std::string son; bool degdi=false, dustu=false; double yanal=0, aci=0, T=0; };
// istasyon: yuzu x=0 duzlemi, robot x<0 tarafinda, yuzun ortasi (0,0). kafa: robotun x ekseninden sapmasi (sag +, y sag)
Netice kos(const Govde& g,const Olay& o,unsigned tohum,bool iz=false){
  for(int i=0;i<A_COUNT;i++)P[i]=FIELDS[i].def; P[A_TRNSPEED]=510; P[A_TRNACCEL]=350; P[A_OFFSET]=0; P[A_MIKRO]=1;
  motorSps[0]=motorSps[1]=motorPos[0]=motorPos[1]=0; SAAT=0; state=ST_BALANCING; testUntil=uprightSince=0; mpuMiss=mpuSame=0; angleInit=false; accAngle=0; gyroAgree=0; yanas.iptal(); resetMotion(); limitSince=0; NOT="";
  irState[0]=irState[1]=irState[2]=false; bool sus[2]={false,false};
  const double r=.0325,D=M_PI/180,mm=2*M_PI*r/200,dt=5e-5,on=.13; // on: akstan bakirin ucuna
  std::mt19937 rng(tohum); std::normal_distribution<double> N(0,1); std::uniform_real_distribution<double> U(0,1);
  double b=o.bearing*D, X=-(o.mesafe+on)*cos(b), Y=(o.mesafe+on)*sin(b), kafa=(o.kafa-o.bearing)*D;
  double x=0,xd=0,th=.6*D,thd=0,phi0=-th,rF=0,aF[2]={0,9.81},ac[2]={0,0},tq[8]={0},rq[8]={0},yon0=kafa,xEsk=0; int qi=0; Netice c; const double M=g.m+2*g.mw+2*g.Iw/r/r,mL=g.m*g.L; int nC=100; double bitT=-1; const char* sonYazi="";
  for(int i=0;i<int(80/dt);i++){ double t=i*dt;
    for(int k=0;k<2;k++){ ac[k]+=fabs((double)motorSps[k])*dt; if(ac[k]>=1){ac[k]-=1;motorPos[k]+=motorSps[k]>0?1:-1;} }
    double sps=(motorSps[0]+motorSps[1])*.5,pos=(motorPos[0]+motorPos[1])*.5; double e=phi0+pos*2*M_PI/200-(x/r-th),reld=xd/r-thd,wr=fabs(sps)*2*M_PI/200; double K=2*g.Tmot/(1+pow(wr/31.4,2)*g.dus);
    double tau=K*sin(50*e)+g.son*(sps*2*M_PI/200-reld)-.006*tanh(reld*3);
    kafa=yon0+BASE_TURN_DIR*(motorPos[0]-motorPos[1])*.5*mm/.0825;
    X+=(x-xEsk)*cos(kafa); Y+=(x-xEsk)*sin(kafa); xEsk=x;
    // duvar: bakirin on yuzunun iki kosesinden ileride olani
    double uc=X+on*cos(kafa)+.04*fabs(sin(kafa))+hb*sin(th)*cos(kafa), F=0; if(uc>0){F=std::max(0.,uc*DK+xd*cos(kafa)*DC); if(!c.degdi){c.degdi=true;}} if(MIK&&uc>-.006)F-=uc>0?MIK:MIK*pow(1+uc/.006,2);
    double ct=cos(th),st=sin(th),a11=M,a12=mL*ct,a22=g.Jaks,b1=tau/r+mL*st*thd*thd-.15*xd-F,b2=mL*9.81*st-tau-F*hb*ct,det=a11*a22-a12*a12,xdd=(b1*a22-a12*b2)/det,thdd=(a11*b2-a12*b1)/det;
    xd+=xdd*dt;thd+=thdd*dt;x+=xd*dt;th+=thd*dt; double ff=xdd*ct+g.h*thdd-9.81*st,fu=xdd*st-g.h*thd*thd+9.81*ct,k=dt*2*M_PI*44; rF+=(thd/D-rF)*k;aF[0]+=(ff-aF[0])*k;aF[1]+=(fu-aF[1])*k;
    if(i%nC==0){ SAAT=(uint32_t)(t*1000)+1; double of=g.off*D; tq[qi&7]=atan2(-aF[0]+.03*N(rng),aF[1]+.03*N(rng))+of; rq[qi&7]=rF+.05+.06*N(rng); int q=(qi-std::min(qi,g.gecik))&7;qi++; acc[0]=-sin(tq[q]);acc[1]=0;acc[2]=cos(tq[q]);gyro[1]=rq[q];
      if(i%(nC*10)==0) for(int k=0;k<2;k++){ // alici: istasyonun 3 isigi, robotun onundeki kart
        double ax=X+.07*cos(kafa)-(k?0:-1)*.025*sin(kafa), ay=Y+.07*sin(kafa)+(k?0:-1)*.025*cos(kafa); bool v=false;
        const double ly[3]={-.03,0,.03}, la[3]={-40*D,0,40*D};
        for(int m=0;m<3&&o.acik;m++){ double dx=-ax+.02,dy=ly[m]-ay,d=hypot(dx,dy),bak=atan2(dy,dx)-kafa-o.alici[k]*D, cik=atan2(-dy,dx)-la[m];
          double siddet=exp(-.693*pow(cik/(25*D),2))*pow(cos(std::min(fabs(bak)/D*90/o.gen[k],90.)*D),1)*pow(o.menzil*(k?o.oran:1)/std::max(d,.02),2); v|=siddet>.5; }
        if(U(rng)<o.parazit) v=!v; if(U(rng)<.25) sus[k]=U(rng)<o.kopma; if(sus[k]) v=false; irState[k?1:0]=v; }
      if(t>=BAS&&t<BAS+.005)applyCommand({C_YANAS,-1,1,0});
      updateTilt(.005f); yanasmaAdim(); if(state==ST_BALANCING)balanceStep(.005f);
      if(iz&&i%(nC*50)==0)printf("%5.2f X%6.1f Y%6.1f kafa%6.1f egim%5.1f geri%5.1f ir%d%d as%d %s\n",t,X*100,Y*100,kafa/D,th/D,yanasGiris().geride,irState[1],irState[0],yanas.asama,NOT);
      if(t>BAS+.1&&!yanas.calisiyor()&&bitT<0){bitT=t;sonYazi=NOT;} }
    if(fabs(th)/D>40){c.dustu=true;c.son="DEVRILDI";c.T=t;return c;}
    if(bitT>=0&&t>bitT+2)break; }
  c.son=sonYazi; c.yanal=Y+on*sin(kafa); c.aci=kafa/D; c.T=bitT; return c; }
int main(int n,char**a){
  auto R=robotlar(24,true);
  if(n>1){ if(n>2)MIK=atof(a[2]); Olay o{.30,20,-10,{60,60},.35,0}; auto c=kos(R[atoi(a[1])],o,1,true); printf("%s yanal %.1f cm aci %.1f\n",c.son.c_str(),c.yanal*100,c.aci); return 0; }
  struct S{const char*ad;Olay o;}; std::vector<S> L={
   {"tam karsi, 30 cm",{.30,0,0,{60,60},.35,0}}, {"hafif yan (+15), bakis -20",{.30,15,-20,{60,60},.35,0}}, {"hafif yan (-15), bakis +30",{.30,-15,30,{60,60},.35,0}},
   {"alan kenari (+40)",{.30,40,0,{60,60},.35,0}}, {"alan kenari (-40), bakis 25",{.30,-40,25,{60,60},.35,0}},
   {"dar goren IR",{.30,10,10,{40,40},.35,0}}, {"iki IR farkli ayarda",{.30,10,-15,{70,45},.35,0}}, {"IR acisi 30/5 (yamuk)",{.30,0,10,{60,60},.35,0,{-30,5}}},
   {"%3 parazit",{.30,10,10,{60,60},.35,.03}}, {"IR 15 cm goruyor",{.30,0,0,{60,60},.15,0}}, {"istasyon kapali",{.30,0,0,{60,60},.35,0,{-40,0},false}} };
  for(double h:{.01,.03,.06,.10}) for(double m:{0.,6.}) for(double sert:{0.,1.}){ hb=h;MIK=m;DK=sert?4000:2000;DC=sert?30:60; int ok=0,dus=0,bek=0,top=0;
    for(int si:{0,2,5}){ std::vector<Netice> C(R.size()); par(R.size(),[&](int j){C[j]=kos(R[j],L[si].o,j+1);}); for(auto&c:C){top++; if(c.dustu)dus++; else if(c.son.find("yerlesti")!=std::string::npos)ok++; else bek++;} }
    printf("temas aksin %2.0f cm ustunde, miknatis %.0f N, %s: yerlesti %2d dustu %2d dengede kaldi %2d / %d\n",h*100,m,sert?"sert":"karton",ok,dus,bek,top); fflush(stdout); }
  MIK=6;DK=2000;DC=60; for(double h:{.03,.06}){ hb=h; printf("--- temas aksin %.0f cm ustunde, miknatis 6 N\n",h*100); for(auto&s:L){ std::vector<Netice> C(R.size()); par(R.size(),[&](int j){C[j]=kos(R[j],s.o,j+1);}); std::map<std::string,int> k; double y=0,ac=0,T=0,ym=0;int m=0; for(auto&c:C){k[c.son]++; if(c.son.find("yerlesti")!=std::string::npos){m++;y+=fabs(c.yanal);ym=std::max(ym,fabs(c.yanal));ac+=fabs(c.aci);T+=c.T-1.5;}} m=std::max(m,1);
   printf("%-28s yana ort %.1f/en cok %.1f cm, aci %.0f, %.0f sn |",s.ad,100*y/m,100*ym,ac/m,T/m); for(auto&[a,b]:k)printf(" %dx %.30s;",b,a.c_str()); puts(""); } }
  puts("--- IR'lar uzak ve farkli goruyor (temas 6 cm, miknatis 6 N, tam karsi, bakis 10)"); hb=.06; for(double m:{.35,.5,.8,1.2}) for(double or_:{1.,.7,.5}){ Olay o{.30,0,10,{60,60},m,0,{-40,0},true,or_}; std::vector<Netice> C(R.size()); par(R.size(),[&](int j){C[j]=kos(R[j],o,j+1);}); std::map<std::string,int> k; double y=0,a=0;int n=0; for(auto&c:C){k[c.son]++; if(c.son.find("yerlesti")!=std::string::npos){n++;y+=fabs(c.yanal);a+=fabs(c.aci);}} n=std::max(n,1);
   printf("sol %3.0f cm, sag %3.0f cm: yana %.1f cm aci %.0f |",m*100,m*or_*100,100*y/n,a/n); for(auto&[q,b]:k)printf(" %dx %.45s;",b,q.c_str()); puts(""); }
  puts("--- IR'lar gorup kayboluyor (menzil 45 cm)"); for(double kp:{0.,.2,.4,.6}) for(double be:{0.,30.}){ Olay o{.30,be,10,{60,60},.45,0}; o.kopma=kp; std::vector<Netice> C(R.size()); par(R.size(),[&](int j){C[j]=kos(R[j],o,j+1);}); std::map<std::string,int> k; double y=0,a=0;int n=0; for(auto&c:C){k[c.son]++; if(c.son.find("yerlesti")!=std::string::npos){n++;y+=fabs(c.yanal);a+=fabs(c.aci);}} n=std::max(n,1);
   printf("%%%2.0f kopma, %2.0f derece yandan: yana %.1f cm aci %.0f |",kp*100,be,100*y/n,a/n); for(auto&[q,b]:k)printf(" %dx %.40s;",b,q.c_str()); puts(""); }
}
