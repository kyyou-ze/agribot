'use strict';
// Ringkasan harian: sekali sehari pada jam pilihan pengguna, dikirim lewat saluran push yang aktif.
const cfg = require('./config');
const { db, now } = require('./store');
const { pushTo } = require('./push');

function localNow() {
  const t = new Date(Date.now() + cfg.TZ_OFFSET_H * 3600e3);
  return { hour: t.getUTCHours(), day: t.toISOString().slice(0, 10) };
}

function build(d) {
  const since = now() - 86400;
  const ev = d.events.filter(e => e[0] >= since).map(e => e[1]);
  const count = prefix => ev.filter(t => t.startsWith(prefix)).length;
  const so = d.samples.filter(x => x[0] >= since).map(x => x[1]);
  const lines = [`Siram: ${count('Penyiraman selesai')}x. Tangki habis: ${count('Tangki air habis')}x.`];
  if (so.length) {
    lines.push(`Kelembaban tanah: min ${Math.min(...so)}%, rata-rata ${Math.round(so.reduce((a, b) => a + b, 0) / so.length)}%, maks ${Math.max(...so)}%.`);
  }
  const p = (d.status || '').split(',');
  if (p.length > 18 && +p[18] >= 0) lines.push(`Sisa air tangki ±${+p[18]}%.`);
  const bad = count('Penyiraman kurang efektif') + count('Sensor tanah bermasalah');
  if (bad) lines.push(`Perlu dicek: ${bad} peringatan masalah alat.`);
  if (!d.online) lines.push('Alat sedang offline.');
  return lines.join('\n');
}

function tick() {
  const { hour, day } = localNow();
  for (const d of Object.values(db)) {
    if (!d.status || d.notify.daily < 0 || d.notify.daily !== hour || d.lastSummaryDay === day) continue;
    d.lastSummaryDay = day;
    pushTo(d, 'Ringkasan harian Akar Siaga', build(d)).catch(() => {});
  }
}

function start() { return setInterval(tick, cfg.SCHED_TICK_MS); }

module.exports = { start, tick, build };
