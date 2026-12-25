#pragma once
// Entegre: el saga yatinca bilek biraz geriye kacar. Kucuk bilesen buyugun yarisindan azsa yok sayilir,
// ustunde yumusakca acilir; tam capraz egim oldugu gibi kalir.
#include <stdlib.h>
#include "gesture.h"

// Az egimde yavas ve ince, cok egimde tam hiz.
inline int egri(int v) { const float u = v / 100.0f; return static_cast<int>(100.0f * (0.5f * u + 0.5f * u * u * u) + 0.5f); }

inline cdtp::Drive suz(cdtp::Drive d) {
  int hiz = abs(d.speed), donus = abs(d.turn);
  if (hiz >= donus) donus = donus * 2 > hiz ? donus * 2 - hiz : 0;
  else hiz = hiz * 2 > donus ? hiz * 2 - donus : 0;
  hiz = egri(hiz); donus = egri(donus);
  return {static_cast<int8_t>(d.speed < 0 ? -hiz : hiz), static_cast<int8_t>(d.turn < 0 ? -donus : donus)};
}
