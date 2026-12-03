#pragma once
#include <Arduino.h>
class WiFiUDP {
 public:
  void begin(int) {} int parsePacket() { return 0; } int read(char*, int) { return 0; }
  IPAddress remoteIP() { return IPAddress(); } int remotePort() { return 0; }
  int beginPacket(IPAddress, uint16_t) { return 1; } size_t print(const String&) { return 0; } int endPacket() { return 1; }
};
