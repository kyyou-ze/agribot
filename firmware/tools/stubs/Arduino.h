// Header Arduino/ESP32 TIRUAN - hanya untuk memeriksa sintaks sketch di komputer biasa (tanpa toolchain ESP32).
#pragma once
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#include <time.h>
#include <functional>
#include <string>
#define HIGH 1
#define LOW 0
#define OUTPUT 1
#define INPUT_PULLUP 2
#define ADC_11db 3
inline void pinMode(int, int) {}
inline void digitalWrite(int, int) {}
inline int digitalRead(int) { return 0; }
inline int analogRead(int) { return 0; }
inline void analogReadResolution(int) {}
inline void analogSetPinAttenuation(int, int) {}
unsigned long millis();
void delay(unsigned long);
#define constrain(a, l, h) ((a) < (l) ? (l) : ((a) > (h) ? (h) : (a)))
long map(long, long, long, long, long);
template <class T, class U> auto max(T a, U b) -> decltype(a > b ? a : b) { return a > b ? a : b; }
template <class T, class U> auto min(T a, U b) -> decltype(a < b ? a : b) { return a < b ? a : b; }
class IPAddress { public: std::string s = "0.0.0.0"; class String toString() const; };
class String {
 public:
  std::string s;
  String() {}
  String(const char* c) : s(c ? c : "") {}
  String(char* c) : s(c ? c : "") {}
  String(const std::string& c) : s(c) {}
  String(int v) : s(std::to_string(v)) {}
  const char* c_str() const { return s.c_str(); }
  unsigned int length() const { return (unsigned int)s.size(); }
  void trim() {}
  bool startsWith(const char* p) const { return s.rfind(p, 0) == 0; }
  bool endsWith(const char* p) const { std::string q(p); return s.size() >= q.size() && s.compare(s.size() - q.size(), q.size(), q) == 0; }
  String substring(unsigned int a) const { return String(s.substr(a)); }
  String substring(unsigned int a, unsigned int b) const { return String(s.substr(a, b - a)); }
  int indexOf(char c) const { auto p = s.find(c); return p == std::string::npos ? -1 : (int)p; }
  int indexOf(char c, unsigned int from) const { auto p = s.find(c, from); return p == std::string::npos ? -1 : (int)p; }
  char charAt(unsigned int i) const { return i < s.size() ? s[i] : 0; }
  long toInt() const { return atol(s.c_str()); }
  void replace(const char*, const char*) {}
  void remove(unsigned int i) { s.erase(i); }
  String& operator+=(char c) { s += c; return *this; }
  String& operator+=(const char* c) { s += c; return *this; }
  String& operator+=(const String& o) { s += o.s; return *this; }
  bool operator==(const char* c) const { return s == c; }
  bool operator!=(const char* c) const { return s != c; }
};
inline String operator+(const String& a, const String& b) { return String(a.s + b.s); }
inline String operator+(const char* a, const String& b) { return String(std::string(a) + b.s); }
inline String operator+(const String& a, const char* b) { return String(a.s + b); }
inline String IPAddress::toString() const { return String(s); }
inline String IpDummy() { return String(); }
#define WIFI_AP 1
#define WIFI_STA 2
#define WL_CONNECTED 3
class WiFiClient {};
class WiFiClientSecure : public WiFiClient { public: void setInsecure() {} };
class WiFiClass {
 public:
  void mode(int) {}
  bool softAP(const char*, const char*) { return true; }
  IPAddress softAPIP() { return IPAddress(); }
  IPAddress localIP() { return IPAddress(); }
  void begin(const char*, const char*) {}
  int status() { return 0; }
  void disconnect(bool) {}
  bool reconnect() { return true; }
  int RSSI() { return 0; }
};
extern WiFiClass WiFi;
class EspClass { public: void restart() {} uint64_t getEfuseMac() { return 0; } };
extern EspClass ESP;
inline void configTime(long, int, const char*, const char*) {}
#define portTICK_PERIOD_MS 1
inline void vTaskDelay(int) {}
inline int xTaskCreatePinnedToCore(void (*)(void*), const char*, int, void*, int, void*, int) { return 1; }
