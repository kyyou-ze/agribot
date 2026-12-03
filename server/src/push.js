'use strict';
// Satu pintu untuk semua saluran notifikasi: ntfy, Telegram, dan Firebase (push ke aplikasi).
// Hasil per saluran dicatat di d.lastPush agar mudah mendiagnosa "kenapa notifikasi tidak masuk".
const cfg = require('./config');
const fcm = require('./fcm');
const { now } = require('./store');

async function pushTo(d, title, body) {
  const jobs = [];
  const add = (ch, p) => jobs.push(
    p.then(r => ({ ch, ok: !!r.ok, detail: r.ok ? '' : (r.detail || `HTTP ${r.status}`) }))
      .catch(e => ({ ch, ok: false, detail: String((e && e.message) || e).slice(0, 120) })),
  );
  const n = d.notify;
  if (n.ntfy) {
    add('ntfy', fetch(`${cfg.NTFY_SERVER}/${encodeURIComponent(n.ntfy)}`, {
      method: 'POST', body, headers: { Title: title, Priority: 'high', Tags: 'seedling' },
    }));
  }
  if (n.tg && cfg.TG_BOT_TOKEN) {
    add('telegram', fetch(`https://api.telegram.org/bot${cfg.TG_BOT_TOKEN}/sendMessage`, {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ chat_id: n.tg, text: `🌱 ${title}\n${body}` }),
    }));
  }
  if (fcm.enabled()) {
    for (const t of d.tokens) {
      add('fcm', fcm.send(t, title, body).then(r => {
        if (r.dead) { d.tokens = d.tokens.filter(x => x !== t); delete d.pids[t]; }
        return r;
      }));
    }
  }
  const results = await Promise.all(jobs);
  const out = { sent: results.filter(r => r.ok).length, total: results.length, results };
  d.lastPush = { t: now(), title, ...out };
  return out;
}

module.exports = { pushTo };
