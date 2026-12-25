#pragma once

#include <stdint.h>

#include "gesture.h"

namespace cdtp {

enum class TeachingStatus : uint8_t {
    Inactive, Waiting, Capturing, RetryPose, RetryStill, RetryImu, RetrySave, Done
};

constexpr unsigned kTeachingSteps = sizeof(kTeachingOrder) / sizeof(kTeachingOrder[0]);

constexpr uint8_t kProtocolMagic = 0xC7;
// Version 2 adds proportional speed and turn. Version 1 carried only the command.
// Entegre surum 3: sona eldivenin durumu eklendi (GloveState). Eldiven ve robot birlikte yuklenmeli.
constexpr uint8_t kProtocolVersion = 3;
constexpr uint8_t kPacketSize = 14;
constexpr uint32_t kSendIntervalMs = 40;
constexpr uint32_t kLinkTimeoutMs = 300;

// Eldivenin durumu, uygulamada kullaniciya ne yapacagini soylemek icin.
// Ogretme: +0 DUR, +1 ILERI, +2 SAG durusu.
enum GloveState : uint8_t {
  kReady = 0, kNeedsNeutral = 1, kMeasuring = 2, kReturnNeutral = 3, kSensorFault = 4,
  kTeachWait = 10, kTeachMeasure = 20, kTeachRetry = 30
};

// command is the dominant direction of the drive, kept for logs and the
// four-direction acceptance test. speed and turn are -100..100.
struct CommandFrame {
  uint8_t command;
  int8_t speed;
  int8_t turn;
  uint32_t sequence;
  uint32_t sender_ms;
  uint8_t state = kReady;
};

inline bool validDrive(uint8_t command, int speed, int turn) {
  return speed >= -100 && speed <= 100 && turn >= -100 && turn <= 100 &&
         command == static_cast<uint8_t>(TiltDriver::dominant(
                        {static_cast<int8_t>(speed), static_cast<int8_t>(turn)}));
}

inline void writeUint32(uint8_t* bytes, uint32_t value) {
  for (uint8_t i = 0; i < 4; ++i) {
    bytes[i] = static_cast<uint8_t>(value >> (i * 8));
  }
}

inline uint32_t readUint32(const uint8_t* bytes) {
  uint32_t value = 0;
  for (uint8_t i = 0; i < 4; ++i) {
    value |= static_cast<uint32_t>(bytes[i]) << (i * 8);
  }
  return value;
}

inline void encodeFrame(const CommandFrame& frame, uint8_t* bytes) {
  bytes[0] = kProtocolMagic;
  bytes[1] = kProtocolVersion;
  bytes[2] = frame.command;
  bytes[3] = static_cast<uint8_t>(frame.speed);
  bytes[4] = static_cast<uint8_t>(frame.turn);
  writeUint32(bytes + 5, frame.sequence);
  writeUint32(bytes + 9, frame.sender_ms);
  bytes[13] = frame.state;
}

inline bool decodeFrame(const uint8_t* bytes, int size, CommandFrame& frame) {
  if (!bytes || size != kPacketSize || bytes[0] != kProtocolMagic ||
      bytes[1] != kProtocolVersion) {
    return false;
  }
  const int8_t speed = static_cast<int8_t>(bytes[3]);
  const int8_t turn = static_cast<int8_t>(bytes[4]);
  if (!validDrive(bytes[2], speed, turn)) {
    return false;
  }

  frame = {bytes[2], speed, turn, readUint32(bytes + 5), readUint32(bytes + 9), bytes[13]};
  return true;
}

inline bool isNewerSequence(uint32_t sequence, uint32_t previous) {
  const uint32_t delta = sequence - previous;
  return delta != 0 && delta < UINT32_C(0x80000000);
}

}  // namespace cdtp
