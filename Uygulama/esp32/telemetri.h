// Robotun durumunu telefona gonderir. Denge kodunun YANINA konur, denge hesabina dokunmaz.
//   1) Bu dosyayi robot .ino'sunun klasorune koy, en uste:  #include "telemetri.h"
//   2) setup() sonuna:                                      telemetriBasla();
//   3) loop() icinde aci hesaplandiktan sonra:              telemetri(aci, dengede);
//      aci: derece, robot DENGEDEYKEN 0 olacak sekilde (olculen aci - denge acisi), + = one egik
// Telefon "CDTP-Robot" Wi-Fi'ina baglanir ve http://192.168.4.1/durum adresini okur.
// Sunucu cekirdek 0'da ayri gorevde calisir; loop() cekirdek 1'de kalir, telefon kopsa da denge surer.
#pragma once
#include <WiFi.h>
#include <WebServer.h>
#ifndef TEL_AD
#define TEL_AD "CDTP-Robot"
#endif
#ifndef TEL_SIFRE
#define TEL_SIFRE "cdtp-robot"       // en az 8 harf; ekipce degistirin
#endif
#ifndef TEL_KANAL
#define TEL_KANAL 1                  // eldiven ESP-NOW ile AYNI kanalda olmali
#endif
// Pil ve sarj baglantisi henuz robotta yok: -1 = yok, uygulama "bilinmiyor" yazar (uydurma deger gondermez).
#ifndef TEL_PIL_PIN
#define TEL_PIL_PIN -1               // yalniz ADC1 (32-39); Wi-Fi acikken ADC2 olcmez. Pil DOGRUDAN baglanmaz, gerilim bolucu sart
#endif
#ifndef TEL_PIL_ORAN
#define TEL_PIL_ORAN 5.7f            // (47k + 10k) / 10k -> 12,6 V pinde 2,2 V olur
#endif
#ifndef TEL_SARJ_PIN
#define TEL_SARJ_PIN -1              // sarj devresinin CHG/STAT ucu
#endif
#ifndef TEL_SARJ_AKTIF
#define TEL_SARJ_AKTIF LOW
#endif
static WebServer telSunucu(80);
static volatile float telAci = 0; static volatile bool telDenge = false;
static inline void telemetri(float aci, bool dengede) { telAci = aci; telDenge = dengede; }
static void telDurum() {
  char pil[12] = "null"; const char *sarj = "null";
#if TEL_PIL_PIN >= 0
  uint32_t mv = 0; for (int i = 0; i < 8; i++) mv += analogReadMilliVolts(TEL_PIL_PIN);
  snprintf(pil, sizeof pil, "%.2f", mv / 8000.0f * TEL_PIL_ORAN);
#endif
#if TEL_SARJ_PIN >= 0
  sarj = digitalRead(TEL_SARJ_PIN) == TEL_SARJ_AKTIF ? "true" : "false";
#endif
  char b[160]; snprintf(b, sizeof b, "{\"v\":1,\"ms\":%lu,\"egim\":%.2f,\"dengede\":%s,\"pil\":%s,\"sarj\":%s}", (unsigned long)millis(), (float)telAci, telDenge ? "true" : "false", pil, sarj);
  telSunucu.send(200, "application/json", b);
}
static void telGorev(void *) { for (;;) { telSunucu.handleClient(); vTaskDelay(pdMS_TO_TICKS(5)); } }
static void telemetriBasla() {
#if TEL_SARJ_PIN >= 0
  pinMode(TEL_SARJ_PIN, INPUT_PULLUP);
#endif
  WiFi.mode(WIFI_AP_STA); WiFi.softAP(TEL_AD, TEL_SIFRE, TEL_KANAL);
  telSunucu.on("/durum", telDurum); telSunucu.begin();
  xTaskCreatePinnedToCore(telGorev, "telemetri", 6144, nullptr, 1, nullptr, 0);
}
