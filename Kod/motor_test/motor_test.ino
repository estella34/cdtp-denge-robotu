// CDTP - Step motor deneme programi (ESP32 + A4988 / DRV8825)
// Kutuphane gerekmez. Seri Monitor: 115200 baud, "Satir sonu: Yeni satir".
//
// Komutlar:
//   s  -> SAG motor 1 tur ileri, 1 tur geri
//   l  -> SOL motor 1 tur ileri, 1 tur geri
//   d  -> SAG motor durmadan doner (en fazla 2 dakika, sonra kendi durur)
//   f  -> SOL motor durmadan doner (en fazla 2 dakika)
//   y  -> SAG motor 5 sn bir yone, 5 sn obur yone, tekrar tekrar (en fazla 2 dk)
//   k  -> durdur / iki motoru da kapat
//
// ONCE ASAGIDAKI PIN NUMARALARINI ARKADASININ BAGLADIGI PINLERE GORE DUZELT.
// Kullanma: 0, 2, 12, 15 (acilisi bozar), 6-11 (flash), 34-39 (sadece giris).

const int SAG_STEP = 26;
const int SAG_DIR  = 27;
const int SOL_STEP = 32;
const int SOL_DIR  = 33;
const int EN_PIN   = -1;   // EN bos birakildi (sema boyle); baglarsan pin numarasini yaz, orn. 25

const int ADIM_TUR = 200;  // 17HS4401: 1,8 derece -> 200 adim/tur (MS pinleri bossa)
const int BEKLE_US = 2000; // adimlar arasi bekleme; kuculdukce hizlanir. Ilk denemede dokunma.

void motorKapat(bool kapali) {
  if (EN_PIN >= 0) digitalWrite(EN_PIN, kapali ? HIGH : LOW);  // EN: LOW = acik
}

void tur(int stepPin, int dirPin, bool ileri) {
  digitalWrite(dirPin, ileri ? HIGH : LOW);
  delayMicroseconds(5);
  for (int i = 0; i < ADIM_TUR; i++) {
    digitalWrite(stepPin, HIGH); delayMicroseconds(5);
    digitalWrite(stepPin, LOW);  delayMicroseconds(BEKLE_US);
  }
}

void dene(const char* ad, int stepPin, int dirPin) {
  Serial.printf("%s motor: 1 tur ileri...\n", ad);
  motorKapat(false);
  tur(stepPin, dirPin, true);
  delay(500);
  Serial.printf("%s motor: 1 tur geri...\n", ad);
  tur(stepPin, dirPin, false);
  Serial.println("Bitti. Motor yerine dondu mu? Titreyip donmuyorsa kablo cifti yanlis.");
}

int surekliStep = -1;          // -1: surekli donme kapali
unsigned long surekliBasla = 0;
int surekliDir = -1;           // yon degistirme modunda kullanilan DIR pini (-1: yon sabit)
bool yon = true;
unsigned long sonYonDegisim = 0;
int gecikme = BEKLE_US;         // yavas kalkis: 6000 us'den BEKLE_US'ye iner
const unsigned long YON_SURE_MS = 5000;
const unsigned long SUREKLI_MAX_MS = 120000;  // unutulursa motor isinmasin diye 2 dk sonra durur

void setup() {
  Serial.begin(115200);
  int pins[] = {SAG_STEP, SAG_DIR, SOL_STEP, SOL_DIR};
  for (int p : pins) { pinMode(p, OUTPUT); digitalWrite(p, LOW); }
  if (EN_PIN >= 0) pinMode(EN_PIN, OUTPUT);
  motorKapat(true);   // acilista motorlar kapali: isinmaz, guvenli
  delay(500);
  Serial.println("\nESP32 calisiyor. Komut: s/l = sag/sol 1 tur, d/f = sag/sol durmadan, k = dur");
}

void loop() {
  if (surekliStep >= 0) {
    digitalWrite(surekliStep, HIGH); delayMicroseconds(5);
    digitalWrite(surekliStep, LOW);  delayMicroseconds(gecikme);
    if (gecikme > BEKLE_US) gecikme -= 20;   // yavasca hizlan
    if (surekliDir >= 0 && millis() - sonYonDegisim > YON_SURE_MS) {
      yon = !yon; delay(150);               // kisa dur, sonra ters yone yavas kalk
      digitalWrite(surekliDir, yon ? HIGH : LOW);
      gecikme = 6000; sonYonDegisim = millis();
      Serial.println(yon ? "ileri" : "geri");
    }
    if (millis() - surekliBasla > SUREKLI_MAX_MS) { surekliStep = -1; surekliDir = -1; Serial.println("2 dakika doldu, durdu."); }
  }
  if (!Serial.available()) return;
  char c = Serial.read();
  if (c == 'd' || c == 'f') {
    surekliStep = (c == 'd') ? SAG_STEP : SOL_STEP; surekliDir = -1; gecikme = 6000;
    digitalWrite(c == 'd' ? SAG_DIR : SOL_DIR, HIGH);
    motorKapat(false); surekliBasla = millis();
    Serial.printf("%s motor durmadan donuyor. Durdurmak icin: k\n", c == 'd' ? "SAG" : "SOL");
    return;
  }
  if (c == 'y') {
    surekliStep = SAG_STEP; surekliDir = SAG_DIR; yon = true;
    digitalWrite(SAG_DIR, HIGH); gecikme = 6000;
    motorKapat(false); surekliBasla = sonYonDegisim = millis();
    Serial.println("SAG motor: 5 sn ileri, 5 sn geri. Durdurmak icin: k");
    return;
  }
  if (c == 'k') { surekliStep = -1; surekliDir = -1; }
  if (c == 's') dene("SAG", SAG_STEP, SAG_DIR);
  else if (c == 'l') dene("SOL", SOL_STEP, SOL_DIR);
  else if (c == 'k') { motorKapat(true); Serial.println("Motorlar kapali."); }
}
