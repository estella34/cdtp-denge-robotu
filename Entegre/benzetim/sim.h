// Robotun fizigi + robottaki kontrolun aynisi. Birim: SI; kontrol tam adim biriminde.
#pragma once
#include <cmath>
#include <cstdio>
#include <algorithm>
#include <random>
#include <vector>
#include <functional>
struct Govde { double m=1.3, L=.050, Jaks=.0072, mw=.08, Iw=6e-5, Tmot=.13, ks=.12, h=.06, off=0, son=.03, dus=.35, yokus=0; int gecik=0; };  // Jaks: aks etrafinda govde ataleti
struct Ayar {
  double kp=500,kd=80,kv=6,kx=4,maxV=1000,maxA=2500,lean=6,dv=600,da=600,alpha=.996,comp=0; int mikro=1;
  // yeni
  bool ff=false; double jerk=0, kvTut=0, kxTut=0, yumV=0, yumK=0; double cmdTau=0; double esik=0; double rateLp=0;
};
struct Sonuc { bool dustu=false; double tDus=0; double vTepe=0, asim=0, tVar=0, geri=0, titr=0, egimTepe=0, kayma=0, sonHiz=0; const char* neden=""; double durT=0; double adimSn=0; };
struct Iz { double t,cmd,vref,sp,v,th,est,acc; };
inline double sgn(double x){return x>0?1:x<0?-1:0;}
template<class T> T kis(T x,T a,T b){return std::min(std::max(x,a),b);}
// joy(t) -> -1..1
inline Sonuc sim(const Govde& g,const Ayar& P,std::function<double(double)> joy,double T,double hedefT0,double hedefT1,double hedefV,unsigned tohum=1,std::vector<Iz>* iz=nullptr,double itme=0,double itT=0){
  const double r=.0325, PI=M_PI, mm=2*PI*r/200, dt=5e-5; std::mt19937 rng(tohum); std::normal_distribution<double> N(0,1);
  double x=0,xd=0,th=.6*PI/180,thd=0, phiC=th*0, phi0; // phi_rel = x/r - th
  phi0=x/r-th; double cmdAng=phi0; // komut acisi (rotor)
  long mikPos=0; double stepAcc=0; double sps=0;
  double angle=th*180/PI, rate=0, speed=0, accLp=0, accOut=0, velRef=0,posRef=0,posGoal=0,aRef=0,cmdF=0; bool joyAct=false; double limT=0;
  double rF=0,aF[2]={0,9.81}; double gyBias=.05; int nCtl=int(.005/dt+.5); Sonuc s; const double M=g.m+2*g.mw+2*g.Iw/r/r, mL=g.m*g.L;
  double vOrt=0; double tVar=-1; double titT=0; int titN=0; double thdd=0,xdd=0; double sonJoy=0; double rateF=0; double hEsk=0; long adimS=0; double tq[8]={0},rq[8]={0}; int qi=0;
  int n=int(T/dt);
  for(int i=0;i<n;i++){ double t=i*dt;
    // ---- motor (adim adim)
    double hiz=sps*P.mikro; if(P.esik>0){ stepAcc+=hiz*dt; if(stepAcc>=P.esik){stepAcc-=1;mikPos++;adimS++;} else if(stepAcc<=-P.esik){stepAcc+=1;mikPos--;adimS++;} } else if(hiz!=0){ stepAcc+=fabs(hiz)*dt; if(stepAcc>=1){stepAcc-=1; mikPos+=hiz>0?1:-1;adimS++;} }
    cmdAng=phi0+mikPos*(2*PI/200/P.mikro);
    double rel=x/r-th, reld=xd/r-thd; double e=cmdAng-rel;
    double K=2*g.Tmot*(P.mikro>1?1.0:1.0); double wr=fabs(sps)*2*PI/200; K*=1/(1+pow(wr/31.4,2)*g.dus);   // hizla azalan tork
    double tau=K*sin(50*e)+g.son*((sps*2*PI/200)-reld) - .006*tanh(reld*3);
    // kayma (adim kacirma)
    double sl=fabs(e)/(2*PI/200); if(sl>s.kayma)s.kayma=sl;
    // ---- govde
    double ct=cos(th),st=sin(th); double a11=M,a12=mL*ct,a22=g.Jaks; double b1=tau/r+mL*st*thd*thd-.15*xd-M*9.81*sin(g.yokus*PI/180), b2=mL*9.81*st-tau;
    double det=a11*a22-a12*a12; xdd=(b1*a22-a12*b2)/det; thdd=(a11*b2-a12*b1)/det;
    if(itme && t>=itT && t<itT+.05) thdd+=itme;
    xd+=xdd*dt; thd+=thdd*dt; x+=xd*dt; th+=thd*dt;
    // ---- sensor, 44 Hz suzgec
    double ff=xdd*ct+g.h*thdd-9.81*st, fu=xdd*st-g.h*thd*thd+9.81*ct; double k=dt*2*PI*44; rF+=(thd*180/PI-rF)*k; aF[0]+=(ff-aF[0])*k; aF[1]+=(fu-aF[1])*k;
    if(i%nCtl==0){ const double d=.005;
      double acc=atan2(-aF[0]+.03*N(rng),aF[1]+.03*N(rng))*180/PI+g.off; rate=rF+gyBias+.06*N(rng); tq[qi&7]=acc; rq[qi&7]=rate; acc=tq[(qi-std::min(qi,g.gecik))&7]; rate=rq[(qi-std::min(qi,g.gecik))&7]; qi++;
      double accT=acc+P.comp*atan2(accLp,9.81)*180/PI; angle=P.alpha*(angle+rate*d)+(1-P.alpha)*accT; double tilt=angle; 
      rateF=P.rateLp>0?rateF+(rate-rateF)*d/(P.rateLp+d):rate;
      // --- komut (eldiven 25 Hz)
      if(i%(nCtl*8)==0) sonJoy=joy(t);
      double f=sonJoy; if(P.cmdTau>0){cmdF+=(f-cmdF)*d/(P.cmdTau+d); if(fabs(f)<.02&&fabs(cmdF)<.03)cmdF=0; f=cmdF;}
      double aMax=P.da,vMax=P.dv; double aOnce=velRef;
      if(!P.ff){ // --- ESKI
        if(fabs(f)>=.02){joyAct=true; double w=f*vMax; velRef+=kis(w-velRef,-aMax*d,aMax*d); posRef+=velRef*d; posGoal=posRef;}
        else { if(joyAct){joyAct=false; posGoal=posRef+velRef*fabs(velRef)/(2*aMax);} double rem=posGoal-posRef;
          if(fabs(rem)<1&&fabs(velRef)<=std::max(10.,2*aMax*d)){posRef=posGoal;velRef=0;} else {double w=sgn(rem)*std::min(vMax,sqrt(2*aMax*fabs(rem))); velRef+=kis(w-velRef,-aMax*d,aMax*d); posRef+=velRef*d;} }
        double LL=P.kp*P.lean; double hold=kis(P.kv*(speed-velRef)+P.kx*(mikPos/(double)P.mikro-posRef),-LL,LL);
        double want=kis(P.kp*tilt+P.kd*rateF+hold,-P.maxA,P.maxA); double b=speed; speed=kis(speed+want*d,-P.maxV,P.maxV); accOut=(speed-b)/d;
      } else { // --- YENI: yumusak hiz profili (ivme ve sarsinti sinirli) + gereken egim onceden hesaplanir
        double w=f*vMax; double fark=w-velRef; double aIst=sgn(fark)*std::min(aMax,sqrt(2*P.jerk*fabs(fark))*.9); if(fabs(fark)<2&&fabs(aRef)<P.jerk*d*3){aRef=0;velRef=w;} else {aRef+=kis(aIst-aRef,-P.jerk*d,P.jerk*d); velRef+=aRef*d;}
        posRef+=velRef*d; double ph=mikPos/(double)P.mikro-posRef; const double pL=250; if(ph>pL)posRef+=ph-pL; if(ph<-pL)posRef+=ph+pL;
        double thRef=atan(aRef*mm/9.81)*180/PI; double hff=aRef-P.kp*thRef;
        double LL=P.kp*P.lean; double hold=kis(hff+P.kv*(speed-velRef)+P.kx*kis(ph,-pL,pL),-LL,LL);
        double as=fabs(speed)-P.yumV; if(P.yumK>0&&as>0) hold+=sgn(speed)*P.yumK*as;       // hiz sinirina yaklasinca geri yaslan
        double want=kis(P.kp*tilt+P.kd*rateF+hold,-P.maxA,P.maxA); double b=speed; speed=kis(speed+want*d,-P.maxV,P.maxV); accOut=(speed-b)/d;
      }
      accLp+=(accOut*mm-accLp)*d/(.0045+d); sps=speed; limT=fabs(speed)>=.98*P.maxV?limT+d:0;
      if(iz&&i%(nCtl*4)==0) iz->push_back({t,sonJoy,velRef,speed,xd/mm,th*180/PI,angle,accOut});
      if(limT>.7){s.dustu=true;s.tDus=t;s.neden="azami hiz";return s;}
      double hE=thd; if(t>1){titT+=(xdd-0)*(xdd-0);titN++;}
    }
    if(fabs(th)*180/PI>35){s.dustu=true;s.tDus=t;s.neden=s.kayma>2.2?"adim kacti":"devrildi";return s;}
    double v=xd/mm; vOrt+=(v-vOrt)*dt/.08; if(t>1){s.egimTepe=std::max(s.egimTepe,fabs(th)*180/PI);s.vTepe=std::max(s.vTepe,fabs(vOrt));}
    if(t>=hedefT0&&t<hedefT1){ double q=vOrt*sgn(hedefV); s.geri=std::min(s.geri,q); if(tVar<0&&q>=.9*fabs(hedefV))tVar=t-hedefT0; s.asim=std::max(s.asim,q-fabs(hedefV)); }
    if(t>=hedefT1){ if(fabs(vOrt)>60) s.durT=t-hedefT1; }
  }
  s.tVar=tVar; s.titr=sqrt(titT/std::max(1,titN)); s.sonHiz=vOrt; s.adimSn=adimS/T; return s;
}
