#include <Arduino.h>
WiFiClass WiFi; EspClass ESP;
unsigned long g_millis = 0;
unsigned long millis() { return g_millis; } void delay(unsigned long) {} long map(long a, long, long, long, long) { return a; }
