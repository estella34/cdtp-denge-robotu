// Sarj istasyonuna kendi kendine yanasma. Donanimdan bagimsizdir: ayni dosya benzetim/yanasma.cpp icinde de denenir.
// Robotta 2 alici var: biri dumduz karsiya, biri 40 derece sola bakar (vericileri bantli). Istasyonun IR'lari surekli yanar.
//   TARA : once durulur (kayarken donerse istasyona carpiyordu), sonra yerinde yavasca doner. Orta alicinin istasyonu gormeye
//          basladigi ve biraktigi iki aciyi bulur; istasyon ikisinin tam ortasindadir. Iki kenar da bulununca donmeyi birakir.
//          Orta hic gormezse sol alici kullanilir (gordugu yonun 40 derece solu).
//   DON  : o yone doner.   ILERI: yavas gider; 9 cm'de bir ya da istasyonu kaybedince yeniden tarar.
//   KONTROL: istasyona degdigi an motorlar kilitlenir, miknatis robotu tutar. (Dengede kalmaya calisirsa ileri geri oynayip
//          kendini miknatistan koparir.) 2 saniye tutmazsa dengeye doner ve yeniden dener, en cok 6 kez.
// Aci: + = sag, derece. Yol: + = ileri, cm.
#pragma once
#include <math.h>
#include <stdint.h>

struct Yanasma {
  enum Asama : uint8_t { KAPALI, TARA, DON, ILERI, YASLAN, KONTROL };
  enum Son : uint8_t { SURUYOR, OLDU, OLMADI, MOTOR_DUR, DENGEYE_DON };
  struct Giris { uint32_t ms; bool on, yan; float yon, yol, geride, egim; };   // geride: istenen yerin kac cm gerisinde
  struct Cikis { float hiz = 0, donus = 0; Son son = SURUYOR; const char* yazi = nullptr; };

  static constexpr float YAN = 40, TARA_ILK = 80, TARA_SONRA = 50, TARA_HIZ = 35, KAYIP = 14;
  static constexpr float HIZ = 6, ADIM = 9, EN_UZAK = 60, DEGDI = 1.0f, SARSINTI = 1.5f;
  static constexpr int DENEME = 6;
  static constexpr float EGIK = 1.0f, GERI = -4, ONE = 22;
  static constexpr uint32_t SURE = 60000;

  Asama asama = KAPALI;
  uint32_t basMs = 0, asamaMs = 0, degMs = 0, sonMs = 0;
  float orta = 0, genis = 0, hedef = 0, yolBas = 0, yolAdim = 0, sonHedef = 0;
  float gTaban = 0, eTaban = 0, yolSon = 0, teker = 0, enIleri = 0; int deneme = 0;
  uint8_t yon = 0, tur = 0, bosTur = 0;
  bool durulsun = false; uint32_t sakinMs = 0, gorMs = 0;
  // Her alici icin suzulmus okuma ve istasyonu gordugu en kucuk / en buyuk aci. 0: sol yan, 1: orta
  float suz[2] = {0, 0}, enAz[2], enCok[2]; bool gordu[2] = {false, false};
  float ilk = 0;

  bool calisiyor() const { return asama != KAPALI; }
  void iptal() { asama = KAPALI; }
  void basla(const Giris& g) { basMs = g.ms; yolBas = g.yol; tur = bosTur = 0; sonMs = g.ms; yolSon = g.yol; teker = 0; deneme = 0; durulsun = true; sakinMs = 0; taramayaGec(g, g.yon, TARA_ILK); }

  void gec(Asama a, uint32_t ms) { asama = a; asamaMs = ms; degMs = 0; }
  void taramayaGec(const Giris& g, float o, float gen) {
    gec(TARA, g.ms); orta = o; genis = gen; yon = 0; ilk = g.yon;
    for (int k = 0; k < 2; k++) { suz[k] = 0; gordu[k] = false; enAz[k] = enCok[k] = 0; }
  }
  static float sinir(float v, float s) { return v > s ? s : v < -s ? -s : v; }
  float don(float h, float simdi, float enCok) const { return sinir(3.0f * (h - simdi), enCok); }

  void yaz(const Giris& g, float gecen) {
    for (int k = 0; k < 2; k++) {
      suz[k] += ((k ? g.on : g.yan) - suz[k]) * gecen / (0.08f + gecen);     // tek tuk hatali okuma sayilmaz
      if (suz[k] < 0.5f) continue;
      if (!gordu[k]) { gordu[k] = true; enAz[k] = enCok[k] = g.yon; }
      enAz[k] = fminf(enAz[k], g.yon); enCok[k] = fmaxf(enCok[k], g.yon);
    }
  }

  Cikis adim(const Giris& g) {
    Cikis c;
    if (asama == KAPALI) return c;
    const float gecen = fminf(fmaxf((g.ms - sonMs) * 1e-3f, 0.001f), 0.1f);
    teker += ((g.yol - yolSon) / gecen - teker) * gecen / (0.15f + gecen);   // cm/sn
    yolSon = g.yol;
    if (asama != KONTROL && g.ms - basMs > SURE) { iptal(); c.son = OLMADI; c.yazi = "Sarja gitme 60 saniyede bitmedi, durdu"; return c; }
    switch (asama) {
      case TARA: {
        if (durulsun) {
          c.yazi = "Robot duruluyor";
          if (fabsf(teker) > 3 || fabsf(g.geride) > 6) sakinMs = g.ms;
          if (!sakinMs) sakinMs = g.ms;
          if (g.ms - basMs > 9000) { iptal(); c.son = OLMADI; c.yazi = "Robot sabit duramadi: once dengesini ayarla"; break; }
          if (g.ms - basMs < 1000 || g.ms - sakinMs < 800) break;
          durulsun = false; orta = ilk = g.yon;
        }
        yaz(g, gecen);
        c.yazi = "Istasyon araniyor";
        if (yon == 0) {
          c.donus = TARA_HIZ;
          const bool sagKenar = gordu[1] && g.yon - enCok[1] > KAYIP;
          if (sagKenar && enAz[1] - ilk > KAYIP) bitir(g, c);        // iki kenar da bu geciste goruldu
          else if (sagKenar || g.yon >= orta + genis) yon = 1;
        } else {
          c.donus = -TARA_HIZ;
          if ((gordu[1] && enAz[1] - g.yon > KAYIP) || g.yon <= orta - genis) bitir(g, c);
        }
        break;
      }
      case DON:
        c.donus = don(hedef, g.yon, 60);
        if (fabsf(hedef - g.yon) < 3 && g.ms - asamaMs > 400) { gec(ILERI, g.ms); yolAdim = g.yol; gorMs = g.ms; gTaban = g.geride; eTaban = g.egim; }
        c.yazi = "Istasyona donuyor";
        break;
      case ILERI: {
        yaz(g, gecen);
        if (suz[1] > 0.3f) gorMs = g.ms;
        c.hiz = HIZ; c.donus = don(hedef, g.yon, 30);
        c.yazi = "Istasyona gidiyor";
        const bool kalkis = g.ms - asamaMs < 1200;
        const float yavas = kalkis ? 0.2f : 1.2f;                 // kalkista cabuk, sonra yavas izler
        if (kalkis || g.geride - gTaban < 0.7f) { gTaban += (g.geride - gTaban) * gecen / yavas; eTaban += (g.egim - eTaban) * gecen / yavas; }
        // Degince tekerler yavaslar ve robot istenen yerin gerisinde kalir.
        if (!kalkis && teker < 0.35f * HIZ) { if (!degMs) degMs = g.ms | 1; } else degMs = 0;
        const bool sarsildi = !kalkis && fabsf(g.egim - eTaban) > SARSINTI;
        if (sarsildi || (degMs && g.ms - degMs > (g.geride - gTaban > DEGDI ? 80u : 700u))) {
          gec(YASLAN, g.ms); enIleri = g.yol; break;
        }
        if (g.yol - yolBas > EN_UZAK) { iptal(); c.hiz = c.donus = 0; c.son = OLMADI; c.yazi = "60 cm gidildi, istasyona degmedi"; break; }
        if (tur < 3 && (g.yol - yolAdim > ADIM || (g.yol - yolAdim > 2 && g.ms - gorMs > 700))) taramayaGec(g, hedef, TARA_SONRA);
        break;
      }
      case YASLAN: {
        c.hiz = 4; c.yazi = "Istasyona degdi, yaslaniyor";
        enIleri = fmaxf(enIleri, g.yol);
        const float e = g.egim - eTaban;
        if (e > EGIK && e < 9 && g.yol > enIleri - 3) { gec(KONTROL, g.ms); c.hiz = 0; c.son = MOTOR_DUR; c.yazi = "Istasyona yaslandi, motorlar durdu"; }
        else if (g.ms - asamaMs > 8000) { iptal(); c.hiz = 0; c.son = OLMADI; c.yazi = "Istasyona yaslanamadi, dengede bekliyor"; }
        break;
      }
      case KONTROL: {
        const float e = g.egim - eTaban;
        if (e < GERI || e > ONE) {
          if (++deneme >= DENEME) { iptal(); c.yazi = "Istasyona tutunamadi, dengede bekliyor"; }
          else { gec(ILERI, g.ms); yolAdim = g.yol; c.yazi = "Tutmadi, yeniden deniyor"; }
          c.son = DENGEYE_DON;
        } else if (g.ms - asamaMs > 2000) { iptal(); c.son = OLDU; c.yazi = "Istasyona yerlesti. Lamba yaniyorsa sarj oluyor"; }
        break;
      }
      default: break;
    }
    sonMs = g.ms;
    return c;
  }

  void bitir(const Giris& g, Cikis& c) {
    c.donus = 0;
    if (tur == 0 && gordu[1] && enCok[1] - enAz[1] > 1.85f * TARA_ILK) {
      iptal(); c.son = OLMADI; c.yazi = "Orta IR hep yaniyor: ayarini kis"; return;
    }
    if (!gordu[0] && !gordu[1]) {
      if (tur == 0 || ++bosTur > 1) { iptal(); c.son = OLMADI; c.yazi = "Istasyon bulunamadi: IR'lari ve istasyonun elektrigini kontrol et"; return; }
      hedef = sonHedef;                             // arada goremedi: bildigi yone bir adim daha
    } else {
      bosTur = 0;
      const float b = gordu[1] ? (enAz[1] + enCok[1]) / 2 : (enAz[0] + enCok[0]) / 2 - YAN;
      hedef = orta + sinir(b - orta, tur == 0 ? 100 : 40);
    }
    sonHedef = hedef; tur++;
    gec(DON, g.ms);
  }
};
