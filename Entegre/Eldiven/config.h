#pragma once

#include <stdint.h>

namespace config {

// Robotun sabit adresi: DengeKontrol_CDTP.ino icindeki ROBOT_MAC ile AYNI.
constexpr uint8_t kPeerMac[6] = {0x02, 0xCD, 0x79, 0x00, 0x00, 0x01};
constexpr uint8_t kChannel = 6;

// ESP32-C3 SuperMini perfboard layout.
constexpr int kSdaPin = 5;
constexpr int kSclPin = 7;
constexpr int kCalibrationButtonPin = 6;
// Common-cathode RGB LED through 330 ohm resistors. Blue is not wired.
// Pins found on the board with tools/diagnostics/cdtp-pin-probe.
constexpr int kGreenLedPin = 3;
constexpr int kRedLedPin = 4;
constexpr uint8_t kImuAddress = 0x68;
// Accelerometer zero offset in raw counts (x, y, z) at +/-2 g, 16384 counts per g.
// This glove's 0x70 module has a large Z offset, about -0.72 g. Fitted
// 2026-12-14 from a recording with 90 degree tilts each way: with these values
// every still sample reads 0.99 to 1.01 g. Send 'r' for raw counts to refit
// after changing the module. A healthy module is near {0, 0, 0}.
// Each glove has its own IMU module, so its own constants. Build glove 2 with
// -DCDTP_GLOVE=2. Glove 2 (board 1C:DB:D4:D3:2B:F0) has blue, not red, on
// kRedLedPin, and its accelerometer offsets are not fitted yet: zero is a
// placeholder that reads 0.98 to 1.23 g at rest.
#ifndef CDTP_GLOVE
#define CDTP_GLOVE 2   // Entegre: elimizdeki 2. eldiven. 1. eldivene yuklerken 1 yap.
#endif
#if CDTP_GLOVE == 2
constexpr float kAccelOffsetCounts[3] = {0.0f, 0.0f, 0.0f};
#else
constexpr float kAccelOffsetCounts[3] = {425.0f, 3093.0f, -11796.0f};
#endif
// Gyroscope rate at rest in deg/s (x, y, z), from the same recording.
#if CDTP_GLOVE == 2
constexpr float kGyroBiasDps[3] = {0.59f, -0.15f, -1.51f};
#else
constexpr float kGyroBiasDps[3] = {4.29f, -1.75f, -1.81f};
#endif
// Entegre: ivme sensoru yalniz toplam ivme bu aralikta iken egimi duzeltir. 2. eldivenin sensoru ayarsiz,
// dururken bile 0,98-1,23 g okuyor: dar aralikta bazi el duruslarinda duzeltme hic calismiyor, aci kayiyordu.
#if CDTP_GLOVE == 2
constexpr float kAccelMinG = 0.75f, kAccelMaxG = 1.35f;
#else
constexpr float kAccelMinG = 0.85f, kAccelMaxG = 1.15f;
#endif
// How quickly the accelerometer corrects the gyroscope angle. Longer ignores
// hand motion better; shorter removes gyroscope drift faster.
constexpr float kFusionSeconds = 0.5f;
// An I2C read failure keeps the last good drive for this long before falling
// to DUR. Shorter than the receiver's 300 ms link timeout.
constexpr uint32_t kHoldRejectedMs = 240;

constexpr bool kSwapPitchRoll = false;
constexpr int kPitchSign = 1;
constexpr int kRollSign = 1;
// Proportional drive, in degrees from neutral along the forward and right axes.
constexpr float kDeadzoneDegrees = 10.0f;     // DUR inside this.
constexpr float kFullForwardDegrees = 38.0f;  // Full speed forward.
constexpr float kFullBackwardDegrees = 32.0f; // Full speed backward.
constexpr float kFullTurnDegrees = 38.0f;     // Full turn rate.

}  // namespace config
