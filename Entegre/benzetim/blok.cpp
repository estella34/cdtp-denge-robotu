#include "ort2.h"
#include "../DengeKontrol_CDTP/yanasma.h"
#include <cstdint>
#include <functional>
#define TL thread_local
#define PI 3.14159265f
#define DEG_TO_RAD .01745329f
#define RAD_TO_DEG 57.29578f
template<class A,class B,class C> inline float constrain(A v,B a,C b){return v<a?a:v>b?b:v;}
const uint32_t TICK_HZ=40000, JOY_TIMEOUT_MS=450; const int LOOP_MS=5;
enum Cmd : uint8_t { C_START, C_STOP, C_DRIVE, C_TURN, C_JOY, C_CANCEL, C_SET, C_ZERO, C_FIND, C_SAVE, C_LOAD, C_DEFAULTS, C_GYRO, C_MOTOR, C_DIRTEST, C_GLOVEFORGET, C_KAYNAK, C_YANAS, C_PILDOLU };
double BLOK=0;   // ondeki karton blok kac derece one egilince yere deger (0: yok)
struct Command { Cmd type; int8_t index; float value; float value2; };
#define MIKROAYAR P[A_MIKRO]=mikro;
static const bool sarjda = false; static struct { void dolu() {} } pil;   // modelde sarj ve pil yok
#include "yeni_kod.h"
#undef MIKROAYAR
#define MIKROAYAR if(mikro>1)P[A_TRNSCALE]=1;
#include "eski_kod.h"
#undef MIKROAYAR
template<class F> void par(int n,F f){ std::atomic<int> i{0}; std::vector<std::thread> T; for(int k=0;k<8;k++)T.emplace_back([&]{for(int j;(j=i++)<n;)f(j);}); for(auto&t:T)t.join(); }
template<class K> void test(const char* ad,const std::vector<Govde>&R,K k){ std::vector<decltype(k(R[0]))> S(R.size()); par(R.size(),[&](int j){S[j]=k(R[j]);}); int d=0,n=0; double v=0,a=0,x=0,xs=0,y=0,ys=0,sp=0,ti=0,du=0,gm=0; const char* ne=""; for(auto&c:S){ if(c.s.dustu){d++;ne=c.s.neden;continue;} n++; v+=c.s.tVar;a+=c.s.asim;x+=c.x;xs=std::max(xs,fabs(c.x));y+=c.yon;sp=std::max(sp,c.enSps);ti+=c.s.titr;du+=c.s.durT; }
 n=std::max(n,1); printf("%-26s dusen %2d/%zu varis %5.2fs asim %4.0f durma %.2fs en hizli teker %4.0f yer %6.1f cm yon %6.1f der titreme %.2f %s\n",ad,d,R.size(),v/n,a/n,du/n,sp,100*x/n,y/n,ti/n,d?ne:""); }
#define HEPSI(ns,ad,mk) { puts(ad); auto J=[&](auto fn){return [&,fn](const Govde&g){return fn(g);};}; \
 test(" ileri tam, dur",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=t>2&&t<6;d=0;return true;},nullptr,9,2,6,600);}); \
 test(" ileri tam, geri tam",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=t<1.5?0:t<4?1:t<7?-1:0;d=0;return true;},nullptr,9.5,4,7,-600);}); \
 test(" ileri + donus",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=t>2&&t<6;d=t>3&&t<6?.5:0;return true;},nullptr,9,2,6,600);}); \
 test(" oynak el",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=t>1.5?sin(2*M_PI*.7*t):0;d=t>1.5?.5*sin(2*M_PI*.45*t):0;return true;},nullptr,10,1.5,10,600);}); \
 test(" ileri, baglanti kopar",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=1;d=0;return t>2&&t<5;},nullptr,8,2,5,600);}); \
 test(" ileri + arkadan itme",R,[&](const Govde&g){return ns::kos(g,mk,[](double t,float&f,float&d){f=t>1.5&&t<6;d=0;return true;},nullptr,8,1.5,6,600,1,30,4.5);}); \
 { ns::Cik q; Command c{C_DRIVE,-1,50,0}; test(" 50 cm git",R,[&](const Govde&g){return ns::kos(g,mk,nullptr,&c,9,1,8,0);}); } \
 { Command c{C_TURN,-1,90,0}; test(" 90 derece don",R,[&](const Govde&g){return ns::kos(g,mk,nullptr,&c,7,1,6,0);}); } \
 test(" yerinde dur",R,[&](const Govde&g){return ns::kos(g,mk,nullptr,nullptr,8,1,6,0);}); }
int main(){ auto R=robotlar(24,true); for(double b:{0.,5.,8.,12.,16.}){ BLOK=b; printf("--- blok %s %.0f derecede yere degiyor\n",b?"":"yok,",b);
 test(" elleme, dursun",R,[&](const Govde&g){return yeni::kos(g,1,nullptr,nullptr,8,1,6,0);});
 test(" ileri tam, dur",R,[&](const Govde&g){return yeni::kos(g,1,[](double t,float&f,float&d){f=t>2&&t<6;d=0;return true;},nullptr,9,2,6,600);});
 test(" geri tam, dur",R,[&](const Govde&g){return yeni::kos(g,1,[](double t,float&f,float&d){f=t>2&&t<6?-1:0;d=0;return true;},nullptr,9,2,6,-600);});
 test(" oynak el",R,[&](const Govde&g){return yeni::kos(g,1,[](double t,float&f,float&d){f=t>1.5?sin(2*M_PI*.7*t):0;d=0;return true;},nullptr,10,1.5,10,600);}); } }
