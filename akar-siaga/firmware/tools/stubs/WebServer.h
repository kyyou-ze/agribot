#pragma once
#include <Arduino.h>
class WebServer {
 public:
  WebServer(int) {}
  void on(const char*, std::function<void()>) {}
  void send(int, const char*, const String&) {}
  String arg(const char*) { return String(); }
  void begin() {} void handleClient() {}
};
