struct Cik { Sonuc s; double x=0,yon=0,enSps=0,donmeT=0; };
// senaryo: joy(t,f,d) kol; ilk: t=1 sn'de verilen tek komut
inline Cik kos(const Govde& g,int mikro,std::function<bool(double,float&,float&)> joy,const Command* ilk,double T,double T0,double T1,double V,unsigned tohum=1,double itme=0,double itT=0){
  for(int i=0;i<A_COUNT;i++)P[i]=FIELDS[i].def; P[A_TRNSPEED]=510; P[A_TRNACCEL]=350; P[A_OFFSET]=0; MIKROAYAR
  motorSps[0]=motorSps[1]=motorPos[0]=motorPos[1]=0; SAAT=0; state=ST_BALANCING; testUntil=uprightSince=0; mpuMiss=mpuSame=0; angleInit=false; accAngle=0; gyroAgree=0; resetMotion(); limitSince=0;
  const double r=.0325,PIv=M_PI,mm=2*PIv*r/200,dt=5e-5; std::mt19937 rng(tohum); std::normal_distribution<double> N(0,1); double x=0,xd=0,th=.6*PIv/180,thd=0,phi0=-th,thdd=0,xdd=0,vO=0,rF=0,aF[2]={0,9.81}; double ac[2]={0,0}; double tq[8]={0},rq[8]={0};int qi=0; Cik c; Sonuc&s=c.s; double tV=-1,ti=0;int tn=0; const double M=g.m+2*g.mw+2*g.Iw/r/r,mL=g.m*g.L; int nC=100;
  for(int i=0;i<int(T/dt);i++){ double t=i*dt;
    for(int k=0;k<2;k++){ ac[k]+=fabs((double)motorSps[k])*dt; if(ac[k]>=1){ac[k]-=1;motorPos[k]+=motorSps[k]>0?1:-1;} c.enSps=std::max(c.enSps,fabs((double)motorSps[k])/mikro); }
    double sps=(motorSps[0]+motorSps[1])*.5/mikro, pos=(motorPos[0]+motorPos[1])*.5/mikro; double e=phi0+pos*2*PIv/200-(x/r-th),reld=xd/r-thd,wr=fabs(sps)*2*PIv/200; double K=2*g.Tmot/(1+pow(wr/31.4,2)*g.dus);
    double tau=K*sin(50*e)+g.son*(sps*2*PIv/200-reld)-.006*tanh(reld*3); s.kayma=std::max(s.kayma,fabs(e)/(2*PIv/200));
    double bl=BLOK>0&&th>BLOK*PIv/180?std::max(0.,30*(th-BLOK*PIv/180)+.15*thd):0,ct=cos(th),st=sin(th),a11=M,a12=mL*ct,a22=g.Jaks,b1=tau/r+mL*st*thd*thd-.15*xd-.4*bl/.10*tanh(xd*50)-M*9.81*sin(g.yokus*PIv/180),b2=mL*9.81*st-tau-bl,det=a11*a22-a12*a12; xdd=(b1*a22-a12*b2)/det; thdd=(a11*b2-a12*b1)/det; if(itme&&t>=itT&&t<itT+.05)thdd+=itme;
    xd+=xdd*dt;thd+=thdd*dt;x+=xd*dt;th+=thd*dt; double ff=xdd*ct+g.h*thdd-9.81*st,fu=xdd*st-g.h*thd*thd+9.81*ct,k=dt*2*PIv*44; rF+=(thd*180/PIv-rF)*k;aF[0]+=(ff-aF[0])*k;aF[1]+=(fu-aF[1])*k;
    if(i%nC==0){ SAAT=(uint32_t)(t*1000)+1; double o=g.off*PIv/180; tq[qi&7]=atan2(-aF[0]+.03*N(rng),aF[1]+.03*N(rng))+o; rq[qi&7]=rF+.05+.06*N(rng); int q=(qi-std::min(qi,g.gecik))&7;qi++; acc[0]=-sin(tq[q]);acc[1]=0;acc[2]=cos(tq[q]);gyro[1]=rq[q];
      if(joy&&i%(nC*8)==0){float f=0,d=0; if(joy(t,f,d))applyCommand({C_JOY,-1,f,d}); } if(ilk&&i==20000)applyCommand(*ilk);
      updateTilt(.005f); balanceStep(.005f); if(state!=ST_BALANCING){s.dustu=true;s.tDus=t;s.neden=NOT;return c;} if(t>1){ti+=xdd*xdd;tn++;} if(turning)c.donmeT=t; }
    if(fabs(th)*57.3>40){s.dustu=true;s.tDus=t;s.neden="devrildi";return c;} double v=xd/mm; vO+=(v-vO)*dt/.08; if(t>1){s.vTepe=std::max(s.vTepe,fabs(vO));s.egimTepe=std::max(s.egimTepe,fabs(th)*57.3);} if(t>=T0&&t<T1&&V){double q=vO*sgn(V);s.geri=std::min(s.geri,q);if(tV<0&&q>=.9*fabs(V))tV=t-T0;s.asim=std::max(s.asim,q-fabs(V));} if(t>=T1&&fabs(vO)>60)s.durT=t-T1; }
  s.tVar=tV;s.titr=sqrt(ti/std::max(1,tn));c.x=x;c.yon=(motorPos[0]-motorPos[1])*.5/mikro*mm/(.165/2)*180/PIv;return c; }
