// DengeKontrol_CDTP - Iki tekerlekli denge robotu (YTU CDTP uyarlamasi)
// Orijinal DengeKontrol.ino (2026-12-18) uzerinden CDTP donanim ve telefon uygulamasi icin uyarlandi.
//
// KONTROL (200 Hz, Core 1):
//   ivme = kp*(egim - offset) + kd*egim_hizi + kv*(teker_hizi - istenen_hiz) + kx*(konum - istenen_konum)
//   hiz  = hiz + ivme*dt
//   kv ve kx terimlerinin toplami en cok "maxLean" acisi kadar etki eder.
//
// BAGLANTI:
//   Varsayilan (WIFI_USE_AP = 1): Robot kendi Wi-Fi agini acar -> "DengeRobotu" / "SIFREN_BURAYA"
//     PID Ayar Paneli : http://192.168.4.1/
//     Telefon Kumanda : http://192.168.4.1/app
//   WIFI_USE_AP = 0 yapilirsa bilgisayar/router Wi-Fi agina baglanir (LocalCredentials.h).
//
// PINLER (CDTP Semasi):
//   Sag motor (M1 - A4988): STEP GPIO26 / DIR GPIO27
//   Sol motor (M2 - A4988): STEP GPIO32 / DIR GPIO33   (GPIO>=32 icin OUT1 register duzeltmeli!)
//   MPU6050 (ters takili) : SDA  GPIO21 / SCL GPIO22   (3.3V)
//   FC-51 IR (aktif-LOW)  : Sol  GPIO35 / Orta GPIO16 / Sag GPIO34  (3.3V)
//   Opsiyonel pil ADC     : BAT_ADC_PIN (-1 = kapali)
//
// Kart: ESP32 Dev Module (Arduino-ESP32 cekirdegi 2.x ve 3.x uyumlu)

#include <Arduino.h>
#include <Wire.h>
#include <Preferences.h>
#include <WiFi.h>
#include <WebServer.h>
#include <ArduinoOTA.h>
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "soc/gpio_reg.h"

#if __has_include("LocalCredentials.h")
#include "LocalCredentials.h"
#else
constexpr char WIFI_SSID[] = "HOTSPOT_ADI";
constexpr char WIFI_PASSWORD[] = "HOTSPOT_SIFRESI";
#endif

// 1 = Robot kendi Wi-Fi agini acar (192.168.4.1), telefon dogrudan baglanir (onerilen)
// 0 = Mevcut Wi-Fi / Hotspot agina baglanir (WIFI_SSID / WIFI_PASSWORD)
#define WIFI_USE_AP 1

constexpr char AP_SSID[] = "DengeRobotu";
constexpr char AP_PASSWORD[] = "SIFREN_BURAYA";

static_assert(configTICK_RATE_HZ == 1000, "FreeRTOS tick 1 ms olmali");

// ===================== Donanim (CDTP Pin Haritasi) =====================
const int STEP1 = 26, DIR1 = 27;            // Sag motor (M1)
const int STEP2 = 32, DIR2 = 33;            // Sol motor (M2) - GPIO >= 32!
const int SDA_PIN = 21, SCL_PIN = 22;       // MPU6050 (ters takili)
const int IR_LEFT_PIN = 35;                 // FC-51 sol (input-only, harici pull-up)
const int IR_MID_PIN = 16;                  // FC-51 orta (henuz bagli degil -> INPUT_PULLUP)
const int IR_RIGHT_PIN = 34;                // FC-51 sag (input-only, harici pull-up)

// Opsiyonel 3S pil voltaj bölücü (ör: GPIO36 / VP veya GPIO39 / VN, 30k + 10k -> 4.0)
// Bağlı değilse -1 bırakın; telemetride batV = -1 olarak döner.
const int BAT_ADC_PIN = -1;
const float BAT_DIVIDER_RATIO = 4.0f;       // (R_ust + R_alt) / R_alt
const float BAT_MIN_V = 9.6f;               // %0 (3S icin 3.2V/hucre)
const float BAT_MAX_V = 12.6f;              // %100 (3S icin 4.2V/hucre)

const char* HOSTNAME = "denge-robotu";
const char* OTA_PASSWORD = "SIFREN_BURAYA";
const char* NVS_NAME = "dengecdtp";
const uint32_t LOOP_MS = 5;                 // 200 Hz

// Temel motor ve surus yonleri (ilk testte yan yatirip t/M1/M2 ve yon testi ile dogrulayin)
const bool BASE_INVERT[2] = {true, false};
const float BASE_DRIVE_DIR = -1.0f;

// ESP32 Core 2.x ve 3.x istemci tipi uyumlulugu
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
using ClientType = NetworkClient;
#else
using ClientType = WiFiClient;
#endif

// ===================== Tipler =====================
enum Setting : uint8_t {
  A_KP, A_KD, A_KV, A_KX, A_OFFSET,
  A_MAXSPEED, A_MAXACCEL, A_MAXLEAN, A_STARTANG, A_STARTMS, A_FALLANG, A_RESTART, A_WIFISTOP,
  A_DRVSPEED, A_DRVACCEL, A_TRNSPEED, A_TRNACCEL,
  A_ALPHA, A_ACCCOMP,
  A_WHEELD, A_WHEELB, A_STEPS, A_TRNSCALE,
  A_ACCAXIS, A_GYROAXIS, A_ANGSIGN, A_GYROSIGN, A_INVM1, A_INVM2, A_INVDRIVE, A_INVTURN, A_DLPF,
  A_COUNT
};
struct Field { const char* key; float def, lo, hi; bool isInt, offOnly; };
enum State : uint8_t { ST_OFF, ST_WAITING, ST_BALANCING, ST_DIRTEST };
enum Cmd : uint8_t {
  C_START, C_STOP, C_DRIVE, C_TURN, C_JOY, C_CANCEL, C_SET, C_ZERO, C_FIND,
  C_SAVE, C_LOAD, C_DEFAULTS, C_GYRO, C_MOTOR, C_DIRTEST
};
struct Command { Cmd type; int8_t index; float value; float value2; };
struct Telemetry {
  float tilt, rate, accAngle, speed, accel, posCm, agree, maxDt;
  float acc[3], gyro[3];
  float batV;
  int8_t batPct;
  bool ir[3];
  uint32_t i2cErrors, paramRev;
  uint16_t hz;
  uint8_t state;
  bool mpu, gyroOk, finding, moving, joy, unsaved, savePending;
  const char* note;
};

// key en cok 15 karakter (NVS siniri).
// Varsayilanlar: 200 adim/tur (tam adim A4988), ters takili MPU6050 (~ -6 derece) icin baslangic degerleri.
const Field FIELDS[] = {
  // key         varsayilan  en az   en cok   tam sayi  yalniz DUR
  {"kp",         500,        0,      60000,   false, false},   // [adim/sn^2 / derece]
  {"kd",         80,         0,      10000,   false, false},   // [adim/sn^2 / (derece/sn)]
  {"kv",         6,          0,      60,      false, false},   // [1/sn]
  {"kx",         4,          0,      60,      false, false},   // [1/sn^2]
  {"offset",     -6.0f,      -30,    30,      false, false},   // [derece] CDTP dik tutuldugunda ~-6 deg
  {"maxSpeed",   600,        100,    15000,   false, false},   // [adim/sn] tam adimda 3 tur/sn
  {"maxAccel",   2500,       200,    300000,  false, false},   // [adim/sn^2]
  {"maxLean",    6,          0.5f,   20,      false, false},   // [derece]
  {"startAngle", 5,          1,      20,      false, false},   // [derece]
  {"startMs",    500,        0,      5000,    true,  false},   // [ms] yarim saniye dik kalinca baslar
  {"fallAngle",  35,         10,     70,      false, false},   // [derece]
  {"restart",    1,          0,      1,       true,  false},
  {"wifiStop",   0,          0,      1,       true,  false},   // Wi-Fi olmadan 30 sn denge testi icin 0
  {"driveSpeed", 150,        20,     8000,    false, false},   // [adim/sn]
  {"driveAccel", 250,        20,     10000,   false, false},   // [adim/sn^2]
  {"turnSpeed",  90,         20,     4000,    false, false},   // [adim/sn]
  {"turnAccel",  300,        20,     20000,   false, false},   // [adim/sn^2]
  {"alpha",      0.996f,     0.9f,   0.9999f, false, false},
  {"accComp",    0,          0,      1.5f,    false, false},
  {"wheelDiam",  80,         20,     300,     false, true},    // [mm]
  {"wheelBase",  180,        50,     600,     false, true},    // [mm]
  {"stepsRev",   200,        200,    51200,   true,  true},    // 200 tam adim (1/16 icin 3200)
  {"turnScale",  1.0f,       0.2f,   5,       false, true},
  {"accAxis",    0,          0,      2,       true,  true},
  {"gyroAxis",   1,          0,      2,       true,  true},
  {"angleSign",  1,          -1,     1,       true,  true},
  {"gyroSign",   1,          -1,     1,       true,  true},
  {"invM1",      0,          0,      1,       true,  true},
  {"invM2",      0,          0,      1,       true,  true},
  {"invDrive",   0,          0,      1,       true,  true},
  {"invTurn",    0,          0,      1,       true,  true},
  {"dlpf",       3,          0,      6,       true,  true},    // MPU ic filtresi (44 Hz)
};
static_assert(sizeof(FIELDS) / sizeof(FIELDS[0]) == A_COUNT, "FIELDS ve Setting sirasi ayni olmali");

volatile float P[A_COUNT];

bool validSetting(int i, float v) {
  const Field& f = FIELDS[i];
  if (!isfinite(v) || v < f.lo || v > f.hi) return false;
  if (f.isInt && v != truncf(v)) return false;
  if (f.lo == -1 && f.hi == 1 && v == 0) return false;
  return true;
}
float mmPerStep() { return PI * P[A_WHEELD] / P[A_STEPS]; }

// ===================== Step uretimi (40 kHz zamanlayici) =====================
// KRITIK DUZELTME: ESP32'de GPIO 0..31 OUT_W1TS/W1TC, GPIO 32..39 OUT1_W1TS/W1TC kullanir.
constexpr uint32_t pinBitLo(int p) { return (p >= 0 && p < 32) ? (1UL << p) : 0UL; }
constexpr uint32_t pinBitHi(int p) { return (p >= 32 && p < 64) ? (1UL << (p - 32)) : 0UL; }

const uint32_t TICK_HZ = 40000;
const uint32_t STEP_MASK_LO = pinBitLo(STEP1) | pinBitLo(STEP2);
const uint32_t STEP_MASK_HI = pinBitHi(STEP1) | pinBitHi(STEP2);

DRAM_ATTR const uint32_t dirBitLo[2]  = {pinBitLo(DIR1),  pinBitLo(DIR2)};
DRAM_ATTR const uint32_t dirBitHi[2]  = {pinBitHi(DIR1),  pinBitHi(DIR2)};
DRAM_ATTR const uint32_t stepBitLo[2] = {pinBitLo(STEP1), pinBitLo(STEP2)};
DRAM_ATTR const uint32_t stepBitHi[2] = {pinBitHi(STEP1), pinBitHi(STEP2)};

volatile int32_t motorSps[2] = {0, 0};
volatile int32_t motorPos[2] = {0, 0};
DRAM_ATTR volatile bool invert[2] = {true, false};
uint32_t stepAcc[2] = {0, 0};
bool stepFwd[2] = {true, true};
hw_timer_t* stepTimer = nullptr;

void IRAM_ATTR onStepTimer() {
  if (STEP_MASK_LO) REG_WRITE(GPIO_OUT_W1TC_REG, STEP_MASK_LO);
  if (STEP_MASK_HI) REG_WRITE(GPIO_OUT1_W1TC_REG, STEP_MASK_HI);
  uint32_t setLo = 0, setHi = 0;
  for (int m = 0; m < 2; m++) {
    const int32_t s = motorSps[m];
    if (s == 0) continue;
    const bool fwd = s > 0;
    if (fwd != stepFwd[m]) {                // yon degisti: once DIR, bu tikte adim yok
      stepFwd[m] = fwd;
      const bool high = fwd ^ invert[m];
      if (dirBitLo[m]) {
        if (high) REG_WRITE(GPIO_OUT_W1TS_REG, dirBitLo[m]);
        else      REG_WRITE(GPIO_OUT_W1TC_REG, dirBitLo[m]);
      }
      if (dirBitHi[m]) {
        if (high) REG_WRITE(GPIO_OUT1_W1TS_REG, dirBitHi[m]);
        else      REG_WRITE(GPIO_OUT1_W1TC_REG, dirBitHi[m]);
      }
      continue;
    }
    stepAcc[m] += (uint32_t)(fwd ? s : -s);
    if (stepAcc[m] >= TICK_HZ) {
      stepAcc[m] -= TICK_HZ;
      setLo |= stepBitLo[m];
      setHi |= stepBitHi[m];
      motorPos[m] = motorPos[m] + (fwd ? 1 : -1);
    }
  }
  if (setLo) REG_WRITE(GPIO_OUT_W1TS_REG, setLo);
  if (setHi) REG_WRITE(GPIO_OUT1_W1TS_REG, setHi);
}

void startStepTimer() {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
  stepTimer = timerBegin(1000000);
  timerAttachInterrupt(stepTimer, &onStepTimer);
  timerAlarm(stepTimer, 1000000 / TICK_HZ, true, 0);
#else
  stepTimer = timerBegin(0, 80, true);      // 80 MHz / 80 = 1 MHz
  timerAttachInterrupt(stepTimer, &onStepTimer, true);
  timerAlarmWrite(stepTimer, 1000000 / TICK_HZ, true);
  timerAlarmEnable(stepTimer);
#endif
}

void setMotorSpeeds(float s1, float s2) {
  const float lim = TICK_HZ / 2 - 1;
  motorSps[0] = (int32_t)constrain(s1, -lim, lim);
  motorSps[1] = (int32_t)constrain(s2, -lim, lim);
}

void applyMotorDirections() {
  invert[0] = BASE_INVERT[0] ^ (P[A_INVM1] != 0);
  invert[1] = BASE_INVERT[1] ^ (P[A_INVM2] != 0);
  digitalWrite(DIR1, (stepFwd[0] ^ invert[0]) ? HIGH : LOW);
  digitalWrite(DIR2, (stepFwd[1] ^ invert[1]) ? HIGH : LOW);
}

// ===================== MPU6050 / MPU6500 =====================
const float ACC_SCALE = 8192.0f;    // +-4 g
const float GYRO_SCALE = 65.5f;     // +-500 derece/sn
const int MAX_MISS = 20;            // 100 ms veri gelmezse motorlar durur
const int MAX_SAME = 40;            // 200 ms ayni veri = donma
uint8_t mpuAddr = 0x68;
bool mpuReady = false, gyroOk = false;
float acc[3] = {0, 0, 0}, gyro[3] = {0, 0, 0}, gyroBias[3] = {0, 0, 0};
int16_t lastRaw[6] = {0, 0, 0, 0, 0, 0};
int mpuMiss = 0, mpuSame = 0;
uint32_t i2cErrors = 0;

void mpuWrite(uint8_t reg, uint8_t val) {
  Wire.beginTransmission(mpuAddr);
  Wire.write(reg);
  Wire.write(val);
  Wire.endTransmission();
}

bool readMpu() {
  Wire.beginTransmission(mpuAddr);
  Wire.write(0x3B);
  if (Wire.endTransmission(false) != 0) return false;
  if (Wire.requestFrom(mpuAddr, (uint8_t)14) != 14) return false;
  int16_t v[7];
  for (int i = 0; i < 7; i++) {
    const uint16_t hi = (uint8_t)Wire.read(), lo = (uint8_t)Wire.read();
    v[i] = (int16_t)((hi << 8) | lo);
  }
  bool same = true;
  for (int i = 0; i < 6; i++) {
    const int16_t r = v[i < 3 ? i : i + 1];
    if (r != lastRaw[i]) same = false;
    lastRaw[i] = r;
  }
  mpuSame = same ? mpuSame + 1 : 0;
  if (mpuSame >= MAX_SAME) return false;
  for (int i = 0; i < 3; i++) { acc[i] = v[i] / ACC_SCALE; gyro[i] = v[4 + i] / GYRO_SCALE; }
  return true;
}

bool initMpu() {
  for (int attempt = 0; attempt < 2; ++attempt) {
    Wire.end();
    const int sda = attempt ? SCL_PIN : SDA_PIN, scl = attempt ? SDA_PIN : SCL_PIN;
    if (!Wire.begin(sda, scl, 100000)) continue;
    Wire.setTimeOut(10);
    for (uint8_t a : {0x68, 0x69}) {
      Wire.beginTransmission(a);
      if (Wire.endTransmission() != 0) continue;
      mpuAddr = a;
      mpuWrite(0x6B, 0x01); delay(100);
      mpuWrite(0x19, 0x00);
      mpuWrite(0x1A, (uint8_t)P[A_DLPF]);
      mpuWrite(0x1B, 0x08);
      mpuWrite(0x1C, 0x08);
      mpuSame = 0;
      if (!readMpu()) continue;
      Serial.printf("MPU 0x%02X, SDA G%d / SCL G%d\n", a, sda, scl);
      return true;
    }
  }
  return false;
}

// ===================== Kontrol durumu =====================
State state = ST_OFF;
float angle = 0, accAngle = 0, rate = 0, tilt = 0;
float speed = 0, accelOut = 0, accelLp = 0;
float posRef = 0, velRef = 0, posGoal = 0;
float turnGoal = 0, turnVel = 0;
float gyroAgree = 0;
bool turning = false, angleInit = false;
bool joyActive = false;
float joyFwd = 0, joyTurn = 0;
uint32_t joyLastMs = 0;
const uint32_t JOY_TIMEOUT_MS = 450;

bool irState[3] = {false, false, false};
float batV = -1.0f;
int8_t batPct = -1;
uint32_t slowSensorMs = 0;

uint32_t uprightSince = 0, limitSince = 0, testUntil = 0;
uint32_t findStart = 0; float findSum = 0; int findN = 0;
int calN = 0; float calSum[3], calMin[3], calMax[3];
bool savePending = false, unsaved = false;
uint32_t paramRev = 1;
const char* note = "";
QueueHandle_t cmdQueue;

float avgPos()  { return (motorPos[0] + motorPos[1]) * 0.5f; }
float diffPos() { return (motorPos[0] - motorPos[1]) * 0.5f; }
float signf(float v) { return v > 0 ? 1.0f : (v < 0 ? -1.0f : 0.0f); }

void resetMotion() {
  setMotorSpeeds(0, 0);
  speed = accelOut = accelLp = 0;
  velRef = turnVel = 0;
  posRef = posGoal = avgPos();
  turning = false;
  joyActive = false;
  joyFwd = joyTurn = 0;
  joyLastMs = 0;
  limitSince = findStart = 0;
}

void stopMotors(State next, const char* why) {
  resetMotion();
  state = next;
  testUntil = uprightSince = 0;
  note = why;
}

bool postCommand(Cmd type, float value, int index, float value2 = 0.0f) {
  Command c{type, (int8_t)index, value, value2};
  return xQueueSend(cmdQueue, &c, 0) == pdTRUE;
}

void readSlowSensors() {
  const uint32_t now = millis();
  if (now - slowSensorMs < 50) return;
  slowSensorMs = now;
  irState[0] = (digitalRead(IR_LEFT_PIN) == LOW);
  irState[1] = (digitalRead(IR_MID_PIN) == LOW);
  irState[2] = (digitalRead(IR_RIGHT_PIN) == LOW);

  if (BAT_ADC_PIN >= 0) {
    const float rawV = analogReadMilliVolts(BAT_ADC_PIN) * 0.001f * BAT_DIVIDER_RATIO;
    if (batV < 0) batV = rawV;
    else batV = 0.9f * batV + 0.1f * rawV;
    const float pct = (batV - BAT_MIN_V) / (BAT_MAX_V - BAT_MIN_V) * 100.0f;
    batPct = (int8_t)constrain((int)lroundf(pct), 0, 100);
  } else {
    batV = -1.0f;
    batPct = -1;
  }
}

// ===================== Kalici ayarlar (NVS) =====================
void saveSettings() {
  savePending = false;
  Preferences prefs;
  bool ok = prefs.begin(NVS_NAME, false);
  for (int i = 0; ok && i < A_COUNT; i++) {
    const float v = P[i];
    if (prefs.isKey(FIELDS[i].key) && prefs.getFloat(FIELDS[i].key, NAN) == v) continue;
    ok = prefs.putFloat(FIELDS[i].key, v) == sizeof(float);
  }
  prefs.end();
  if (ok) unsaved = false;
  note = ok ? "Ayarlar kalici olarak kaydedildi" : "KAYIT BASARISIZ, tekrar dene";
}

void loadSettings() {
  Preferences prefs;
  const bool open = prefs.begin(NVS_NAME, true);
  for (int i = 0; i < A_COUNT; i++) {
    float v = FIELDS[i].def;
    if (open && prefs.isKey(FIELDS[i].key)) {
      const float s = prefs.getFloat(FIELDS[i].key, v);
      if (validSetting(i, s)) v = s;
    }
    P[i] = v;
  }
  if (open) prefs.end();
  unsaved = false;
  paramRev++;
}

void setupChanged() {
  applyMotorDirections();
  if (mpuReady) mpuWrite(0x1A, (uint8_t)P[A_DLPF]);
  angleInit = false;
  gyroAgree = 0;
}

// ===================== Komutlar =====================
void releaseJoySmooth() {
  joyActive = false;
  joyFwd = joyTurn = 0;
  posGoal = posRef + velRef * fabsf(velRef) / (2.0f * P[A_DRVACCEL]);
  turning = false;
}

void applyCommand(const Command& c) {
  const bool idle = state == ST_OFF && !testUntil;
  switch (c.type) {
    case C_START:
      if (!idle) break;
      if (!mpuReady) note = "MPU bulunamadi, baslatilamaz";
      else if (!gyroOk) note = "Once gyro sifirlanmali: robotu 2 sn sabit tut";
      else { resetMotion(); state = ST_WAITING; uprightSince = 0; note = "Robotu dik tut, kendisi baslayacak"; }
      break;
    case C_STOP:
      stopMotors(ST_OFF, "Motorlar durdu");
      break;
    case C_DRIVE: {
      if (state != ST_BALANCING) { note = "Hareket icin robot dengede olmali"; break; }
      joyActive = false; joyFwd = joyTurn = 0;
      const float dir = BASE_DRIVE_DIR * (P[A_INVDRIVE] != 0 ? -1.0f : 1.0f);
      const float dist = dir * c.value * 10.0f / mmPerStep();
      const bool sameWay = velRef != 0 && (posGoal - posRef) * dist > 0;
      posGoal = (sameWay ? posGoal : posRef) + dist;
      note = "";
      break;
    }
    case C_TURN: {
      if (state != ST_BALANCING) { note = "Donus icin robot dengede olmali"; break; }
      joyActive = false; joyFwd = joyTurn = 0;
      const float dir = P[A_INVTURN] != 0 ? -1.0f : 1.0f;
      turnGoal = diffPos() + dir * (P[A_WHEELB] / 2) * c.value * DEG_TO_RAD / mmPerStep() * P[A_TRNSCALE];
      turning = true;
      note = "";
      break;
    }
    case C_JOY: {
      if (state != ST_BALANCING) {
        if (joyActive) releaseJoySmooth();
        break;
      }
      const float f = constrain(c.value, -1.0f, 1.0f);
      const float t = constrain(c.value2, -1.0f, 1.0f);
      if (fabsf(f) < 0.02f && fabsf(t) < 0.02f) {
        releaseJoySmooth();
      } else {
        joyActive = true;
        joyFwd = f;
        joyTurn = t;
        joyLastMs = millis();
        turning = false;
        note = "";
      }
      break;
    }
    case C_CANCEL:
      releaseJoySmooth();
      note = "Hareket iptal";
      break;
    case C_SET:
      if (c.index < 0 || c.index >= A_COUNT || !validSetting(c.index, c.value)) { note = "Gecersiz deger"; break; }
      if (FIELDS[c.index].offOnly && !idle) { note = "Bu ayar icin once DUR"; paramRev++; break; }
      P[c.index] = c.value;
      unsaved = true;
      paramRev++;
      if (FIELDS[c.index].offOnly) setupChanged();
      note = "Ayar uygulandi (kalici olmasi icin Kaydet)";
      break;
    case C_ZERO:
      if (!mpuReady) break;
      if (!validSetting(A_OFFSET, angle)) { note = "Aci sinirin disinda"; break; }
      P[A_OFFSET] = angle; unsaved = true; paramRev++;
      note = "Su anki aci denge noktasi oldu";
      break;
    case C_FIND:
      if (state == ST_BALANCING && !turning && !joyActive && velRef == 0) {
        findStart = millis(); findSum = 0; findN = 0;
        note = "Denge noktasi olculuyor (5 sn), dokunma";
      } else note = "Otomatik bul icin robot dengede ve yerinde olmali";
      break;
    case C_SAVE:
      savePending = true;
      if (!idle) note = "DUR'a basinca kaydedilecek";
      break;
    case C_LOAD:
      if (!idle) { note = "Once DUR"; break; }
      loadSettings(); setupChanged(); note = "Kayitli ayarlar yuklendi";
      break;
    case C_DEFAULTS:
      if (!idle) { note = "Once DUR"; break; }
      for (int i = 0; i < A_COUNT; i++) P[i] = FIELDS[i].def;
      unsaved = true; paramRev++; setupChanged();
      note = "Varsayilan degerler geldi (kalici olmasi icin Kaydet)";
      break;
    case C_GYRO:
      if (!idle) { note = "Once DUR"; break; }
      gyroOk = false; calN = 0; note = "Gyro sifirlaniyor, robotu 2 sn sabit tut";
      break;
    case C_MOTOR: {
      if (!idle) { note = "Once DUR"; break; }
      const float testSps = fmaxf(100.0f, P[A_STEPS] * 0.35f);
      setMotorSpeeds(c.index == 1 ? c.value * testSps : 0, c.index == 2 ? c.value * testSps : 0);
      testUntil = (millis() + 600) | 1;
      note = "Motor testi";
      break;
    }
    case C_DIRTEST:
      if (!idle || !mpuReady) { note = "Yon testi icin DUR'da ve MPU bagli olmali"; break; }
      resetMotion(); state = ST_DIRTEST; testUntil = (millis() + 20000) | 1;
      note = "Yon testi: robotu eg, tekerler egildigi tarafa yuvarlanmali";
      break;
  }
}

// ===================== Sensor -> egim =====================
void calibrateGyroStep() {
  for (int i = 0; i < 3; i++) {
    if (calN == 0) { calSum[i] = 0; calMin[i] = calMax[i] = gyro[i]; }
    calSum[i] += gyro[i];
    if (gyro[i] < calMin[i]) calMin[i] = gyro[i];
    if (gyro[i] > calMax[i]) calMax[i] = gyro[i];
  }
  if (++calN < 400) return;
  bool still = true;
  for (int i = 0; i < 3; i++) if (calMax[i] - calMin[i] > 5.0f) still = false;
  if (still) {
    for (int i = 0; i < 3; i++) gyroBias[i] = calSum[i] / calN;
    gyroOk = true; angleInit = false;
    note = "Gyro sifirlandi, hazir";
  } else note = "Gyro sifirlanamadi, robotu sabit tut (tekrar deneniyor)";
  calN = 0;
}

bool updateTilt(float dt) {
  if (!readMpu()) {
    i2cErrors++;
    if (++mpuMiss >= MAX_MISS || mpuSame >= MAX_SAME) return false;
    angle += rate * dt;
    tilt = angle - P[A_OFFSET];
    return true;
  }
  mpuMiss = 0;
  if (!gyroOk && state == ST_OFF && !testUntil) calibrateGyroStep();

  const int ax = (int)P[A_ACCAXIS], gx = (int)P[A_GYROAXIS];
  const float s1 = acc[(ax + 1) % 3], s2 = acc[(ax + 2) % 3];
  const float a = P[A_ANGSIGN] * atan2f(-acc[ax], sqrtf(s1 * s1 + s2 * s2)) * RAD_TO_DEG;
  rate = P[A_GYROSIGN] * (gyro[gx] - gyroBias[gx]);

  const float change = a - accAngle;
  gyroAgree *= 0.98f;
  if (angleInit && fabsf(change) > 0.1f && fabsf(rate) > 5.0f)
    gyroAgree = 0.85f * gyroAgree + 0.15f * (change * rate > 0 ? 1 : -1);
  accAngle = a;

  if (!angleInit) { angle = a; angleInit = true; }
  const float alpha = P[A_ALPHA];
  const float k = state == ST_BALANCING ? alpha : (alpha < 0.99f ? alpha : 0.99f);
  const float accTilt = a + P[A_ACCCOMP] * atan2f(accelLp, 9.81f) * RAD_TO_DEG;
  angle = k * (angle + rate * dt) + (1 - k) * accTilt;
  tilt = angle - P[A_OFFSET];
  return true;
}

// ===================== Denge =====================
void updateReferences(float dt) {
  const float vMax = P[A_DRVSPEED], aMax = P[A_DRVACCEL];
  const float dir = BASE_DRIVE_DIR * (P[A_INVDRIVE] != 0 ? -1.0f : 1.0f);
  const float tdir = P[A_INVTURN] != 0 ? -1.0f : 1.0f;

  if (joyActive) {
    if (millis() - joyLastMs > JOY_TIMEOUT_MS) {
      releaseJoySmooth();
    } else {
      const float wantV = dir * joyFwd * vMax;
      velRef += constrain(wantV - velRef, -aMax * dt, aMax * dt);
      posRef += velRef * dt;
      posGoal = posRef;
      const float wantT = tdir * joyTurn * P[A_TRNSPEED];
      turnVel += constrain(wantT - turnVel, -P[A_TRNACCEL] * dt, P[A_TRNACCEL] * dt);
      return;
    }
  }

  const float posTol = fmaxf(1.0f, P[A_STEPS] * 0.001f);
  const float velTol = fmaxf(10.0f, 2.0f * aMax * dt);
  const float rem = posGoal - posRef;
  if (fabsf(rem) < posTol && fabsf(velRef) <= velTol) { posRef = posGoal; velRef = 0; }
  else {
    const float want = signf(rem) * fminf(vMax, sqrtf(2.0f * aMax * fabsf(rem)));
    velRef += constrain(want - velRef, -aMax * dt, aMax * dt);
    posRef += velRef * dt;
  }

  float want = 0;
  if (turning) {
    const float tr = turnGoal - diffPos();
    const float turnTol = fmaxf(1.5f, P[A_STEPS] * 0.0015f);
    if (fabsf(tr) < turnTol) turning = false;
    else want = signf(tr) * fmaxf(15.0f, fminf(P[A_TRNSPEED], sqrtf(2.0f * P[A_TRNACCEL] * fabsf(tr))));
  }
  turnVel += constrain(want - turnVel, -P[A_TRNACCEL] * dt, P[A_TRNACCEL] * dt);
}

void findOffsetStep() {
  if (!findStart) return;
  if (turning || joyActive || velRef != 0) { findStart = 0; note = "Olcum iptal: robot hareket etti"; return; }
  const uint32_t el = millis() - findStart;
  if (el > 1000) { findSum += tilt; findN++; }
  if (el < 5000) return;
  findStart = 0;
  const float corr = constrain(findN ? findSum / findN : 0, -3.0f, 3.0f);
  const float next = P[A_OFFSET] + corr;
  if (!validSetting(A_OFFSET, next)) { note = "Denge noktasi sinirin disinda"; return; }
  P[A_OFFSET] = next; unsaved = true; paramRev++;
  static char msg[96];
  snprintf(msg, sizeof(msg), "Denge noktasi %.2f° oldu (%+.2f°). Kalici olmasi icin Kaydet", next, corr);
  note = msg;
}

void balanceStep(float dt) {
  if (fabsf(tilt) > P[A_FALLANG]) {
    if (P[A_RESTART] != 0) stopMotors(ST_WAITING, "Dustu. Dik tutunca yeniden baslar");
    else stopMotors(ST_OFF, "Dustu, motorlar durdu");
    return;
  }
  updateReferences(dt);
  findOffsetStep();

  const float leanLimit = P[A_KP] * P[A_MAXLEAN];
  const float hold = constrain(P[A_KV] * (speed - velRef) + P[A_KX] * (avgPos() - posRef), -leanLimit, leanLimit);
  const float maxAccel = P[A_MAXACCEL], maxSpeed = P[A_MAXSPEED];
  const float want = constrain(P[A_KP] * tilt + P[A_KD] * rate + hold, -maxAccel, maxAccel);

  const float before = speed;
  speed = constrain(speed + want * dt, -maxSpeed, maxSpeed);
  accelOut = (speed - before) / dt;
  accelLp += (accelOut * mmPerStep() * 1e-3f - accelLp) * dt / (0.0045f + dt);
  setMotorSpeeds(speed + turnVel, speed - turnVel);

  if (fabsf(speed) < 0.98f * maxSpeed) limitSince = 0;
  else if (!limitSince) limitSince = millis() | 1;
  else if (millis() - limitSince > 700) stopMotors(ST_OFF, "Azami hizda kaldi, motorlar durduruldu");
}

void controlStep(float dt) {
  if (!updateTilt(dt)) {
    mpuReady = false;
    stopMotors(ST_OFF, "MPU okunamadi, motorlar durdu");
    return;
  }
  if (testUntil && (int32_t)(millis() - testUntil) >= 0) stopMotors(ST_OFF, "Test bitti");

  switch (state) {
    case ST_OFF: break;
    case ST_WAITING:
      if (fabsf(tilt) < P[A_STARTANG] && fabsf(rate) < 30) {
        if (!uprightSince) uprightSince = millis() | 1;
        if (millis() - uprightSince >= (uint32_t)P[A_STARTMS]) { resetMotion(); state = ST_BALANCING; note = ""; }
      } else uprightSince = 0;
      break;
    case ST_BALANCING: balanceStep(dt); break;
    case ST_DIRTEST: {
      const float maxTest = fmaxf(150.0f, P[A_STEPS] * 0.35f);
      const float accelTest = fmaxf(600.0f, P[A_STEPS] * 1.25f);
      const float gainTest = P[A_STEPS] / 25.0f;
      const float want = fabsf(tilt) < 3 ? 0 : constrain(tilt * gainTest, -maxTest, maxTest);
      speed += constrain(want - speed, -accelTest * dt, accelTest * dt);
      setMotorSpeeds(speed, speed);
      break;
    }
  }
}

// ===================== Kontrol gorevi (Core 1) =====================
Telemetry tele;
portMUX_TYPE teleLock = portMUX_INITIALIZER_UNLOCKED;

void controlTask(void*) {
  TickType_t wake = xTaskGetTickCount();
  uint32_t last = micros(), statMs = millis(), probeMs = millis() - 1000;
  uint16_t count = 0, hz = 0;
  float maxDt = 0, maxDtShown = 0;
  for (;;) {
    vTaskDelayUntil(&wake, pdMS_TO_TICKS(LOOP_MS));
    const uint32_t now = micros();
    float dt = (now - last) * 1e-6f;
    last = now;
    if (dt * 1000 > maxDt) maxDt = dt * 1000;
    if (dt < 0.001f || dt > 0.05f) dt = LOOP_MS * 1e-3f;
    ++count;

    Command c;
    for (int i = 0; i < 8 && xQueueReceive(cmdQueue, &c, 0) == pdTRUE; i++) applyCommand(c);
    if (savePending && state == ST_OFF && !testUntil) saveSettings();

    readSlowSensors();

    if (mpuReady) controlStep(dt);
    else {
      if (testUntil && (int32_t)(millis() - testUntil) >= 0) stopMotors(ST_OFF, "Test bitti");
      if (!testUntil && millis() - probeMs >= 1000) {
        mpuReady = initMpu();
        probeMs = millis();
        if (mpuReady) {
          mpuMiss = 0; calN = 0; gyroOk = false; angleInit = false;
          note = "MPU bulundu. Gyro sifirlaniyor, robotu 2 sn sabit tut";
        } else note = "MPU bulunamadi: 3V3, GND, SDA (G21) ve SCL (G22) kablolarini kontrol et";
        wake = xTaskGetTickCount();
      }
    }

    if (millis() - statMs >= 1000) { hz = count; count = 0; maxDtShown = maxDt; maxDt = 0; statMs = millis(); }

    Telemetry t;
    const float fwd = BASE_DRIVE_DIR * (P[A_INVDRIVE] != 0 ? -1.0f : 1.0f);
    t.tilt = tilt; t.rate = rate; t.accAngle = accAngle;
    t.speed = fwd * speed; t.accel = fwd * accelOut;
    t.posCm = fwd * (avgPos() - posRef) * mmPerStep() / 10.0f;
    t.agree = gyroAgree; t.maxDt = maxDtShown; t.hz = hz;
    for (int i = 0; i < 3; i++) { t.acc[i] = acc[i]; t.gyro[i] = gyro[i] - gyroBias[i]; t.ir[i] = irState[i]; }
    t.batV = batV; t.batPct = batPct;
    t.i2cErrors = i2cErrors; t.paramRev = paramRev; t.state = state;
    t.mpu = mpuReady; t.gyroOk = gyroOk; t.finding = findStart != 0;
    t.moving = turning || joyActive || velRef != 0;
    t.joy = joyActive;
    t.unsaved = unsaved; t.savePending = savePending;
    t.note = note;
    portENTER_CRITICAL(&teleLock); tele = t; portEXIT_CRITICAL(&teleLock);
  }
}

// ===================== Web paneli =====================
class PanelServer : public WebServer {
public:
  using WebServer::WebServer;
  void handleClient() override {
    const uint32_t now = millis();
    if (_currentStatus == HC_WAIT_READ && !_currentClient.available() && now - _statusChange > 20) {
      int slot = 0;
      for (int i = 0; i < SLOTS; i++) {
        if (!used[i]) { slot = i; break; }
        if (now - since[i] > now - since[slot]) slot = i;
      }
      parked[slot] = _currentClient; since[slot] = _statusChange; used[slot] = true;
      _currentClient = ClientType();
      _currentStatus = HC_NONE;
    }
    if (_currentStatus == HC_NONE) {
      for (int i = 0; i < SLOTS; i++) {
        if (!used[i]) continue;
        const bool ready = parked[i].available() > 0;
        if (!ready && parked[i].connected() && now - since[i] < 5000) continue;
        if (ready) { _currentClient = parked[i]; _currentStatus = HC_WAIT_READ; _statusChange = now; }
        parked[i] = ClientType();
        used[i] = false;
        if (ready) break;
      }
    }
    WebServer::handleClient();
  }
private:
  static const int SLOTS = 6;
  ClientType parked[SLOTS];
  uint32_t since[SLOTS] = {};
  bool used[SLOTS] = {};
};
PanelServer web(80);

const char PAGE[] PROGMEM = R"HTML(<!DOCTYPE html><html lang="tr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Denge Robotu - Ayar Paneli</title><style>
:root{--bg:#12151c;--card:#1b202b;--line:#2c3342;--tx:#e8ebf2;--mut:#98a1b3;--ok:#4cc38a;--bad:#ff7b83;--warn:#e9b44c;--acc:#5aa9ff}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--tx);font:15px/1.45 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--bg);border-bottom:1px solid var(--line);padding:10px 14px}
header>div,main{max-width:940px;margin:auto}main{padding:12px 14px 40px;display:grid;gap:12px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px;min-width:0}
h2{font-size:16px;margin:0 0 10px}.row{display:flex;gap:8px;align-items:center;justify-content:space-between;flex-wrap:wrap}
button,input,select,.btn-link{font:inherit;color:var(--tx);background:#2a3142;border:1px solid #3a4358;border-radius:9px;min-width:0;text-decoration:none}
button,.btn-link{padding:11px 8px;cursor:pointer}button:hover,.btn-link:hover{background:#343d52}input,select{background:#12161f;padding:9px 10px;width:100%}
.btn-link{padding:6px 10px;font-size:13px;background:#22314a;border-color:#3a5c8a;color:#dceaff}
:focus-visible{outline:2px solid var(--acc);outline-offset:2px}:disabled{opacity:.4;cursor:default}
.top{display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;margin-top:8px}.top button{font-weight:700;padding:13px 6px}
#start{background:#23684a;border-color:#3b9a70}#stop{background:#b3303a;border-color:#d24a54}#save.hot{background:#7a5a14;border-color:var(--warn)}
#note{min-height:22px;margin-top:6px;color:var(--warn);font-size:14px}
.g2,.g3,.g4{display:grid;gap:8px}.g2{grid-template-columns:repeat(2,minmax(0,1fr))}.g3{grid-template-columns:repeat(3,minmax(0,1fr))}.g4{grid-template-columns:repeat(4,minmax(0,1fr))}
.kv{display:grid;grid-template-columns:repeat(auto-fit,minmax(105px,1fr));gap:8px}.num{font-size:23px;font-weight:650;font-variant-numeric:tabular-nums}
.mut{color:var(--mut);font-size:13px}.ok{color:var(--ok)}.bad{color:var(--bad)}.warn{color:var(--warn)}.gap{margin-top:10px}p{margin:8px 0 0}
canvas{width:100%;height:160px;display:block;margin:12px 0 4px}
.fields{display:grid;grid-template-columns:repeat(auto-fit,minmax(250px,1fr));gap:14px 16px}
.f label{display:flex;justify-content:space-between;gap:8px;margin-bottom:4px}.f .in{display:grid;grid-template-columns:42px 1fr 42px;gap:6px}
.f .in button{padding:6px 0}.f.sel .in{grid-template-columns:1fr}.f .mut{margin-top:4px}
details>summary{cursor:pointer;font-weight:650;font-size:16px}details[open]>summary{margin-bottom:12px}
</style></head><body>
<header><div><div class="row"><div><b>Denge Robotu (ÇDTP)</b> &nbsp;<a class="btn-link" href="/app">📱 Kumanda</a></div><b id="st" class="mut">Bağlanıyor…</b></div>
<div class="top"><button id="start">BAŞLA</button><button id="stop">DUR</button><button id="save">Kaydet</button></div>
<div id="note" role="status"></div></div></header>
<main>
<section class="card"><div class="kv">
<div><div class="num" id="tilt">—</div><span class="mut">Eğim °</span></div>
<div><div class="num" id="rate">—</div><span class="mut">Eğim hızı °/sn</span></div>
<div><div class="num" id="spd">—</div><span class="mut">Teker hızı adım/sn</span></div>
<div><div class="num" id="acl">—</div><span class="mut">Teker ivmesi adım/sn²</span></div>
<div><div class="num" id="pos">—</div><span class="mut">Yerinden kayma cm</span></div></div>
<canvas id="cv"></canvas><div class="mut"><span style="color:var(--acc)">■</span> eğim ° &nbsp; <span style="color:var(--warn)">■</span> teker hızı (azami hıza oranı)</div></section>
<section class="card"><h2>Hareket (Adımlı Komut)</h2><div class="g3"><span></span><button data-mv="f">▲ İleri</button><span></span>
<button data-mv="l">◀ Sola</button><button id="cancel">İptal</button><button data-mv="r">Sağa ▶</button><span></span><button data-mv="b">▼ Geri</button><span></span></div>
<div class="g2 gap"><div><label class="mut" for="cm">Mesafe cm</label><input id="cm" value="10" inputmode="decimal"></div><div><label class="mut" for="deg">Dönüş °</label><input id="deg" value="90" inputmode="decimal"></div></div>
<p class="mut">Basılı tutarak sürmek için üstteki <b>📱 Kumanda</b> sayfasını kullanın. Klavye: W A S D hareket, boşluk DUR.</p></section>
<section class="card"><h2>Denge noktası: <span id="off">—</span>°</h2>
<div class="g4"><button data-o="-0.5">−0,5</button><button data-o="-0.1">−0,1</button><button data-o="0.1">+0,1</button><button data-o="0.5">+0,5</button></div>
<div class="g2 gap"><button id="find">Otomatik bul (dengedeyken)</button><button id="zero">Şu anki açı = denge</button></div>
<p class="mut">İlk seferde motorlar kapalıyken robotu elinle tam dengede tut ve "Şu anki açı = denge"ye bas. Robot kendi dengesinde durunca "Otomatik bul" ince ayarı yapar.</p></section>
<div id="groups" style="display:grid;gap:12px"></div>
<details class="card"><summary>Kontrol ve testler</summary>
<div class="kv"><div><div class="num" id="aAng">—</div><span class="mut">İvmeölçer açısı °</span></div><div><div class="num" id="agree">—</div><span class="mut">Gyro / ivme uyumu</span></div>
<div><div class="num" id="hz">—</div><span class="mut">Döngü Hz · en uzun ms</span></div><div><div class="num" id="err">—</div><span class="mut">I2C hatası</span></div>
<div><div class="num" id="irTxt">—</div><span class="mut">IR (Sol/Orta/Sağ)</span></div></div>
<p class="mut" id="raw"></p>
<div class="g4 gap"><button data-t="1,1">M1 + (Sağ)</button><button data-t="1,-1">M1 − (Sağ)</button><button data-t="2,1">M2 + (Sol)</button><button data-t="2,-1">M2 − (Sol)</button></div>
<div class="g2 gap"><button id="dir">Yön testi (tekerler havada)</button><button id="gyro">Gyro sıfırla (robot sabit)</button></div>
<p class="mut">Yön testi: robotu öne eğince tekerler öne, arkaya eğince arkaya yuvarlanmalı. Tersiyse iki motorun yönünü de çevir. Robotu sallarken uyum "uyumlu" olmalı, "ters" ise gyro işaretini çevir.</p>
<div class="g2 gap"><button id="load">Kayıtlı ayarları geri yükle</button><button id="def">Varsayılana dön</button></div></details>
</main><script>
const $=id=>document.getElementById(id),yn=[[0,'hayır'],[1,'evet']],nr=[[0,'normal'],[1,'ters']],ax=[[0,'X'],[1,'Y'],[2,'Z']],sg=[[1,'normal'],[-1,'ters']];
const G=[['Denge kazançları',1,[
['kp','Kp: eğim tepkisi','adım/sn² / °','Tepki zayıfsa, yatıp düşüyorsa artır. Hızlı sallanmaya başlarsa azalt.',25],
['kd','Kd: eğim hızı tepkisi','adım/sn² / °/sn','Sallanmayı söndürür. Hızlı titreme ya da vızıltı varsa azalt.',5],
['kv','Kv: hız tepkisi','1/sn','Kaçmayı önler. Robot hızlanıp gidiyorsa artır.',0.5],
['kx','Kx: konum tepkisi','1/sn²','Yerinde tutar. İleri geri geziniyorsa azalt.',0.5],
['offset','Denge noktası','°','Robotun dengede durduğu gerçek açı (ÇDTP ~ -6°).',0.1]]],
['Sınırlar ve başlama',0,[
['maxSpeed','Azami hız','adım/sn','Motor adım kaçırıyorsa azalt.',50],['maxAccel','Azami ivme','adım/sn²','Motor adım kaçırıyorsa azalt.',200],
['maxLean','Azami yatma','°','Hız ve konum düzeltmesinin isteyebileceği en büyük eğim.',0.5],['startAngle','Başlama açısı','°','Dengeye bu kadar yakınken başlar.',1],
['startMs','Başlama beklemesi','ms','Robot bu süre dik kalınca başlar.',100],['fallAngle','Düşme açısı','°','Bunu geçince motorlar durur.',5],
['restart','Düşünce dik tutunca yeniden başlasın','','',yn],['wifiStop','Wi-Fi 2 sn koparsa motorlar dursun','','',yn]]],
['Sürüş ve dönüş',0,[
['driveSpeed','Sürüş hızı','adım/sn','',20],['driveAccel','Sürüş ivmesi','adım/sn²','Küçük değer daha yumuşak kalkar.',25],
['turnSpeed','Dönüş hızı','adım/sn','',15],['turnAccel','Dönüş ivmesi','adım/sn²','',25]]],
['Açı filtresi',0,[
['alpha','Gyro ağırlığı (alpha)','','Büyük değer motor sarsıntısından az etkilenir, küçük değer gyro kaymasını daha çabuk düzeltir.',0.001],
['accComp','Teker ivmesi düzeltmesi','','0 kapalı, 1 tam.',0.1],['dlpf','MPU iç filtresi','','Büyük numara daha az gürültü ama daha çok gecikme.',[[0,'0: 260 Hz'],[1,'1: 184 Hz'],[2,'2: 94 Hz'],[3,'3: 44 Hz'],[4,'4: 21 Hz'],[5,'5: 10 Hz'],[6,'6: 5 Hz']]]]],
['Robot ölçüleri',0,[
['wheelDiam','Teker çapı','mm','Robot istenenden fazla gidiyorsa artır.',1],['wheelBase','Tekerler arası mesafe','mm','',5],
['stepsRev','Bir turdaki adım','adım','Tam adım 200, 1/8 -> 1600, 1/16 -> 3200.',200],['turnScale','Dönüş düzeltmesi','','90° yerine az dönüyorsa artır.',0.05]]],
['Eksenler ve yönler',0,[
['accAxis','İvme ekseni','','',ax],['gyroAxis','Gyro ekseni','','',ax],['angleSign','Açı işareti','','',sg],['gyroSign','Gyro işareti','','',sg],
['invM1','Motor 1 (Sağ) yönü','','',nr],['invM2','Motor 2 (Sol) yönü','','',nr],['invDrive','İleri / geri','','',nr],['invTurn','Sağa / sola','','',nr]]]];
const F={};let V={},S=null,rev=-1,fails=0;const T=[],W=[],N=300;
const f=(v,n)=>v.toFixed(n).replace('.',','),show=v=>String(+(+v).toPrecision(6)).replace('.',',');
const num=s=>{s=String(s).trim().replace(',','.');return s!==''&&isFinite(s)?+s:null};
const cls=(e,c)=>{e.classList.remove('ok','bad','warn','mut');if(c)e.classList.add(c)};let hold=0;
const say=t=>{$('note').textContent=t;hold=Date.now()+3000};
$('groups').innerHTML=G.map(([t,open,fs])=>`<details class="card"${open?' open':''}><summary>${t}</summary><div class="fields">${fs.map(([k,l,u,h,s])=>{F[k]=s;
 return `<div class="f${Array.isArray(s)?' sel':''}"><label for="i_${k}"><span>${l}</span><span class="mut">${u}</span></label><div class="in">${Array.isArray(s)?`<select id="i_${k}">${s.map(([v,n])=>`<option value="${v}">${n}</option>`).join('')}</select>`
 :`<button data-k="${k}" data-d="-1" aria-label="${l} azalt">−</button><input id="i_${k}" inputmode="decimal" autocomplete="off"><button data-k="${k}" data-d="1" aria-label="${l} artır">+</button>`}</div><div class="mut">${h}${h&&!Array.isArray(s)?' ':''}<span id="d_${k}"></span></div></div>`}).join('')}</div></details>`).join('');
async function cmd(c,x={}){try{const r=await fetch('/api/cmd',{method:'POST',body:new URLSearchParams({c,...x}),signal:AbortSignal.timeout(2500)});if(!r.ok)say(await r.text());return r.ok}catch{say('Komut iletilemedi');return false}}
let q=Promise.resolve(true);const set=(k,raw)=>q=setNow(k,raw);
async function setNow(k,raw){const v=num(raw),p=V[k];if(!p)return false;if(v===null||v<p.lo||v>p.hi){say(`Geçersiz değer. ${show(p.lo)} ile ${show(p.hi)} arasında olmalı.`);put(k);return false}
 if(v===p.v){put(k);return true}const old=p.v;p.v=v;put(k);if(await cmd('set',{k,v}))return true;p.v=old;put(k);return false}
function put(k){const i=$('i_'+k);i.value=Array.isArray(F[k])?V[k].v:show(V[k].v);const d=$('d_'+k);if(d&&!Array.isArray(F[k]))d.textContent='Varsayılan '+show(V[k].def)}
for(const k in F)$('i_'+k).onchange=e=>set(k,e.target.value);
document.querySelectorAll('[data-k]').forEach(b=>b.onclick=()=>{const k=b.dataset.k,p=V[k];if(p)set(k,Math.min(p.hi,Math.max(p.lo,+(p.v+b.dataset.d*F[k]).toFixed(5))))});
document.querySelectorAll('[data-o]').forEach(b=>b.onclick=()=>V.offset&&set('offset',+(V.offset.v+ +b.dataset.o).toFixed(3)));
$('start').onclick=()=>cmd('start');$('stop').onclick=()=>cmd('stop');
$('save').onclick=async()=>{const ok=await q;q=Promise.resolve(true);if(ok)cmd('save')};
for(const[i,c]of[['cancel','cancel'],['find','find'],['zero','zero'],['dir','dirtest'],['gyro','gyro']])$(i).onclick=()=>cmd(c);
$('load').onclick=()=>confirm('Kaydedilmemiş değişiklikler silinsin ve kayıtlı ayarlar gelsin mi?')&&cmd('load');
$('def').onclick=()=>confirm('Bütün ayarlar varsayılana dönsün mü?')&&cmd('defaults');
document.querySelectorAll('[data-t]').forEach(b=>b.onclick=()=>{const[m,v]=b.dataset.t.split(',');cmd('motor',{m,v})});
document.querySelectorAll('[data-mv]').forEach(b=>b.onclick=()=>{const m=b.dataset.mv,t=m=='l'||m=='r',v=num($(t?'deg':'cm').value);if(v===null)return say('Mesafe ya da açı geçersiz');cmd(t?'turn':'drive',{v:m=='b'||m=='l'?-v:v})});
addEventListener('keydown',e=>{if(e.target.matches('input,select'))return;if(e.key==' '){e.preventDefault();if(!e.repeat)cmd('stop');return}
 if(e.repeat||e.ctrlKey||e.metaKey||e.altKey)return;const m={w:'f',s:'b',a:'l',d:'r'}[e.key.toLowerCase()];if(m)document.querySelector(`[data-mv="${m}"]`).click()});
addEventListener('keyup',e=>{if(e.key==' '&&!e.target.matches('input,select'))e.preventDefault()});
async function params(r){const d=await(await fetch('/api/params',{cache:'no-store',signal:AbortSignal.timeout(2500)})).json();
 for(const[k,v,def,lo,hi,off]of d){V[k]={v,def,lo,hi,off};if($('i_'+k)&&document.activeElement!==$('i_'+k))put(k)}rev=r}
function render(d){S=d;const bal=d.state==2,idle=d.state==0;
 const st=!d.mpu?['MPU yok','bad']:bal?['Dengede','ok']:d.state==1?['Dik tutulmayı bekliyor','warn']:d.state==3?['Yön testi','warn']:!d.gyroOk?['Gyro sıfırlanıyor','warn']:['Motorlar kapalı',''];
 $('st').textContent=st[0];cls($('st'),st[1]);if(Date.now()>hold)$('note').textContent=d.note;
 $('tilt').textContent=f(d.tilt,2);$('rate').textContent=f(d.rate,1);$('spd').textContent=Math.round(d.speed);$('acl').textContent=Math.round(d.accel);$('pos').textContent=bal?f(d.pos,1):'—';
 $('start').disabled=!idle||!d.mpu||!d.gyroOk;$('save').textContent=d.pend?'DUR bekleniyor':d.unsaved?'Kaydet ●':'Kaydedildi ✓';$('save').classList.toggle('hot',d.unsaved);
 document.querySelectorAll('[data-mv],#find,#cancel').forEach(b=>b.disabled=!bal);document.querySelectorAll('[data-t],#dir,#gyro,#load,#def').forEach(b=>b.disabled=!idle);$('zero').disabled=!d.mpu||bal;
 for(const k in V)if(V[k].off){$('i_'+k).disabled=!idle;document.querySelectorAll(`[data-k="${k}"]`).forEach(b=>b.disabled=!idle)}
 if(V.offset)$('off').textContent=f(V.offset.v,2);
 $('aAng').textContent=f(d.acc,1);$('hz').textContent=d.hz+' · '+f(d.dt,1);$('err').textContent=d.i2c;
 if(d.ir)$('irTxt').textContent=d.ir.map(x=>x?'ENG':'—').join(' / ');
 $('agree').textContent=d.agree>.5?'uyumlu':d.agree<-.5?'ters':'salla';cls($('agree'),d.agree>.5?'ok':d.agree<-.5?'bad':'');
 $('raw').textContent='İvme g: '+d.a.map(v=>f(v,2)).join(' / ')+'  ·  Gyro °/sn: '+d.g.map(v=>f(v,1)).join(' / ')+'  (X / Y / Z)';
 T.push(d.tilt);W.push(V.maxSpeed?d.speed/V.maxSpeed.v:0);if(T.length>N){T.shift();W.shift()}draw()}
function draw(){const c=$('cv'),r=devicePixelRatio||1,w=Math.round(c.clientWidth*r),h=Math.round(c.clientHeight*r);if(c.width!=w||c.height!=h){c.width=w;c.height=h}
 const g=c.getContext('2d');g.clearRect(0,0,w,h);let m=5;for(const v of T)m=Math.max(m,Math.abs(v));m=Math.min(60,Math.ceil(m/5)*5);
 const y=v=>h/2-Math.max(-1,Math.min(1,v))*(h/2-8*r);g.font=11*r+'px sans-serif';g.lineWidth=r;
 for(const v of[-1,0,1]){g.strokeStyle='#2c3342';g.beginPath();g.moveTo(0,y(v));g.lineTo(w,y(v));g.stroke();g.fillStyle='#98a1b3';g.fillText(v*m+'°',3*r,y(v)+(v>0?12*r:-3*r))}
 const L=(a,k,q)=>{g.strokeStyle=k;g.lineWidth=2*r;g.beginPath();a.forEach((v,i)=>{const x=w-(a.length-1-i)*w/(N-1);i?g.lineTo(x,y(v/q)):g.moveTo(x,y(v/q))});g.stroke()};L(W,'#e9b44c',1);L(T,'#5aa9ff',m)}
async function poll(){try{const d=await(await fetch('/api/state',{cache:'no-store',signal:AbortSignal.timeout(2500)})).json();if(d.rev!=rev)await params(d.rev);fails=0;render(d)}
 catch{if(++fails>2){$('st').textContent='Bağlantı yok';cls($('st'),'bad')}}setTimeout(poll,100)}
poll();
</script></body></html>)HTML";

const char APP_PAGE[] PROGMEM = R"HTML(<!DOCTYPE html><html lang="tr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<title>Denge Robotu - Kumanda</title><style>
:root{--bg:#0f131a;--card:#191f2a;--line:#2b3344;--tx:#eef2f9;--mut:#8d97ac;--ok:#3ecf8e;--bad:#ff6b74;--warn:#f0b949;--acc:#54a0ff}
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;user-select:none}
body{margin:0;background:var(--bg);color:var(--tx);font:16px/1.35 system-ui,sans-serif;overscroll-behavior:none}
.wrap{max-width:460px;margin:auto;padding:12px;display:grid;gap:12px}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:14px}
.top{display:flex;justify-content:space-between;align-items:center;gap:8px}
a.lnk{color:#cfe3ff;text-decoration:none;font-size:13px;background:#22314a;border:1px solid #355480;padding:6px 10px;border-radius:8px}
.badge{font-weight:700;font-size:13px;padding:5px 10px;border-radius:999px;background:#262d3d}
.ok{color:var(--ok)}.bad{color:var(--bad)}.warn{color:var(--warn)}
.stats{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;text-align:center;margin-top:8px}
.val{font-size:22px;font-weight:700;font-variant-numeric:tabular-nums}.lbl{font-size:12px;color:var(--mut)}
.note{min-height:20px;margin-top:8px;font-size:13px;color:var(--warn);text-align:center}
.acts{display:grid;grid-template-columns:1fr 1fr;gap:10px}
button{font:inherit;font-weight:700;color:var(--tx);background:#283144;border:1px solid #3c4760;border-radius:14px;padding:16px 8px;cursor:pointer;touch-action:none}
button:active,button.on{background:#3a568a;border-color:var(--acc);transform:scale(.97)}
#btnStart{background:#1f6e4e;border-color:#35a87a}#btnStop{background:#b02a37;border-color:#e05260}
.pad{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;max-width:320px;margin:6px auto 0}
.pad button{height:78px;font-size:22px}
#btnCenter{background:#3a262c;border-color:#693944;font-size:15px}
.spdRow{display:flex;align-items:center;gap:10px;margin-top:12px;font-size:14px;color:var(--mut)}
.spdRow input{flex:1}
</style></head><body><div class="wrap">
<div class="card"><div class="top"><b>ÇDTP Kumanda</b><a class="lnk" href="/">⚙ PID Paneli</a></div>
<div class="top" style="margin-top:8px"><span id="st" class="badge">Bağlanıyor…</span><span id="bat" class="lbl">Pil: —</span></div>
<div class="stats">
<div><div class="val" id="tilt">—</div><div class="lbl">Eğim °</div></div>
<div><div class="val" id="spd">—</div><div class="lbl">Hız ad/sn</div></div>
<div><div class="val" id="ir">—</div><div class="lbl">IR L/M/R</div></div>
</div><div id="note" class="note"></div></div>
<div class="acts"><button id="btnStart">▶ BAŞLA</button><button id="btnStop">■ ACİL DUR</button></div>
<div class="card"><div class="pad">
<span></span><button data-f="1" data-t="0" aria-label="İleri">▲</button><span></span>
<button data-f="0" data-t="-1" aria-label="Sol">◀</button><button id="btnCenter">DUR</button><button data-f="0" data-t="1" aria-label="Sağ">▶</button>
<span></span><button data-f="-1" data-t="0" aria-label="Geri">▼</button><span></span>
</div><div class="spdRow"><span>Hız</span><input id="gain" type="range" min="25" max="100" value="70"><b id="gainVal">%70</b></div></div>
</div><script>
const $=id=>document.getElementById(id);let timer=null,cf=0,ct=0,fails=0;
$('gain').oninput=e=>$('gainVal').textContent='%'+e.target.value;
async function send(c,p={}){try{await fetch('/api/cmd',{method:'POST',body:new URLSearchParams({c,...p}),signal:AbortSignal.timeout(1500)})}catch{}}
function sendJoy(){const g=+$('gain').value/100;send('joy',{f:(cf*g).toFixed(2),t:(ct*g).toFixed(2)})}
function startJoy(f,t,el){cf=f;ct=t;if(el)el.classList.add('on');sendJoy();if(timer)clearInterval(timer);timer=setInterval(sendJoy,120)}
function stopJoy(el){if(el)el.classList.remove('on');if(timer){clearInterval(timer);timer=null}cf=0;ct=0;send('joy',{f:0,t:0})}
document.querySelectorAll('[data-f]').forEach(b=>{
 const f=+b.dataset.f,t=+b.dataset.t;
 b.addEventListener('pointerdown',e=>{e.preventDefault();b.setPointerCapture(e.pointerId);startJoy(f,t,b)});
 b.addEventListener('pointerup',()=>stopJoy(b));
 b.addEventListener('pointercancel',()=>stopJoy(b));
 b.addEventListener('lostpointercapture',()=>stopJoy(b));
});
$('btnStart').onclick=()=>send('start');
$('btnStop').onclick=()=>{stopJoy();send('stop')};
$('btnCenter').onclick=()=>{stopJoy();send('cancel')};
async function poll(){try{const d=await(await fetch('/api/state',{cache:'no-store',signal:AbortSignal.timeout(1800)})).json();fails=0;
 const s=$('st');s.className='badge';
 if(!d.mpu){s.textContent='MPU Yok';s.classList.add('bad')}
 else if(d.state==2){s.textContent='Dengede';s.classList.add('ok')}
 else if(d.state==1){s.textContent='Dik Bekliyor';s.classList.add('warn')}
 else if(!d.gyroOk){s.textContent='Gyro Kalibre';s.classList.add('warn')}
 else s.textContent='Motor Kapalı';
 $('tilt').textContent=d.tilt.toFixed(1).replace('.',',');
 $('spd').textContent=Math.round(d.speed);
 $('ir').textContent=d.ir?d.ir.map(x=>x?'■':'·').join(' '):'—';
 $('bat').textContent=d.batV>=0?('Pil: '+d.batV.toFixed(2)+'V (%'+d.batPct+')'):'Pil: ADC yok';
 $('note').textContent=d.note||'';
}catch{if(++fails>2){$('st').textContent='Bağlantı Yok';$('st').className='badge bad'}}setTimeout(poll,150)}
poll();
</script></body></html>)HTML";

void sendCorsHeaders() {
  web.sendHeader("Access-Control-Allow-Origin", "*");
  web.sendHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  web.sendHeader("Access-Control-Allow-Headers", "Content-Type");
}

void sendOptionsOk() {
  sendCorsHeaders();
  web.send(204, "text/plain", "");
}

void sendState() {
  Telemetry t;
  portENTER_CRITICAL(&teleLock); t = tele; portEXIT_CRITICAL(&teleLock);
  char buf[1024];
  snprintf(buf, sizeof(buf),
           "{\"state\":%u,\"mpu\":%s,\"gyroOk\":%s,\"find\":%s,\"moving\":%s,\"joy\":%s,"
           "\"unsaved\":%s,\"pend\":%s,\"rev\":%lu,"
           "\"tilt\":%.3f,\"rate\":%.2f,\"acc\":%.2f,\"speed\":%.0f,\"accel\":%.0f,\"pos\":%.2f,\"agree\":%.2f,"
           "\"batV\":%.2f,\"batPct\":%d,\"ir\":[%s,%s,%s],"
           "\"hz\":%u,\"dt\":%.1f,\"i2c\":%lu,\"a\":[%.3f,%.3f,%.3f],\"g\":[%.2f,%.2f,%.2f],\"note\":\"%s\"}",
           (unsigned)t.state, t.mpu ? "true" : "false", t.gyroOk ? "true" : "false",
           t.finding ? "true" : "false", t.moving ? "true" : "false", t.joy ? "true" : "false",
           t.unsaved ? "true" : "false", t.savePending ? "true" : "false",
           (unsigned long)t.paramRev, t.tilt, t.rate, t.accAngle, t.speed, t.accel, t.posCm, t.agree,
           t.batV, (int)t.batPct,
           t.ir[0] ? "true" : "false", t.ir[1] ? "true" : "false", t.ir[2] ? "true" : "false",
           (unsigned)t.hz, t.maxDt, (unsigned long)t.i2cErrors,
           t.acc[0], t.acc[1], t.acc[2], t.gyro[0], t.gyro[1], t.gyro[2],
           t.note ? t.note : "");
  sendCorsHeaders();
  web.sendHeader("Cache-Control", "no-store");
  web.send(200, "application/json", buf);
}

void sendParams() {
  String j = "[";
  j.reserve(2400);
  char buf[128];
  for (int i = 0; i < A_COUNT; i++) {
    const Field& f = FIELDS[i];
    snprintf(buf, sizeof(buf), "%s[\"%s\",%.6g,%.6g,%.6g,%.6g,%d]", i ? "," : "", f.key, (double)P[i],
             (double)f.def, (double)f.lo, (double)f.hi, f.offOnly ? 1 : 0);
    j += buf;
  }
  j += "]";
  sendCorsHeaders();
  web.sendHeader("Cache-Control", "no-store");
  web.send(200, "application/json", j);
}

bool argNumber(const char* name, float& out) {
  const String s = web.arg(name);
  char* end = nullptr;
  out = strtof(s.c_str(), &end);
  return s.length() && end && *end == 0 && isfinite(out);
}

void receiveCmd() {
  sendCorsHeaders();
  const String c = web.arg("c");
  float v = 0, m = 0, f = 0, t = 0;
  bool ok = true;
  if (c == "start") ok = postCommand(C_START, 0, -1);
  else if (c == "stop") ok = postCommand(C_STOP, 0, -1);
  else if (c == "cancel") ok = postCommand(C_CANCEL, 0, -1);
  else if (c == "drive" && argNumber("v", v) && fabsf(v) <= 500) ok = postCommand(C_DRIVE, v, -1);
  else if (c == "turn" && argNumber("v", v) && fabsf(v) <= 3600) ok = postCommand(C_TURN, v, -1);
  else if (c == "joy" && argNumber("f", f) && argNumber("t", t)) ok = postCommand(C_JOY, f, -1, t);
  else if (c == "zero") ok = postCommand(C_ZERO, 0, -1);
  else if (c == "find") ok = postCommand(C_FIND, 0, -1);
  else if (c == "save") ok = postCommand(C_SAVE, 0, -1);
  else if (c == "load") ok = postCommand(C_LOAD, 0, -1);
  else if (c == "defaults") ok = postCommand(C_DEFAULTS, 0, -1);
  else if (c == "gyro") ok = postCommand(C_GYRO, 0, -1);
  else if (c == "dirtest") ok = postCommand(C_DIRTEST, 0, -1);
  else if (c == "motor" && argNumber("m", m) && argNumber("v", v) && (m == 1 || m == 2) && fabsf(v) == 1)
    ok = postCommand(C_MOTOR, v, (int)m);
  else if (c == "set" && argNumber("v", v)) {
    const String k = web.arg("k");
    int idx = -1;
    for (int i = 0; i < A_COUNT; i++) if (k == FIELDS[i].key) idx = i;
    if (idx < 0 || !validSetting(idx, v)) { web.send(400, "text/plain; charset=utf-8", "Gecersiz deger"); return; }
    ok = postCommand(C_SET, v, idx);
  } else { web.send(400, "text/plain; charset=utf-8", "Gecersiz komut"); return; }
  web.send(ok ? 200 : 503, "text/plain; charset=utf-8", ok ? "ok" : "Komut sirasi dolu, tekrar dene");
}

void registerWebRoutes() {
  web.on("/", HTTP_GET, [] { web.send_P(200, "text/html; charset=utf-8", PAGE); });
  web.on("/app", HTTP_GET, [] { web.send_P(200, "text/html; charset=utf-8", APP_PAGE); });
  web.on("/api/state", HTTP_GET, sendState);
  web.on("/api/state", HTTP_OPTIONS, sendOptionsOk);
  web.on("/api/params", HTTP_GET, sendParams);
  web.on("/api/params", HTTP_OPTIONS, sendOptionsOk);
  web.on("/api/cmd", HTTP_POST, receiveCmd);
  web.on("/api/cmd", HTTP_OPTIONS, sendOptionsOk);
  web.onNotFound([] {
    if (web.method() == HTTP_OPTIONS) { sendOptionsOk(); return; }
    web.send(404, "text/plain", "Yok");
  });
}

void webTask(void*) {
#if WIFI_USE_AP
  WiFi.mode(WIFI_AP);
  WiFi.setSleep(false);
  WiFi.softAP(AP_SSID, AP_PASSWORD);
  registerWebRoutes();
  web.begin();
  Serial.printf("AP modu hazir! Ag: %s  Sifre: %s\n", AP_SSID, AP_PASSWORD);
  Serial.printf("PID Paneli: http://%s/\nKumanda   : http://%s/app\n",
                WiFi.softAPIP().toString().c_str(), WiFi.softAPIP().toString().c_str());
  for (;;) {
    web.handleClient();
    vTaskDelay(pdMS_TO_TICKS(2));
  }
#else
  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);
  WiFi.setHostname(HOSTNAME);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  registerWebRoutes();
  web.begin();
  bool connected = false, otaReady = false, lostHandled = true;
  uint32_t lostAt = millis(), lastTry = millis();
  for (;;) {
    if (WiFi.status() == WL_CONNECTED) {
      if (!connected) {
        connected = true;
        Serial.printf("PID Paneli: http://%s/  Kumanda: http://%s/app  (veya http://%s.local/)\n",
                      WiFi.localIP().toString().c_str(), WiFi.localIP().toString().c_str(), HOSTNAME);
        if (!otaReady) {
          ArduinoOTA.setHostname(HOSTNAME);
          ArduinoOTA.setPassword(OTA_PASSWORD);
          ArduinoOTA.onStart([] { postCommand(C_STOP, 0, -1); vTaskDelay(pdMS_TO_TICKS(50)); });
          ArduinoOTA.begin();
          otaReady = true;
        }
      }
      web.handleClient();
      ArduinoOTA.handle();
      lastTry = millis();
    } else {
      if (connected) { connected = false; lostHandled = false; lostAt = millis(); postCommand(C_CANCEL, 0, -1); }
      if (!lostHandled && millis() - lostAt > 2000) {
        lostHandled = true;
        if (P[A_WIFISTOP] != 0) postCommand(C_STOP, 0, -1);
      }
      if (millis() - lastTry > 15000) {
        lastTry = millis();
        Serial.printf("Hotspot'a baglanilamadi (ag: %s, durum %d).\n", WIFI_SSID, (int)WiFi.status());
        WiFi.disconnect();
        vTaskDelay(pdMS_TO_TICKS(100));
        WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
      }
    }
    vTaskDelay(pdMS_TO_TICKS(2));
  }
#endif
}

// ===================== Seri monitor komutlari (115200) =====================
String serialBuf;
uint32_t serialTestM2At = 0;

void handleSerialLine(String line) {
  line.trim();
  if (!line.length()) return;
  Telemetry t;
  portENTER_CRITICAL(&teleLock); t = tele; portEXIT_CRITICAL(&teleLock);

  if (line == "a") {
    Serial.printf("egim=%.2f deg | hiz=%.1f deg/s | acc=%.2f deg | IR=[%d,%d,%d] | bat=%.2fV (%d%%)\n",
                  t.tilt, t.rate, t.accAngle, t.ir[0], t.ir[1], t.ir[2], t.batV, (int)t.batPct);
  } else if (line == "x") {
    if (t.state == ST_OFF) { postCommand(C_START, 0, -1); Serial.println("-> BASLA"); }
    else { postCommand(C_STOP, 0, -1); Serial.println("-> DUR"); }
  } else if (line == "s") {
    postCommand(C_ZERO, 0, -1);
    Serial.println("-> Su anki aci denge noktasi yapildi");
  } else if (line == "t") {
    postCommand(C_MOTOR, 1.0f, 1);
    serialTestM2At = millis() + 850;
    Serial.println("-> Motor testi: M1 (sag), sonra M2 (sol)");
  } else if (line == "save") {
    postCommand(C_SAVE, 0, -1);
    Serial.println("-> Kaydet komutu gonderildi");
  } else if (line == "?") {
    Serial.printf("kp=%.2f kd=%.2f kv=%.2f kx=%.2f offset=%.2f stepsRev=%.0f maxSpd=%.0f maxAcc=%.0f state=%u\n",
                  (double)P[A_KP], (double)P[A_KD], (double)P[A_KV], (double)P[A_KX],
                  (double)P[A_OFFSET], (double)P[A_STEPS], (double)P[A_MAXSPEED], (double)P[A_MAXACCEL],
                  (unsigned)t.state);
  } else {
    int sp = line.indexOf(' ');
    if (sp > 0) {
      String k = line.substring(0, sp);
      String vStr = line.substring(sp + 1);
      vStr.trim();
      vStr.replace(',', '.');
      char* end = nullptr;
      float val = strtof(vStr.c_str(), &end);
      if (end && *end == 0 && isfinite(val)) {
        int idx = -1;
        if (k == "kp") idx = A_KP;
        else if (k == "kd") idx = A_KD;
        else if (k == "kv") idx = A_KV;
        else if (k == "kx") idx = A_KX;
        if (idx >= 0) {
          postCommand(C_SET, val, idx);
          Serial.printf("-> %s = %.3f\n", k.c_str(), val);
          return;
        }
      }
    }
    Serial.println("Komutlar: a | x | s | t | ? | kp <v> | kd <v> | kv <v> | kx <v> | save");
  }
}

void pollSerial() {
  if (serialTestM2At && (int32_t)(millis() - serialTestM2At) >= 0) {
    serialTestM2At = 0;
    postCommand(C_MOTOR, 1.0f, 2);
  }
  while (Serial.available()) {
    char ch = (char)Serial.read();
    if (ch == '\r') continue;
    if (ch == '\n') {
      handleSerialLine(serialBuf);
      serialBuf = "";
    } else if (serialBuf.length() < 64) {
      serialBuf += ch;
    }
  }
}

// ===================== Ana program =====================
void setup() {
  pinMode(DIR1, OUTPUT); pinMode(STEP1, OUTPUT);
  pinMode(DIR2, OUTPUT); pinMode(STEP2, OUTPUT);
  digitalWrite(STEP1, LOW); digitalWrite(STEP2, LOW);

  pinMode(IR_LEFT_PIN, INPUT);
  pinMode(IR_RIGHT_PIN, INPUT);
  pinMode(IR_MID_PIN, INPUT_PULLUP);
  if (BAT_ADC_PIN >= 0) pinMode(BAT_ADC_PIN, INPUT);

  Serial.begin(115200);
  delay(200);
  Serial.println("\nDengeKontrol_CDTP - motorlar kapali, sistem baslatiliyor...");
  Serial.println("Seri komutlar: a | x | s | t | ? | kp/kd/kv/kx <deger> | save");

  loadSettings();
  applyMotorDirections();
  cmdQueue = xQueueCreate(48, sizeof(Command));
  startStepTimer();
  xTaskCreatePinnedToCore(controlTask, "denge", 6144, nullptr, 5, nullptr, 1);
  xTaskCreatePinnedToCore(webTask, "web", 8192, nullptr, 1, nullptr, 0);
}

uint32_t lastStatusMs = 0;
void loop() {
  pollSerial();
  const uint32_t now = millis();
  if (now - lastStatusMs >= 5000) {
    lastStatusMs = now;
#if WIFI_USE_AP
    Serial.printf("AP %s (%d cihaz) | http://%s/app | MPU %s | egim %.1f\n",
                  AP_SSID, WiFi.softAPgetStationNum(), WiFi.softAPIP().toString().c_str(),
                  mpuReady ? "calisiyor" : "YOK", tilt);
#else
    Serial.printf("Wi-Fi %s | Panel http://%s/ | MPU %s | egim %.1f\n",
                  WiFi.status() == WL_CONNECTED ? "bagli" : "YOK",
                  WiFi.localIP().toString().c_str(), mpuReady ? "calisiyor" : "YOK", tilt);
#endif
  }
  delay(10);
}
