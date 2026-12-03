#!/bin/sh
# Uji logika firmware di komputer:  sh firmware/tools/run_logic_test.sh
cd "$(dirname "$0")" && g++ -std=gnu++11 -include Arduino.h -Istubs -x c++ logic_test.cpp stubs/support.cpp -o /tmp/akar_logic_test && /tmp/akar_logic_test
