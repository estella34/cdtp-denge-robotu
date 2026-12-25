// Her kalkista kalibrasyon: robot elde dik ve sabit tutulunca o aciyi denge noktasi yapar ve baslatir.
// Donanimdan bagimsizdir: benzetim/kalkis.cpp icinde de denenir. Acilar derece, sensorun ham acisi.
#pragma once
#include <math.h>
#include <stdint.h>

// Sarj plakasinda gerilim var mi? Temas ziplamasi ve motor gurultusu 0,3 sn suzulur.
struct SarjAlgi {
  bool ham = false; uint32_t degisim = 0;
  bool sarjda = false;                     // simdi gerilim var
  bool takili = false;                     // olcum kablosu var mi: bir kez gerilim gorunce anlasilir. Yoksa "bilinmiyor" denir
  void adim(uint32_t ms, bool var) {
    if (var != ham) { ham = var; degisim = ms; }
    if (ham != sarjda && ms - degisim >= 300) { sarjda = ham; if (sarjda) takili = true; }
  }
};

struct Kalkis {
  static constexpr float SINIR = 8;        // kayitli denge noktasindan en cok bu kadar uzakta baslar
  static constexpr float YAKIN = 3;        // bu kadar yakinsa kayitli (surerken ogrenilmis) deger daha dogrudur, o kullanilir
  static constexpr float EL = 2.0f;        // bir saniyede bundan cok oynarsa sabit tutulmuyor
  static constexpr float YER = 0.07f;      // bundan az oynarsa elde degil, bir yere yasli duruyor
  static constexpr uint32_t SURE = 1000;

  uint32_t bas = 0; int n = 0; float enAz = 0, enCok = 0, top = 0;
  float yer = NAN;                         // yaslandigi yerdeki aci
  bool yerde = false;

  void sifirla() { n = 0; yer = NAN; yerde = false; }

  // true: basla, denge noktasi "yeni". yazi: kullaniciya soylenecek (degismediyse dokunulmaz).
  bool adim(uint32_t ms, float aci, float kayitli, float& yeni, const char*& yazi) {
    if (!n) { bas = ms; enAz = enCok = aci; top = 0; }
    enAz = fminf(enAz, aci); enCok = fmaxf(enCok, aci); top += aci; n++;
    if (enCok - enAz > EL) { n = 0; yerde = false; return false; }
    if (ms - bas < SURE) return false;
    const float ort = top / n, oynama = enCok - enAz;
    n = 0;
    // Iki tekerin ustunde kendi kendine dik duramaz: hic oynamiyor ve denge noktasinda degilse yaslanmistir.
    if (oynama < YER && fabsf(ort - kayitli) > 2) { yer = ort; yerde = true; return false; }
    yerde = false;
    if (!isnan(yer) && fabsf(ort - yer) < 2.5f) return false;      // yaslandigi yerde sarsildi, kaldirilmadi
    if (fabsf(ort - kayitli) > SINIR) {
      if (fabsf(ort - kayitli) < 30) yazi = "Dik duruyorsa denge noktasi cok kaymis: Dik tutup kalibre et";
      return false;
    }
    yeni = fabsf(ort - kayitli) > YAKIN ? ort : kayitli;
    return true;
  }
};
