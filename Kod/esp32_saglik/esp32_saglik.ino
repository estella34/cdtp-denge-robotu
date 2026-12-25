// CDTP - ESP32 saglik testi. Hicbir kablo takili olmamali, sadece USB.
// 1) Karttaki mavi isik (GPIO2) yanip soner.
// 2) Her pin icin: ic direncle once 3,3 V'a cekilir (1 okunmali), sonra GND'ye cekilir (0 okunmali).
//    Ikisinden biri tutmazsa o pin yanmis ya da kisa devre olabilir.
// Seri Monitor: 115200 baud.

const int PINLER[] = {4, 5, 13, 14, 16, 17, 18, 19, 21, 22, 23, 25, 26, 27, 32, 33};
const int N = sizeof(PINLER) / sizeof(PINLER[0]);

void pinTesti() {
  int bozuk = 0;
  Serial.println("\n--- Pin testi ---");
  for (int i = 0; i < N; i++) {
    int p = PINLER[i];
    pinMode(p, INPUT_PULLUP);   delay(5); int yukari = digitalRead(p);
    pinMode(p, INPUT_PULLDOWN); delay(5); int asagi  = digitalRead(p);
    pinMode(p, INPUT);
    bool ok = (yukari == 1 && asagi == 0);
    if (!ok) bozuk++;
    Serial.printf("GPIO%-2d  yukari=%d asagi=%d  %s\n", p, yukari, asagi, ok ? "TAMAM" : "SORUNLU");
  }
  Serial.printf("SONUC: %d pinden %d tanesi sorunlu\n", N, bozuk);
}

void setup() {
  Serial.begin(115200);
  delay(500);
  Serial.println("\nESP32 SAGLIK TESTI BASLADI");
  Serial.printf("Cip: %s rev%d, %d cekirdek, %d MHz\n", ESP.getChipModel(), ESP.getChipRevision(), ESP.getChipCores(), ESP.getCpuFreqMHz());
  pinMode(2, OUTPUT);
  pinTesti();
}

void loop() {
  digitalWrite(2, HIGH); delay(500);
  digitalWrite(2, LOW);  delay(500);
  static int n = 0;
  if (++n % 10 == 0) Serial.printf("calisiyor, %d saniye\n", n);
}
