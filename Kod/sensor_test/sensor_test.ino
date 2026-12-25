// Sensor testi: MPU6050 (SDA21/SCL22) ve IR (sol35, orta16, sag34). Seri 115200.
#include <Wire.h>
const int IR_SOL = 35, IR_ORTA = 16, IR_SAG = 34;
const uint8_t MPU = 0x68;
bool mpuOk = false;
uint8_t oku8(uint8_t r) { Wire.beginTransmission(MPU); Wire.write(r); Wire.endTransmission(false); Wire.requestFrom(MPU, (uint8_t)1); return Wire.available() ? Wire.read() : 0xFF; }
void setup() {
  Serial.begin(115200); delay(300);
  pinMode(IR_SOL, INPUT); pinMode(IR_SAG, INPUT); pinMode(IR_ORTA, INPUT_PULLUP);
  Wire.begin(21, 22);
  Serial.print("I2C tarama:");
  int n = 0; for (uint8_t a = 1; a < 127; a++) { Wire.beginTransmission(a); if (Wire.endTransmission() == 0) { Serial.printf(" 0x%02X", a); n++; } }
  Serial.println(n ? "" : " HICBIR CIHAZ YOK");
  uint8_t who = oku8(0x75); Serial.printf("MPU WHO_AM_I = 0x%02X\n", who);
  mpuOk = (who == 0x68 || who == 0x70 || who == 0x72 || who == 0x98);
  Wire.beginTransmission(MPU); Wire.write(0x6B); Wire.write(0); Wire.endTransmission();   // uyandir
}
void loop() {
  if (mpuOk) {
    Wire.beginTransmission(MPU); Wire.write(0x3B); Wire.endTransmission(false); Wire.requestFrom(MPU, (uint8_t)14);
    int16_t v[7]; for (int i = 0; i < 7; i++) v[i] = (Wire.read() << 8) | Wire.read();
    float ax = v[0] / 16384.0, ay = v[1] / 16384.0, az = v[2] / 16384.0;
    float pitchX = atan2(ay, az) * 57.3, pitchY = atan2(-ax, az) * 57.3;
    Serial.printf("ivme x=%.2f y=%.2f z=%.2f g | aci(x ekseni)=%.1f  aci(y ekseni)=%.1f | ", ax, ay, az, pitchX, pitchY);
  } else Serial.print("MPU YOK | ");
  Serial.printf("IR sol=%d orta=%d sag=%d (0=engel)\n", digitalRead(IR_SOL), digitalRead(IR_ORTA), digitalRead(IR_SAG));
  delay(500);
}
