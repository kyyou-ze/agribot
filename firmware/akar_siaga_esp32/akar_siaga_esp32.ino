// Akar Siaga v4 - ESP32 DevKit V1 (tanpa Bluetooth)
// Jaringan: AP  = alat membuat WiFi "AkarSiaga-XXXX" (default, sandi akarsiaga123)
//           STA = masuk WiFi router; bila server diisi, data disinkronkan ke server (Cloud)
#include <WiFi.h>
#include <WebServer.h>
#include <WiFiUdp.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <DHT.h>
#include <Preferences.h>
#include <sys/time.h>

// ---------- PIN DEFINITION ----------
#define PIN_SOIL   34
#define PIN_RELAY  22   // Relay di GPIO 22 (Aman, Low Trigger)
#define PIN_FLOAT  27   // Float switch ke GND
#define PIN_DHT    4
#define PIN_BUZZER 21   // Buzzer di GPIO 21 (Aman, Low Trigger)
#define PIN_LED_M  32   // LED Merah di GPIO 32 (dengan resistor 220 Ohm)
#define PIN_LED_B  33   // LED Biru di GPIO 33 (dengan resistor 220 Ohm)
#define PIN_BTN    13   // Push button ke GND
#define PIN_LED_BASAH  25  // LED Hijau: tanah basah (resistor 220 Ohm)
#define PIN_LED_KERING 26  // LED Kuning: tanah tidak basah (resistor 220 Ohm)
#define MAX_PUMP_MS 60000UL
#define FW_VER "5.2"

enum { NET_AP = 1, NET_STA = 2 };
struct Sched { uint8_t en, h, m, dur, days; };

DHT *dht;
Preferences prefs;
WebServer server(80);
WiFiUDP udp;

int netMode = NET_AP, activeNet = NET_AP;
String staSsid, staPass, apSsid, apPass = "akarsiaga123", devName = "Akar Siaga", cloudUrl, cloudKey;
long tzOff = 25200;
Sched sch[4];
long lastSchedKey = -1;
unsigned long restartAt = 0;

bool autoMode = true, pumpOn = false, sensorOk = true, hasRun = false;
int minSoil = 55, runSec = 5, waitSec = 60, rawDry = 3000, rawWet = 1300;
int manRun = 30, maxDay = 0, skipAbove = 85, flowMl = 30, buzzOn = 1, qs = 22, qe = 6;
int fpol = 0, hT = 0, hB = 10, dhtType = 11, cloudOn = 0;

unsigned long totSec = 0;
int nw1 = 0, nw2 = 0, tankCap = 0;               
unsigned long tankBase = 0, pauseUntil = 0;      
int dhtFail = 0;                                 
unsigned long lastWifiTry = 0;
int dayCount = 0; long dayKey = -1;
volatile int cloudState = 0;                      

int soilPct = 0, rawSoil = 0, hum = 0;
float temp = -99;
unsigned long pumpStart = 0, pumpLimit = 0, lastRun = 0, lastSense = 0, lastBeep = 0;

void handleCmd(String s);
void readSensors();

unsigned long calUntil = 0;   // mode kalibrasi aktif sampai waktu ini
bool calActive() { return calUntil != 0 && (long)(calUntil - millis()) > 0; }

bool timeOk() { return time(nullptr) > 1700000000; }
bool waterOk() { return digitalRead(PIN_FLOAT) == (fpol ? HIGH : LOW); }

bool quiet() {
  if (qs == qe || !timeOk()) return false;
  time_t t = time(nullptr) + tzOff; struct tm tm; gmtime_r(&t, &tm);
  int h = tm.tm_hour;
  return qs < qe ? (h >= qs && h < qe) : (h >= qs || h < qe);
}

// Buzzer Low Trigger: HIGH = Mati, LOW = Nyala/Bunyi
void beepRaw(int n, int ms) {
  if (!buzzOn) return;
  for (int i = 0; i < n; i++) { 
    digitalWrite(PIN_BUZZER, LOW);   // Bunyi
    delay(ms); 
    digitalWrite(PIN_BUZZER, HIGH);  // Mati
    delay(ms); 
  }
  digitalWrite(PIN_BUZZER, HIGH);
}
void alarmBeep(int n, int ms) { if (!quiet()) beepRaw(n, ms); }

// ---------- Fitur Tambahan ----------
bool inNoWater() {                              
  if (nw1 == nw2 || !timeOk()) return false;
  time_t t = time(nullptr) + tzOff; struct tm tm; gmtime_r(&t, &tm);
  int h = tm.tm_hour;
  return nw1 < nw2 ? (h >= nw1 && h < nw2) : (h >= nw1 || h < nw2);
}
bool paused() { return pauseUntil != 0 && (long)(pauseUntil - millis()) > 0; }   
bool autoAllowed() { return !paused() && !inNoWater() && !calActive(); }
long tankMl() {                                  
  if (tankCap <= 0) return -1;
  long used = (long)(totSec - tankBase) * flowMl;
  return max(0L, (long)tankCap - used);
}
int errFlags() {                                 
  int f = 0;
  if (!sensorOk) f |= 1;
  if (dhtFail >= 5) f |= 2;
  if (!waterOk()) f |= 4;
  if (cloudOn && cloudState == 2) f |= 8;
  if (paused()) f |= 16;
  return f;
}
int rssiNow() { return (activeNet == NET_STA && WiFi.status() == WL_CONNECTED) ? WiFi.RSSI() : 0; }

int effMin() {                                     
  int m = minSoil;
  if (hT > 0 && temp > -50 && temp >= hT) m += hB;
  return constrain(m, 5, 98);
}

void saveCfg() {
  prefs.putInt("min", minSoil); prefs.putInt("run", runSec); prefs.putInt("wait", waitSec);
  prefs.putInt("dry", rawDry); prefs.putInt("wet", rawWet); prefs.putBool("auto", autoMode);
  prefs.putInt("manrun", manRun); prefs.putInt("maxday", maxDay); prefs.putInt("skip", skipAbove);
  prefs.putInt("flow", flowMl); prefs.putInt("buzz", buzzOn); prefs.putInt("qs", qs); prefs.putInt("qe", qe);
  prefs.putInt("fpol", fpol); prefs.putInt("hT", hT); prefs.putInt("hB", hB); prefs.putInt("dht", dhtType);
  prefs.putInt("cloud", cloudOn);
  prefs.putInt("nw1", nw1); prefs.putInt("nw2", nw2); prefs.putInt("tankcap", tankCap);
}

void loadCfg() {
  prefs.begin("akarsiaga", false);
  minSoil = prefs.getInt("min", 55); runSec = prefs.getInt("run", 5); waitSec = prefs.getInt("wait", 60);
  rawDry = prefs.getInt("dry", 3000); rawWet = prefs.getInt("wet", 1300); autoMode = prefs.getBool("auto", true);
  manRun = prefs.getInt("manrun", 30); maxDay = prefs.getInt("maxday", 0); skipAbove = prefs.getInt("skip", 85);
  flowMl = prefs.getInt("flow", 30); buzzOn = prefs.getInt("buzz", 1); qs = prefs.getInt("qs", 22); qe = prefs.getInt("qe", 6);
  fpol = prefs.getInt("fpol", 0); hT = prefs.getInt("hT", 0); hB = prefs.getInt("hB", 10);
  dhtType = prefs.getInt("dht", 11); cloudOn = prefs.getInt("cloud", 0); totSec = prefs.getULong("tot", 0);
  nw1 = prefs.getInt("nw1", 0); nw2 = prefs.getInt("nw2", 0); tankCap = prefs.getInt("tankcap", 0); tankBase = prefs.getULong("tbase", 0);
  netMode = prefs.getInt("net", NET_AP); if (netMode != NET_STA) netMode = NET_AP;
  staSsid = prefs.getString("ssid", ""); staPass = prefs.getString("pass", "");
  devName = prefs.getString("name", "Akar Siaga"); apPass = prefs.getString("apw", "akarsiaga123");
  cloudUrl = prefs.getString("curl", ""); cloudKey = prefs.getString("ckey", "");
  if (prefs.getBytesLength("sch") == sizeof(sch)) prefs.getBytes("sch", sch, sizeof(sch));
  else for (int i = 0; i < 4; i++) sch[i] = Sched{0, (uint8_t)(6 + i * 4), 0, 5, 127};
}

// ---------- Kontrol Relay & Pompa ----------
void setPump(bool on, unsigned long limitMs) {
  if (on && !waterOk()) return; 
  if (on && !pumpOn) { pumpStart = millis(); pumpLimit = limitMs; }
  if (!on && pumpOn) {
    lastRun = millis(); hasRun = true;
    totSec += (millis() - pumpStart) / 1000; prefs.putULong("tot", totSec);
  }
  pumpOn = on;
  
  // Logika Low Trigger: ON = LOW (Relay Hidup), OFF = HIGH (Relay Mati)
  digitalWrite(PIN_RELAY, on ? LOW : HIGH);
  digitalWrite(PIN_LED_M, on ? HIGH : LOW); // LED Merah menyala saat pompa aktif
}

void autoStart(unsigned long ms) {                 
  if (maxDay > 0 && dayCount >= maxDay) return;
  setPump(true, ms);
  if (pumpOn) dayCount++;
}

// ---------- Format data ----------
String schedLine(int i) {
  char b[32];
  snprintf(b, sizeof(b), "S:%d,%d,%d,%d,%d,%d", i, sch[i].en, sch[i].h, sch[i].m, sch[i].dur, sch[i].days);
  return String(b);
}
String statusLine() {
  char b[144];
  unsigned long el = millis() - pumpStart;
  unsigned long rem = (pumpOn && pumpLimit > el) ? (pumpLimit - el) / 1000 : 0;
  int pz = paused() ? (int)((pauseUntil - millis() + 59999UL) / 60000UL) : 0;
  long tm = tankMl();
  int tp = (tankCap > 0 && tm >= 0) ? (int)(tm * 100 / tankCap) : -1;
  snprintf(b, sizeof(b), "%d,%d,%.1f,%d,%d,%d,%c,%d,%d,%d,%c,%d,%lu,%d,%d,%d,%d,%d,%d",
           soilPct, rawSoil, temp, hum, waterOk() ? 1 : 0, pumpOn ? 1 : 0, autoMode ? 'A' : 'M',
           minSoil, runSec, waitSec, "?AS"[activeNet], timeOk() ? 1 : 0, rem, effMin(), (int)cloudState,
           errFlags(), rssiNow(), pz, tp);
  return String(b);
}
String cfgLine() {
  char b[420];
  snprintf(b, sizeof(b),
           "C:id=%s;name=%s;ver=%s;up=%lu;manrun=%d;maxday=%d;skip=%d;flow=%d;buzz=%d;qs=%d;qe=%d;fpol=%d;hT=%d;hB=%d;dht=%d;cloud=%d;tot=%lu;dc=%d;tankcap=%d;tankml=%ld;nw1=%d;nw2=%d",
           apSsid.c_str(), devName.c_str(), FW_VER, millis() / 60000UL, manRun, maxDay, skipAbove, flowMl, buzzOn, qs, qe, fpol, hT, hB,
           dhtType, cloudOn, totSec, dayCount, tankCap, tankMl(), nw1, nw2);
  return String(b);
}
String allLines() {
  String s = statusLine(); s += '\n';
  for (int i = 0; i < 4; i++) { s += schedLine(i); s += '\n'; }
  s += cfgLine();
  return s;
}

// ---------- Perintah ----------
void setCfg(String k, String v) {
  int n = v.toInt();
  if (k == "name") {
    v.replace(";", ""); v.replace("=", ""); v.replace(",", ""); v.trim();
    if (v.length() == 0) return;
    devName = v.substring(0, 20); prefs.putString("name", devName); return;
  }
  if (k == "apw") { if (v.length() >= 8 && v.length() <= 32) { apPass = v; prefs.putString("apw", v); } return; }
  if (k == "manrun") manRun = constrain(n, 5, 60);
  else if (k == "maxday") maxDay = constrain(n, 0, 50);
  else if (k == "skip") skipAbove = constrain(n, 40, 100);
  else if (k == "flow") flowMl = constrain(n, 1, 500);
  else if (k == "buzz") buzzOn = n ? 1 : 0;
  else if (k == "qs") qs = constrain(n, 0, 23);
  else if (k == "qe") qe = constrain(n, 0, 23);
  else if (k == "fpol") fpol = n ? 1 : 0;
  else if (k == "hT") hT = constrain(n, 0, 60);
  else if (k == "hB") hB = constrain(n, 0, 40);
  else if (k == "dht") dhtType = (n == 22) ? 22 : 11;
  else if (k == "cloud") cloudOn = n ? 1 : 0;
  else if (k == "tankcap") tankCap = constrain(n, 0, 50000);
  else if (k == "nw1") nw1 = constrain(n, 0, 23);
  else if (k == "nw2") nw2 = constrain(n, 0, 23);
  else return;
  saveCfg();
}

void handleCmd(String s) {
  s.trim();
  if (s == "M:A") autoMode = true;
  else if (s == "M:M") { autoMode = false; setPump(false, 0); }
  else if (s == "P:1") setPump(true, (unsigned long)manRun * 1000UL);
  else if (s == "P:0") setPump(false, 0);
  else if (s == "K:D") rawDry = rawSoil;
  else if (s == "K:W") rawWet = rawSoil;
  else if (s == "K:R") { tankBase = totSec; prefs.putULong("tbase", tankBase); return; }
  else if (s.startsWith("PZ:")) {
    long m = s.substring(3).toInt();
    if (m <= 0) pauseUntil = 0;
    else { pauseUntil = millis() + (unsigned long)constrain(m, 1, 10080) * 60000UL; setPump(false, 0); }
    return;
  } else if (s.startsWith("D:")) {
    long ml = s.substring(2).toInt();
    if (ml > 0) {
      unsigned long ms = (unsigned long)ml * 1000UL / (unsigned long)(flowMl > 0 ? flowMl : 1);
      if (ms > (unsigned long)manRun * 1000UL) ms = (unsigned long)manRun * 1000UL;
      setPump(true, ms);
    }
    return;
  }
  else if (s.startsWith("T:")) {
    int a, b, c;
    if (sscanf(s.c_str() + 2, "%d,%d,%d", &a, &b, &c) == 3) {
      minSoil = constrain(a, 5, 95); runSec = constrain(b, 1, 30); waitSec = constrain(c, 10, 600);
    }
  } else if (s.startsWith("C:")) {
    int i = s.indexOf('=');
    if (i > 2) setCfg(s.substring(2, i), s.substring(i + 1));
    return;
  } else if (s.startsWith("S:")) {
    int i, e, h, m, d, k;
    if (sscanf(s.c_str() + 2, "%d,%d,%d,%d,%d,%d", &i, &e, &h, &m, &d, &k) == 6 && i >= 0 && i < 4) {
      sch[i] = Sched{(uint8_t)(e ? 1 : 0), (uint8_t)constrain(h, 0, 23), (uint8_t)constrain(m, 0, 59),
                     (uint8_t)constrain(d, 1, 60), (uint8_t)(k & 127)};
      prefs.putBytes("sch", sch, sizeof(sch));
    }
    return;
  } else if (s.startsWith("Z:")) {
    long long e; long o;
    if (sscanf(s.c_str() + 2, "%lld,%ld", &e, &o) == 2) {
      struct timeval tv; tv.tv_sec = (time_t)e; tv.tv_usec = 0;
      settimeofday(&tv, NULL); tzOff = o;
    }
    return;
  } else if (s.startsWith("W:")) {
    String b = s.substring(2); int i = b.indexOf('\t');
    staSsid = (i < 0) ? b : b.substring(0, i);
    staPass = (i < 0) ? "" : b.substring(i + 1);
    prefs.putString("ssid", staSsid); prefs.putString("pass", staPass);
    return;
  } else if (s.startsWith("V:")) {
    String b = s.substring(2); int i = b.indexOf('\t');
    cloudUrl = (i < 0) ? b : b.substring(0, i);
    cloudKey = (i < 0) ? "" : b.substring(i + 1);
    while (cloudUrl.endsWith("/")) cloudUrl.remove(cloudUrl.length() - 1);
    prefs.putString("curl", cloudUrl); prefs.putString("ckey", cloudKey);
    return;
  } else if (s.startsWith("N:")) {
    char m = s.charAt(2);
    if (m == 'A' || m == 'S') { prefs.putInt("net", m == 'A' ? NET_AP : NET_STA); restartAt = millis() + 800; }
    return;
  } else if (s == "R:1") { restartAt = millis() + 500; return; }
  else if (s == "R:F") { prefs.clear(); restartAt = millis() + 500; return; }
  else return;
  saveCfg();
}

// ---------- Jaringan ----------
void startWeb() {
  server.on("/api/all", []() { server.send(200, "text/plain", allLines()); });
  server.on("/api/status", []() { server.send(200, "text/plain", statusLine()); });
  server.on("/api/cmd", []() { handleCmd(server.arg("c")); server.send(200, "text/plain", "OK"); });
  server.begin();
  udp.begin(4210);
}

void startAp() {
  WiFi.mode(WIFI_AP);
  WiFi.softAP(apSsid.c_str(), apPass.c_str());
  activeNet = NET_AP;
  startWeb();
}

void startSta() {
  if (staSsid.length() == 0) { beepRaw(3, 100); startAp(); return; }
  WiFi.mode(WIFI_STA);
  WiFi.begin(staSsid.c_str(), staPass.c_str());
  unsigned long t = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - t < 15000) { delay(250); digitalWrite(PIN_LED_B, !digitalRead(PIN_LED_B)); }
  if (WiFi.status() == WL_CONNECTED) {
    activeNet = NET_STA;
    configTime(0, 0, "pool.ntp.org", "time.google.com");
    startWeb();
  } else {
    beepRaw(3, 100);
    WiFi.disconnect(true);
    startAp();
  }
}

void udpLoop() {
  int n = udp.parsePacket();
  if (n <= 0) return;
  char b[16] = {0};
  udp.read(b, n < 15 ? n : 15);
  if (strncmp(b, "AKARSIAGA?", 10) != 0) return;
  IPAddress ip = (activeNet == NET_AP) ? WiFi.softAPIP() : WiFi.localIP();
  udp.beginPacket(udp.remoteIP(), udp.remotePort());
  udp.print("AKARSIAGA," + ip.toString());
  udp.endPacket();
}

// ---------- Cloud ----------
bool cloudSync() {
  String url = cloudUrl + "/api/device/sync";
  HTTPClient http;
  WiFiClientSecure sc;
  WiFiClient pc;
  if (url.startsWith("https")) { sc.setInsecure(); http.begin(sc, url); }
  else http.begin(pc, url);
  http.setTimeout(4000);
  http.addHeader("x-api-key", cloudKey);
  http.addHeader("x-device-id", apSsid);
  http.addHeader("Content-Type", "text/plain");
  int code = http.POST(allLines());
  if (code == 200) {
    String resp = http.getString();
    int st = 0;
    while (st < (int)resp.length()) {
      int e = resp.indexOf('\n', st);
      if (e < 0) e = resp.length();
      String l = resp.substring(st, e); l.trim();
      if (l.length()) handleCmd(l);
      st = e + 1;
    }
  }
  http.end();
  return code == 200;
}

void cloudTask(void *) {
  for (;;) {
    if (cloudOn && activeNet == NET_STA && cloudUrl.length() > 8 && WiFi.status() == WL_CONNECTED) {
      bool ok = cloudSync();
      cloudState = ok ? 1 : 2;
      vTaskDelay((ok ? 2000 : 8000) / portTICK_PERIOD_MS);
    } else {
      cloudState = 0;
      vTaskDelay(1000 / portTICK_PERIOD_MS);
    }
  }
}

// ---------- Sensor & Kontrol ----------
void readSensors() {
  long sum = 0;
  for (int i = 0; i < 16; i++) { sum += analogRead(PIN_SOIL); delay(2); }
  rawSoil = sum / 16;
  sensorOk = rawSoil > 200 && rawSoil < 4000;
  soilPct = (rawDry == rawWet) ? 0 : constrain(map(rawSoil, rawDry, rawWet, 0, 100), 0, 100);
  float t = dht->readTemperature(), h = dht->readHumidity();
  if (isnan(t) || isnan(h)) { if (dhtFail < 100) dhtFail++; } else dhtFail = 0;
  if (!isnan(t)) temp = t;
  if (!isnan(h)) hum = (int)h;
}

void control() {
  unsigned long now = millis();
  long dk = timeOk() ? (time(nullptr) + tzOff) / 86400 : (long)(now / 86400000UL);
  if (dk != dayKey) { dayKey = dk; dayCount = 0; }
  if (pumpOn) {
    if (!waterOk() || now - pumpStart >= pumpLimit || now - pumpStart >= MAX_PUMP_MS) setPump(false, 0);
  } else if (autoMode && autoAllowed() && sensorOk && waterOk() && soilPct < effMin() &&
             (!hasRun || now - lastRun >= (unsigned long)waitSec * 1000UL)) {
    autoStart((unsigned long)runSec * 1000UL);
  }
}

void checkSched() {
  if (!timeOk()) return;
  time_t t = time(nullptr) + tzOff;
  struct tm tm; gmtime_r(&t, &tm);
  long key = (long)tm.tm_yday * 1440 + tm.tm_hour * 60 + tm.tm_min;
  if (key == lastSchedKey) return;
  lastSchedKey = key;
  if (!autoMode || !autoAllowed() || !sensorOk || soilPct >= skipAbove) return;
  for (int i = 0; i < 4; i++) {
    if (sch[i].en && sch[i].h == tm.tm_hour && sch[i].m == tm.tm_min && ((sch[i].days >> tm.tm_wday) & 1)) {
      autoStart((unsigned long)sch[i].dur * 1000UL);
      break;
    }
  }
}

// ---------- Alarm Buzzer & Indikator LED (Merah & Biru) ----------
void alarms() {
  // Indikator LED Biru (GPIO 33): Menyala stabil jika Wi-Fi/AP aktif, berkedip jika belum terhubung
  if (activeNet == NET_STA && WiFi.status() == WL_CONNECTED) {
    digitalWrite(PIN_LED_B, HIGH);
  } else {
    digitalWrite(PIN_LED_B, (millis() / 1000) % 2); 
  }

  // Jika tangki air kosong (Float Switch aktif) atau Sensor Error
  if (!waterOk()) {
    if (!pumpOn) digitalWrite(PIN_LED_M, (millis() / 300) % 2); // LED Merah (GPIO 32) kedip cepat tanda darurat air
    if (millis() - lastBeep > 8000) { 
      lastBeep = millis(); 
      alarmBeep(3, 100); // Buzzer bunyi 3 kali tanda tangki kosong / air habis
    }
  } else if (!sensorOk) {
    if (millis() - lastBeep > 12000) {
      lastBeep = millis();
      alarmBeep(1, 500); // Buzzer bunyi panjang 1 kali tanda sensor error
    }
  } else if (!pumpOn) {
    digitalWrite(PIN_LED_M, LOW); // LED Merah mati saat normal & pompa mati
  }
}

// ---------- Indikator Tanah Basah / Tidak ----------
void soilLeds() {
  static bool basah = false;
  if (calActive()) {                     // mode kalibrasi: kedua LED kedip
    bool k = (millis() / 250) % 2;
    digitalWrite(PIN_LED_BASAH, k);
    digitalWrite(PIN_LED_KERING, k);
    return;
  }
  if (!sensorOk) {                       // sensor error: kedua LED mati
    digitalWrite(PIN_LED_BASAH, LOW);
    digitalWrite(PIN_LED_KERING, LOW);
    return;
  }
  // Batas sama dengan batas siram otomatis; selisih 2% agar LED tidak kedip di perbatasan
  basah = soilPct >= effMin() + (basah ? 0 : 2);
  digitalWrite(PIN_LED_BASAH, basah ? HIGH : LOW);
  digitalWrite(PIN_LED_KERING, basah ? LOW : HIGH);
}

// ---------- Tombol (GPIO 13) ----------
void klik(int n) {
  if (n == 1) {                                   // mode Auto/Manual
    handleCmd(autoMode ? "M:M" : "M:A"); saveCfg(); beepRaw(1, 60);
  } else if (n == 2) {                            // jeda siram 60 menit / lanjut
    bool jeda = !paused();
    handleCmd(jeda ? "PZ:60" : "PZ:0"); beepRaw(jeda ? 2 : 1, 150);
  } else if (n == 3) {                            // buzzer nyala/mati
    if (buzzOn) { beepRaw(2, 60); handleCmd("C:buzz=0"); }
    else { handleCmd("C:buzz=1"); beepRaw(1, 300); }
  } else if (n == 4) {                            // reset volume tangki (isi penuh)
    handleCmd("K:R"); beepRaw(4, 60);
  } else if (n == 5) {                            // masuk mode kalibrasi
    setPump(false, 0); calUntil = millis() + 60000UL; beepRaw(5, 60);
  }
}

void kalibrasi(bool basah) {
  readSensors();
  if (!sensorOk) { beepRaw(1, 800); return; }     // gagal: nilai sensor tidak wajar
  handleCmd(basah ? "K:W" : "K:D");
  calUntil = millis() + 60000UL;
  beepRaw(basah ? 2 : 1, 250);
}

void button() {
  static bool raw = HIGH, state = HIGH;
  static unsigned long tRaw = 0, t0 = 0, tUp = 0;
  static int clicks = 0;
  bool r = digitalRead(PIN_BTN);
  if (r != raw) { raw = r; tRaw = millis(); }
  if (raw != state && millis() - tRaw >= 30) {    // debounce
    state = raw;
    if (state == LOW) t0 = millis();
    else {
      unsigned long d = millis() - t0;
      if (calActive()) {                          // singkat = kering, tahan = basah
        if (d >= 3000) { calUntil = 0; beepRaw(3, 200); }   // tahan lama = keluar
        else kalibrasi(d >= 800);
      }
      else if (d < 800) { clicks++; tUp = millis(); }
      else {
        clicks = 0;
        if (d < 3000) { setPump(!pumpOn, (unsigned long)manRun * 1000UL); beepRaw(1, 200); }
        else { prefs.putInt("net", netMode == NET_AP ? NET_STA : NET_AP); beepRaw(3, 80); restartAt = millis() + 300; }
      }
    }
  }
  if (clicks > 0 && state == HIGH && raw == HIGH && millis() - tUp > 500) { klik(clicks); clicks = 0; }
}

void setup() {
  // Set HIGH terlebih dahulu SEBELUM pinMode untuk mencegah relay/buzzer menyala saat ESP32 booting
  digitalWrite(PIN_RELAY, HIGH);
  digitalWrite(PIN_BUZZER, HIGH);
  digitalWrite(PIN_LED_M, LOW);
  digitalWrite(PIN_LED_B, LOW);

  pinMode(PIN_RELAY, OUTPUT); 
  pinMode(PIN_BUZZER, OUTPUT); 
  pinMode(PIN_LED_M, OUTPUT);
  pinMode(PIN_LED_B, OUTPUT);
  pinMode(PIN_LED_BASAH, OUTPUT);
  pinMode(PIN_LED_KERING, OUTPUT);
  
  pinMode(PIN_FLOAT, INPUT_PULLUP); 
  pinMode(PIN_BTN, INPUT_PULLUP);
  
  analogReadResolution(12);
  analogSetPinAttenuation(PIN_SOIL, ADC_11db);
  loadCfg();
  
  dht = new DHT(PIN_DHT, dhtType);
  dht->begin();
  
  char nm[24];
  snprintf(nm, sizeof(nm), "AkarSiaga-%04X", (uint16_t)(ESP.getEfuseMac() >> 32));
  apSsid = String(nm);

  if (netMode == NET_STA) startSta(); else startAp();
  xTaskCreatePinnedToCore(cloudTask, "cloud", 12288, NULL, 1, NULL, 0);

  readSensors();
  beepRaw(activeNet, 80);
}

void loop() {
  button(); control(); alarms(); soilLeds(); checkSched();
  if (millis() - lastSense >= 2000) { lastSense = millis(); readSensors(); }
  if (activeNet == NET_STA && WiFi.status() != WL_CONNECTED && millis() - lastWifiTry > 30000) { lastWifiTry = millis(); WiFi.reconnect(); }
  server.handleClient();
  udpLoop();
  if (restartAt && millis() > restartAt) ESP.restart();
  delay(20);
}
