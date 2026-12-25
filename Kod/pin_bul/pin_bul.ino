// Pin bulucu: surucu STEP/DIR kablolari hangi GPIO'da?
// Komutlar (115200):
//   c      -> aday pinleri pasif yokla (cikis vermeden): BOSTA / GND'ye bagli / 3V3'e bagli
//   pNN    -> NN pinine 2 sn adim darbesi ver (yalniz BOSTA cikan pine). Motor donerse o pin bir STEP.
//   dSS,DD -> SS (STEP) pininde donerken DD pinini her 1 sn'de degistir. Motor yon degistirirse DD o motorun DIR'i.
const int ADAY[] = {25, 26, 27, 14, 32, 33, 13, 12};   // planlanan 26/27/32/33 + kaymis olabilecek komsular
const int N = sizeof(ADAY)/sizeof(ADAY[0]);
const int BEKLE_US = 2000;

String durum(int p) {
  pinMode(p, INPUT_PULLUP);   delayMicroseconds(300); int u = digitalRead(p);
  pinMode(p, INPUT_PULLDOWN); delayMicroseconds(300); int d = digitalRead(p);
  pinMode(p, INPUT);
  if (u == 1 && d == 0) return "BOSTA (surucu girisi ya da bos)";
  if (u == 0 && d == 0) return "GND'YE BAGLI - surme!";
  if (u == 1 && d == 1) return "3V3'E BAGLI - surme!";
  return "garip";
}
bool bosta(int p) { return durum(p).startsWith("BOSTA"); }
void hepsiDusuk() { for (int i = 0; i < N; i++) if (bosta(ADAY[i])) { pinMode(ADAY[i], OUTPUT); digitalWrite(ADAY[i], LOW); } }

void adimla(int s, int ms, int dirPin) {
  unsigned long t0 = millis(), tDir = millis(); int yon = 0;
  while (millis() - t0 < (unsigned long)ms) {
    digitalWrite(s, HIGH); delayMicroseconds(5); digitalWrite(s, LOW); delayMicroseconds(BEKLE_US);
    if (dirPin >= 0 && millis() - tDir > 1000) { yon ^= 1; digitalWrite(dirPin, yon); tDir = millis(); }
  }
}

void setup() {
  Serial.begin(115200);
  for (int i = 0; i < N; i++) pinMode(ADAY[i], INPUT);
  delay(300); Serial.println("PIN_BUL hazir. c / pNN / dSS,DD");
}

void loop() {
  if (!Serial.available()) return;
  String k = Serial.readStringUntil('\n'); k.trim();
  if (k == "c") {
    for (int i = 0; i < N; i++) { Serial.print("GPIO "); Serial.print(ADAY[i]); Serial.print(": "); Serial.println(durum(ADAY[i])); }
  } else if (k.startsWith("p")) {
    int p = k.substring(1).toInt();
    if (!bosta(p)) { Serial.println("RED: pin bosta degil"); return; }
    hepsiDusuk(); pinMode(p, OUTPUT);
    Serial.print("GPIO "); Serial.print(p); Serial.println(" adimliyor (2 sn)");
    adimla(p, 2000, -1); hepsiDusuk(); Serial.println("bitti");
  } else if (k.startsWith("d")) {
    int v = k.indexOf(','); int s = k.substring(1, v).toInt(), d = k.substring(v+1).toInt();
    if (!bosta(s) || !bosta(d)) { Serial.println("RED: pin bosta degil"); return; }
    hepsiDusuk(); pinMode(s, OUTPUT); pinMode(d, OUTPUT);
    Serial.print("STEP "); Serial.print(s); Serial.print(" / yon pini "); Serial.print(d); Serial.println(" (4 sn, her sn yon degisir)");
    adimla(s, 4000, d); hepsiDusuk(); Serial.println("bitti");
  }
}
