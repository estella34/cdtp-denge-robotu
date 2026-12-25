// Eldivenden gelen komutlar (ESP-NOW). Paket bicimi protocol.h'de, eldiven koduyla AYNI dosya.
// Surum 3: ekibin surum 2 paketi + eldivenin durumu (ekibin proportional-drive-fusion / glove-2-support dali): hiz ve donus -100..100, elin egimine gore.
// Kurallar eldiven ekibinin alici koduyla ayni: once DUR gelmeden hareket yok, 300 ms paket gelmezse DUR.
#pragma once
#include <stdint.h>
#include <string.h>
#include "protocol.h"

enum : uint8_t { E_DUR = 0, E_ILERI = 1, E_GERI = 2, E_SOL = 3, E_SAG = 4 };
struct EldivenPaket { cdtp::CommandFrame kare; uint32_t geldi; uint8_t mac[6]; };

struct EldivenAlici {
  uint8_t mac[6] = {0, 0, 0, 0, 0, 0};   // hepsi 0 = henuz eslesmedi, ilk gecerli eldiven kabul edilir
  bool bagli = false, macYeni = false;
  uint32_t sonSira = 0, sonMs = 0;
  uint8_t komut = E_DUR;
  int8_t hiz = 0, donus = 0;             // ileri + / saga +
  uint8_t durum = 0;                     // cdtp::GloveState
  void dur() { komut = E_DUR; hiz = donus = 0; }

  bool eslesti() const { for (uint8_t b : mac) if (b) return true; return false; }
  void unut() { memset(mac, 0, 6); bagli = false; dur(); macYeni = true; }
  void sureBak(uint32_t simdi) {
    if (bagli && (int32_t)(simdi - sonMs) >= (int32_t)cdtp::kLinkTimeoutMs) { bagli = false; dur(); }
  }
  void al(const EldivenPaket& p, uint32_t simdi) {
    if (simdi - p.geldi >= cdtp::kLinkTimeoutMs) return;
    if (eslesti()) { if (memcmp(mac, p.mac, 6) != 0) return; }
    else { memcpy(mac, p.mac, 6); macYeni = true; }
    sureBak(p.geldi);
    if (!bagli) {
      if (p.kare.command != E_DUR) return;   // baglanti kurulurken el notr durmali
      bagli = true;
    } else if (!cdtp::isNewerSequence(p.kare.sequence, sonSira)) return;
    durum = p.kare.state;
    sonSira = p.kare.sequence; sonMs = p.geldi; komut = p.kare.command; hiz = p.kare.speed; donus = p.kare.turn;
  }
};
