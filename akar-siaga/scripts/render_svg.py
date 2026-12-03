#!/usr/bin/env python3
"""Perender SVG sederhana (hanya <path> berisi fill; tanpa dependensi selain lxml, numpy, Pillow).
Cukup untuk logo Akar Siaga; dipakai membuat ikon PNG. Pakai: from render_svg import load_paths, render"""
import math
import re
import numpy as np
from lxml import etree
from PIL import Image, ImageDraw

TOKEN = re.compile(r'([MmLlHhVvCcSsQqTtAaZz])|(-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)')


def _arc_points(x1, y1, rx, ry, phi, fa, fs, x2, y2, n=24):
    if rx == 0 or ry == 0 or (x1 == x2 and y1 == y2):
        return [(x2, y2)]
    rx, ry = abs(rx), abs(ry)
    cp, sp = math.cos(math.radians(phi)), math.sin(math.radians(phi))
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    x1p, y1p = cp * dx + sp * dy, -sp * dx + cp * dy
    lam = x1p ** 2 / rx ** 2 + y1p ** 2 / ry ** 2
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num = rx ** 2 * ry ** 2 - rx ** 2 * y1p ** 2 - ry ** 2 * x1p ** 2
    den = rx ** 2 * y1p ** 2 + ry ** 2 * x1p ** 2
    co = math.sqrt(max(0, num / den)) * (-1 if fa == fs else 1)
    cxp, cyp = co * rx * y1p / ry, -co * ry * x1p / rx
    cx, cy = cp * cxp - sp * cyp + (x1 + x2) / 2, sp * cxp + cp * cyp + (y1 + y2) / 2

    def ang(ux, uy, vx, vy):
        a = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        return a
    t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
    dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
    if not fs and dt > 0: dt -= 2 * math.pi
    if fs and dt < 0: dt += 2 * math.pi
    pts = []
    for i in range(1, n + 1):
        t = t1 + dt * i / n
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((cp * x - sp * y + cx, sp * x + cp * y + cy))
    return pts


def _bez(p0, p1, p2, p3, n=16):
    out = []
    for i in range(1, n + 1):
        t = i / n; u = 1 - t
        out.append((u**3*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t**3*p3[0],
                    u**3*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t**3*p3[1]))
    return out


def parse_path(d, fix_first_m=True):
    """-> daftar subpath (list titik). Mendukung M L H V C S Q T A Z (absolut & relatif).
    fix_first_m: pasangan implisit setelah M pembuka path dibaca RELATIF (artwork asli salah-konversi dari `m`)."""
    toks = [(m.group(1), m.group(2)) for m in TOKEN.finditer(d)]
    first_move = True
    i, cmd, subs, cur, start = 0, None, [], (0.0, 0.0), (0.0, 0.0)
    pts, lastc, lastq = None, None, None

    def num():
        nonlocal i
        v = float(toks[i][1]); i += 1
        return v

    def flag():  # flag arc kadang menempel pada angka berikutnya; di sini semua dipisah spasi/koma
        return int(num())

    while i < len(toks):
        if toks[i][0]:
            cmd = toks[i][0]; i += 1
        rel = cmd.islower(); C = cmd.upper()
        if C == 'Z':
            if pts: subs.append(pts)
            pts, cur, lastc, lastq = None, start, None, None
            continue
        if C == 'M':
            x, y = num(), num()
            if rel: x, y = cur[0] + x, cur[1] + y
            if pts: subs.append(pts)
            cur = start = (x, y); pts = [cur]
            cmd = 'l' if (rel or (first_move and fix_first_m)) else 'L'
            first_move = False; lastc = lastq = None; continue
        if pts is None: pts = [cur]
        if C == 'L':
            x, y = num(), num()
            if rel: x, y = cur[0] + x, cur[1] + y
            cur = (x, y); pts.append(cur); lastc = lastq = None
        elif C == 'H':
            x = num(); cur = (cur[0] + x if rel else x, cur[1]); pts.append(cur); lastc = lastq = None
        elif C == 'V':
            y = num(); cur = (cur[0], cur[1] + y if rel else y); pts.append(cur); lastc = lastq = None
        elif C in 'CS':
            if C == 'C':
                v = [num() for _ in range(6)]
                if rel: v = [v[k] + cur[k % 2] for k in range(6)]
                c1, c2, e = (v[0], v[1]), (v[2], v[3]), (v[4], v[5])
            else:
                v = [num() for _ in range(4)]
                if rel: v = [v[k] + cur[k % 2] for k in range(4)]
                c1 = (2*cur[0] - lastc[0], 2*cur[1] - lastc[1]) if lastc else cur
                c2, e = (v[0], v[1]), (v[2], v[3])
            pts += _bez(cur, c1, c2, e); cur, lastc, lastq = e, c2, None
        elif C in 'QT':
            if C == 'Q':
                v = [num() for _ in range(4)]
                if rel: v = [v[k] + cur[k % 2] for k in range(4)]
                q, e = (v[0], v[1]), (v[2], v[3])
            else:
                v = [num(), num()]
                if rel: v = [v[0] + cur[0], v[1] + cur[1]]
                q = (2*cur[0] - lastq[0], 2*cur[1] - lastq[1]) if lastq else cur
                e = (v[0], v[1])
            c1 = (cur[0] + 2/3*(q[0]-cur[0]), cur[1] + 2/3*(q[1]-cur[1]))
            c2 = (e[0] + 2/3*(q[0]-e[0]), e[1] + 2/3*(q[1]-e[1]))
            pts += _bez(cur, c1, c2, e); cur, lastq, lastc = e, q, None
        elif C == 'A':
            rx, ry, phi = num(), num(), num(); fa, fs = flag(), flag(); x, y = num(), num()
            if rel: x, y = cur[0] + x, cur[1] + y
            pts += _arc_points(cur[0], cur[1], rx, ry, phi, fa, fs, x, y); cur = (x, y); lastc = lastq = None
    if pts: subs.append(pts)
    return subs


def load_paths(svg_file, fix_first_m=True):
    """-> (lebar, tinggi, [(subpaths, warna_hex)])"""
    root = etree.parse(svg_file).getroot()
    vb = [float(v) for v in root.get('viewBox').split()]
    out = []
    for p in root.iter('{http://www.w3.org/2000/svg}path'):
        out.append((parse_path(p.get('d'), fix_first_m), p.get('fill') or '#000000'))
    return vb[2], vb[3], out


def _hex(c):
    c = c.lstrip('#'); return tuple(int(c[i:i+2], 16) for i in (0, 2, 4))


def render(paths, vbw, vbh, size, ss=2, bg=None, pad=0.0, only=None):
    """Render ke gambar RGBA ukuran size x size. pad = proporsi margin tiap sisi (0..0.5). Antialias lewat supersampling."""
    S = size * ss
    inner = S * (1 - 2 * pad)
    k = inner / max(vbw, vbh)
    ox, oy = (S - vbw * k) / 2, (S - vbh * k) / 2
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0) if bg is None else _hex(bg) + (255,))
    arr = np.array(img)
    for idx, (subs, color) in enumerate(paths):
        if only is not None and idx not in only: continue
        wind = np.zeros((S, S), dtype=np.int16)
        for pts in subs:
            if len(pts) < 3: continue
            xy = [(x * k + ox, y * k + oy) for x, y in pts]
            area = sum(xy[i][0] * xy[(i+1) % len(xy)][1] - xy[(i+1) % len(xy)][0] * xy[i][1] for i in range(len(xy)))
            m = Image.new('1', (S, S), 0)
            ImageDraw.Draw(m).polygon(xy, fill=1)
            wind += (np.array(m, dtype=np.int16) * (1 if area > 0 else -1))
        mask = wind != 0
        arr[mask] = _hex(color) + (255,)
    out = Image.fromarray(arr, 'RGBA')
    return out.resize((size, size), Image.LANCZOS) if ss > 1 else out
