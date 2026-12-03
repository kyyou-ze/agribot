#pragma once
#include <Arduino.h>
class Preferences {
 public:
  bool begin(const char*, bool) { return true; }
  int getInt(const char*, int d) { return d; } void putInt(const char*, int) {}
  bool getBool(const char*, bool d) { return d; } void putBool(const char*, bool) {}
  unsigned long getULong(const char*, unsigned long d) { return d; } void putULong(const char*, unsigned long) {}
  String getString(const char*, String d) { return d; } void putString(const char*, String) {}
  size_t getBytesLength(const char*) { return 0; } size_t getBytes(const char*, void*, size_t) { return 0; } size_t putBytes(const char*, const void*, size_t) { return 0; }
  void clear() {}
};
