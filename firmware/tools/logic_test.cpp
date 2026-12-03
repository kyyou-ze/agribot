// Uji logika firmware di komputer (header Arduino tiruan). Bukan pengganti uji di alat, tapi menangkap salah logika.
#include "../akar_siaga_esp32/akar_siaga_esp32.ino"
#include <vector>
extern unsigned long g_millis;
static int fails = 0;
#define OK(c, m) do { bool _c = (c); printf("%s  %s\n", _c ? "PASS" : "FAIL", m); if (!_c) fails++; } while (0)
static std::vector<std::string> fields(const String& l) {
  std::vector<std::string> out; std::string cur;
  for (char c : l.s) { if (c == ',') { out.push_back(cur); cur.clear(); } else cur += c; }
  out.push_back(cur); return out;
}
static std::string cfgVal(const char* k) {
  std::string c = cfgLine().s, key = std::string(k) + "=";
  size_t p = c.find(";" + key); if (p == std::string::npos) return "";
  p += key.size() + 1; return c.substr(p, c.find(';', p) - p);
}
int main() {
  g_millis = 100000; apSsid = "AkarSiaga-TEST"; devName = "Uji";
  soilPct = 20; sensorOk = true; autoMode = true; minSoil = 55; flowMl = 30; manRun = 30; runSec = 5; waitSec = 60;

  puts("== format status ==");
  auto f = fields(statusLine());
  OK(f.size() == 19, "status punya 19 kolom (15 lama + flags, rssi, jeda, tangki)");
  OK(f[15] == "0" && f[16] == "0" && f[17] == "0" && f[18] == "-1", "kondisi normal: flags=0, rssi=0 (bukan STA), jeda=0, tangki=-1 (tidak dipakai)");

  puts("== estimasi sisa air tangki ==");
  handleCmd("C:tankcap=2000");
  OK(cfgVal("tankcap") == "2000" && cfgVal("tankml") == "2000", "kapasitas 2000 ml, sisa awal 2000 ml");
  totSec = 10;  // 10 detik pompa x 30 ml/dtk = 300 ml terpakai
  OK(cfgVal("tankml") == "1700" && fields(statusLine())[18] == "85", "setelah 10 dtk: sisa 1700 ml = 85%");
  totSec = 1000; OK(cfgVal("tankml") == "0" && fields(statusLine())[18] == "0", "pemakaian melebihi kapasitas: sisa dibatasi 0 (tidak negatif)");
  handleCmd("K:R");
  OK(cfgVal("tankml") == "2000", "K:R (tangki diisi penuh) mengembalikan sisa ke 2000 ml");
  handleCmd("C:tankcap=0"); OK(fields(statusLine())[18] == "-1", "kapasitas 0 = fitur mati (-1)");

  puts("== tunda siram (PZ) ==");
  pumpOn = false; hasRun = false; dayCount = 0; maxDay = 0;
  handleCmd("PZ:10");
  OK(fields(statusLine())[17] == "10" && (errFlags() & 16), "PZ:10 -> sisa jeda 10 menit & bendera 'ditunda'");
  control();
  OK(!pumpOn, "saat ditunda: tanah kering TIDAK memicu siram otomatis");
  g_millis += 5 * 60000UL; OK(fields(statusLine())[17] == "5", "5 menit kemudian: sisa jeda 5 menit");
  g_millis += 6 * 60000UL; OK(!paused() && fields(statusLine())[17] == "0", "jeda berakhir sendiri setelah waktunya");
  control(); OK(pumpOn, "setelah jeda berakhir: siram otomatis jalan lagi");
  setPump(false, 0); hasRun = false;
  handleCmd("PZ:30"); handleCmd("PZ:0"); OK(!paused(), "PZ:0 membatalkan jeda");
  setPump(true, 1000); handleCmd("PZ:5"); OK(!pumpOn, "memulai jeda saat pompa menyala menghentikan pompa");
  handleCmd("PZ:0"); setPump(false, 0);

  puts("== siram sejumlah ml (D) ==");
  flowMl = 30; manRun = 30; pumpOn = false;
  handleCmd("D:150"); OK(pumpOn && pumpLimit == 5000, "D:150 pada 30 ml/dtk -> 5000 ms");
  setPump(false, 0); handleCmd("D:100000"); OK(pumpOn && pumpLimit == 30000, "D:100000 dipangkas ke batas siram manual (30 dtk)");
  setPump(false, 0); handleCmd("D:0"); OK(!pumpOn, "D:0 tidak menyalakan pompa");
  setPump(false, 0); handleCmd("D:-5"); OK(!pumpOn, "D negatif diabaikan");
  setPump(false, 0); flowMl = 0; handleCmd("D:100"); OK(pumpOn && pumpLimit == 30000, "debit 0 tidak menyebabkan pembagian nol (dibatasi)");
  setPump(false, 0); flowMl = 30;

  puts("== jam larangan siram ==");
  time_t t = time(nullptr) + tzOff; struct tm tm; gmtime_r(&t, &tm); int h = tm.tm_hour;
  nw1 = h; nw2 = (h + 1) % 24; hasRun = false; control(); OK(inNoWater() && !pumpOn, "di dalam jam larangan: siram otomatis tertahan");
  handleCmd("P:1"); OK(pumpOn, "siram MANUAL tetap boleh di jam larangan");
  setPump(false, 0);
  nw1 = nw2 = 0; hasRun = false; control(); OK(!inNoWater() && pumpOn, "nw1 == nw2 = fitur mati: siram jalan");
  setPump(false, 0); hasRun = false;
  nw1 = (h + 2) % 24; nw2 = (h + 3) % 24; OK(!inNoWater(), "jam larangan di jam lain: tidak aktif sekarang");
  nw1 = (h + 23) % 24; nw2 = (h + 2) % 24; OK(inNoWater(), "rentang melewati tengah malam dihitung benar");
  handleCmd("C:nw1=99"); OK(cfgVal("nw1") == "23", "nilai jam di luar rentang dipangkas (99 -> 23)");
  nw1 = nw2 = 0;

  puts("== bendera error ==");
  sensorOk = false; OK(errFlags() & 1, "sensor tanah bermasalah -> bit0");
  sensorOk = true; dhtFail = 5; OK(errFlags() & 2, "DHT gagal 5x -> bit1"); dhtFail = 0; OK(!(errFlags() & 2), "DHT pulih -> bit1 hilang");
  OK(cfgVal("ver") == "5.1" && cfgVal("up") != "", "versi firmware & uptime ada di baris pengaturan");
  printf("\n%s\n", fails ? "ADA YANG GAGAL" : "SEMUA UJI LOGIKA LOLOS");
  return fails ? 1 : 0;
}
