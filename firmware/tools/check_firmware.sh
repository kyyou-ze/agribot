#!/bin/sh
# Periksa sintaks firmware dengan header tiruan:  sh firmware/tools/check_firmware.sh
# Ini HANYA memeriksa sintaks/tipe C++ (bukan perilaku di ESP32).
cd "$(dirname "$0")"
g++ -std=gnu++11 -fsyntax-only -Wall -Wextra -Wno-unused-parameter -include Arduino.h -Istubs -x c++ ../akar_siaga_esp32/akar_siaga_esp32.ino
