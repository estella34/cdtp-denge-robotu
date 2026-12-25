// GPIO26/27 uzerindeki voltaji olcer (STEP/DIR baglantisi kontrolu). Seri: 115200.
const int P[] = {26, 27, 32, 33};
void setup() {
  Serial.begin(115200); delay(500);
  Serial.println("\nPIN OLCUM");
  for (int k = 0; k < 4; k++) {
    int p = P[k];
    pinMode(p, INPUT);          delay(20); int bos = analogReadMilliVolts(p);
    pinMode(p, INPUT_PULLDOWN); delay(20); int asagi = analogReadMilliVolts(p);
    pinMode(p, INPUT_PULLUP);   delay(20); int yukari = analogReadMilliVolts(p);
    pinMode(p, INPUT);
    Serial.printf("GPIO%d  bos=%4d mV  asagi_cekili=%4d mV  yukari_cekili=%4d mV\n", p, bos, asagi, yukari);
  }
}
void loop() {}
