#pragma once
#include <Arduino.h>
#define DHT11 11
#define DHT22 22
class DHT { public: DHT(int, int) {} void begin() {} float readTemperature() { return 0; } float readHumidity() { return 0; } };
