// Voltaj olcer takilana kadar pil yuzdesi TAHMINI: calisma ve sarj suresinden hesaplanir, olcum degildir.
// Uygulama "~%80, sarj durumu" diye gosterir. BAT_ADC_PIN baglaninca kullanilmaz, gercek voltaj gosterilir.
// Robot anahtardan kapaliyken gecen sarj gorulemez: pil dolunca uygulamadan "Pil dolu"ya basilir.
#pragma once
#include <math.h>

struct PilTahmin {
  static constexpr float BOSALMA_SAAT = 2.5f;   // motorlara akim giderken doludan bosa. VARSAYIM, olculmedi
  static constexpr float DOLMA_SAAT = 3.0f;     // bostan doluya. VARSAYIM, olculmedi
  float yuzde = -1;                             // -1: "Pil dolu" hic denmedi, bilinmiyor
  void dolu() { yuzde = 100; }
  void adim(float dt, bool sarjda) {
    if (yuzde < 0) return;
    yuzde += dt / 36.0f * (sarjda ? 1 / DOLMA_SAAT : -1 / BOSALMA_SAAT);
    yuzde = fminf(100, fmaxf(0, yuzde));
  }
};
