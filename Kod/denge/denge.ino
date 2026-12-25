// ÇDTP denge kodu (ESP32 + 2x A4988 tam adim + MPU6050/6500 ters takili)
// Seri 115200 komutlari (ayarlar kalici kaydedilir):
//   t        motor testi: once SAG motor "ileri" 1 tur, 1 sn sonra SOL motor "ileri" 1 tur
//   sag/sol  o motorun yonunu cevir          s     su anki aciyi denge noktasi yap
//   kp/ki/kd/kv/sp <sayi>  ayar degistir   a  aci akisi ac/kapa   x  dengeyi durdur/baslat   ?  ayarlar
#include <Wire.h>
#include <Preferences.h>
#include "soc/gpio_reg.h"

const int SAG_STEP = 26, SAG_DIR = 27, SOL_STEP = 32, SOL_DIR = 33;
const uint8_t MPU = 0x68;
const float DT = 0.005f;                 // 200 Hz kontrol
const int   TICK_US = 25;                // adim zamanlayicisi 40 kHz
const float MAX_HIZ = 1500, MAX_IVME = 12000;   // adim/s, adim/s^2 (tam adimda motor kacirmasin)
const float DUSME = 35, BASLA = 3;       // derece

Preferences pr;
float Kp = 45, Ki = 0, Kd = 1.2, Kv = 0.004, SP = -6;   // SP: denge acisi (kayitta dik = ~-6)
bool sagTers = false, solTers = true, akis = false, durdu = false;

float aci = 0, oran = 0, gyBias = 0, hiz = 0, hizF = 0, integ = 0;
enum { BEKLE, DENGE } durum = BEKLE;
unsigned long dikSure = 0;

// ---------- adim uretimi (zamanlayici kesmesi)
volatile int32_t perSag = 0, perSol = 0;   // kac tick'te bir adim; 0 = dur
volatile int32_t sayacSag = 0, sayacSol = 0;
volatile int32_t kalanTest = 0;            // testte atilacak adim (0 = sinirsiz)
hw_timer_t *tm;
static inline void IRAM_ATTR yaz(int pin, bool h) {
  if (pin < 32) REG_WRITE(h ? GPIO_OUT_W1TS_REG : GPIO_OUT_W1TC_REG, 1UL << pin);
  else          REG_WRITE(h ? GPIO_OUT1_W1TS_REG : GPIO_OUT1_W1TC_REG, 1UL << (pin - 32));
}
void IRAM_ATTR tick() {
  yaz(SAG_STEP, 0); yaz(SOL_STEP, 0);
  if (perSag && ++sayacSag >= perSag) { sayacSag = 0; yaz(SAG_STEP, 1); }
  if (perSol && ++sayacSol >= perSol) { sayacSol = 0; yaz(SOL_STEP, 1); }
}
void motorHiz(float sag, float sol) {     // adim/s, + = ileri
  digitalWrite(SAG_DIR, (sag >= 0) ^ sagTers); digitalWrite(SOL_DIR, (sol >= 0) ^ solTers);
  float as = fabsf(sag), al = fabsf(sol);
  perSag = as < 5 ? 0 : (int32_t)(1e6f / TICK_US / as);
  perSol = al < 5 ? 0 : (int32_t)(1e6f / TICK_US / al);
}

// ---------- MPU
void mpuYaz(uint8_t r, uint8_t v) { Wire.beginTransmission(MPU); Wire.write(r); Wire.write(v); Wire.endTransmission(); }
bool mpuOku(float &ax, float &az, float &gy) {
  Wire.beginTransmission(MPU); Wire.write(0x3B); if (Wire.endTransmission(false)) return false;
  if (Wire.requestFrom(MPU, (uint8_t)14) != 14) return false;
  int16_t v[7]; for (int i = 0; i < 7; i++) v[i] = (Wire.read() << 8) | Wire.read();
  ax = v[0] / 16384.0f; az = v[2] / 16384.0f; gy = v[5] / 131.0f; return true;
}
float ivmeAci(float ax, float az) { return atan2f(-ax, -az) * 57.2958f; }   // + = one egik (cip ters)

void kaydet() { pr.putFloat("kp", Kp); pr.putFloat("ki", Ki); pr.putFloat("kd", Kd); pr.putFloat("kv", Kv); pr.putFloat("sp", SP); pr.putBool("sagT", sagTers); pr.putBool("solT", solTers); }
void ayarYaz() { Serial.printf("kp=%.2f ki=%.2f kd=%.3f kv=%.4f sp=%.2f | sag %s, sol %s | aci=%.1f\n", Kp, Ki, Kd, Kv, SP, sagTers ? "ters" : "duz", solTers ? "ters" : "duz", aci); }

void motorTest() {
  durdu = true; durum = BEKLE; Serial.println("TEST: SAG motor ileri 1 tur...");
  motorHiz(300, 0); delay(667); motorHiz(0, 0); delay(1000);
  Serial.println("TEST: SOL motor ileri 1 tur..."); motorHiz(0, 300); delay(667); motorHiz(0, 0);
  Serial.println("TEST bitti. Hangisi ters gittiyse 'sag' ya da 'sol' yaz. Dengeyi acmak icin 'x'.");
}

void komut() {
  String k = Serial.readStringUntil('\n'); k.trim(); if (!k.length()) return;
  int b = k.indexOf(' '); String a = b < 0 ? k : k.substring(0, b); float v = b < 0 ? NAN : k.substring(b + 1).toFloat();
  if (a == "t") motorTest();
  else if (a == "sag") sagTers = !sagTers;
  else if (a == "sol") solTers = !solTers;
  else if (a == "s") SP = aci;
  else if (a == "a") akis = !akis;
  else if (a == "x") { durdu = !durdu; durum = BEKLE; motorHiz(0, 0); Serial.println(durdu ? "DURDU" : "ACIK: robotu dik tutup birak"); }
  else if (!isnan(v) && a == "kp") Kp = v; else if (!isnan(v) && a == "ki") Ki = v;
  else if (!isnan(v) && a == "kd") Kd = v; else if (!isnan(v) && a == "kv") Kv = v;
  else if (!isnan(v) && a == "sp") SP = v;
  kaydet(); ayarYaz();
}

void setup() {
  Serial.begin(115200); Serial.setTimeout(20);
  for (int p : {SAG_STEP, SAG_DIR, SOL_STEP, SOL_DIR}) { pinMode(p, OUTPUT); digitalWrite(p, LOW); }
  pr.begin("denge", false);
  Kp = pr.getFloat("kp", Kp); Ki = pr.getFloat("ki", Ki); Kd = pr.getFloat("kd", Kd); Kv = pr.getFloat("kv", Kv);
  SP = pr.getFloat("sp", SP); sagTers = pr.getBool("sagT", sagTers); solTers = pr.getBool("solT", solTers);
  Wire.begin(21, 22, 400000);
  mpuYaz(0x6B, 0); delay(50); mpuYaz(0x1A, 3); mpuYaz(0x1B, 0); mpuYaz(0x1C, 0);   // 44 Hz suzgec, 250 dps, 2 g
  Serial.println("Gyro ayari: 2 sn KIPIRDATMA...");
  float t = 0, ax, az, gy; int n = 0;
  for (int i = 0; i < 400; i++) { if (mpuOku(ax, az, gy)) { t += gy; n++; } delay(5); }
  gyBias = n ? t / n : 0; mpuOku(ax, az, gy); aci = ivmeAci(ax, az);
  tm = timerBegin(1000000); timerAttachInterrupt(tm, &tick); timerAlarm(tm, TICK_US, true, 0);
  Serial.printf("Hazir. gyro sapma=%.2f\n", gyBias); ayarYaz();
}

void loop() {
  static unsigned long son = micros(), sonYaz = 0;
  if (Serial.available()) komut();
  if (micros() - son < 5000) return; son += 5000;

  float ax, az, gy; if (!mpuOku(ax, az, gy)) return;
  oran = -(gy - gyBias);                               // derece/s, + = one dogru donuyor (cip ters)
  aci = 0.98f * (aci + oran * DT) + 0.02f * ivmeAci(ax, az);

  float hedef = SP - Kv * hizF;                        // hizlaninca hafif geriye yaslan: yerinde kalsin
  float hata = aci - hedef;
  if (durdu) { hiz = 0; motorHiz(0, 0); }
  else if (durum == BEKLE) {
    hiz = 0; integ = 0; hizF = 0; motorHiz(0, 0);
    if (fabsf(aci - SP) < BASLA) { if (!dikSure) dikSure = millis(); if (millis() - dikSure > 500) { durum = DENGE; Serial.println("DENGE BASLADI"); } }
    else dikSure = 0;
  } else {
    if (fabsf(aci - SP) > DUSME) { durum = BEKLE; dikSure = 0; motorHiz(0, 0); Serial.println("DUSTU -> bekliyor"); return; }
    integ = constrain(integ + hata * DT, -20, 20);
    float istek = constrain(Kp * hata + Ki * integ + Kd * oran, -MAX_HIZ, MAX_HIZ);
    hiz += constrain(istek - hiz, -MAX_IVME * DT, MAX_IVME * DT);
    hizF = 0.97f * hizF + 0.03f * hiz;
    motorHiz(hiz, hiz);
  }
  if (akis && millis() - sonYaz > 100) { sonYaz = millis(); Serial.printf("aci=%6.2f oran=%7.1f hiz=%6.0f %s\n", aci, oran, hiz, durdu ? "DURDU" : durum == DENGE ? "DENGE" : "BEKLE"); }
}
