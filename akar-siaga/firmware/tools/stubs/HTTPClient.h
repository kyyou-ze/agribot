#pragma once
#include <Arduino.h>
class HTTPClient {
 public:
  bool begin(WiFiClient&, const String&) { return true; }
  void setTimeout(int) {} void addHeader(const String&, const String&) {}
  int POST(const String&) { return 200; } String getString() { return String(); } void end() {}
};
