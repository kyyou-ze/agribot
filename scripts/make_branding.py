#!/usr/bin/env python3
"""Membuat semua aset branding Akar Siaga dari satu SVG sumber (branding/akar_siaga_original.svg).

1. Memperbaiki data path: artwork asli memuat `M x y <pasangan implisit>` yang SEHARUSNYA relatif (sisa konversi `m` pembuka),
   sehingga di Android/Flutter tergambar rusak. Hasil perbaikan -> branding/akar_siaga.svg + app_src/assets/akar_siaga.svg.
2. Menghasilkan resource Android -> branding/android/res/ (ikon adaptive, PNG lama, ikon notifikasi, splash Android 12).
Jalankan:  python3 scripts/make_branding.py   (butuh lxml, numpy, Pillow)
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lxml import etree
from PIL import Image, ImageDraw
from render_svg import TOKEN, load_paths, render

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'branding', 'akar_siaga_original.svg')
OUT_RES = os.path.join(ROOT, 'branding', 'android', 'res')
DARK, LIGHT, PALE = '#3a7645', '#4c8b55', '#acf1b9'
NUM = r'-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?'


def fix_d(d):
    """M x y <titik implisit>  ->  M x y l <titik implisit>  (bila M adalah perintah pertama path).
    Memakai tokenizer yang sama dengan perender, bukan regex, agar angka tidak terpotong."""
    toks = list(TOKEN.finditer(d))
    if len(toks) < 4 or toks[0].group(1) != 'M' or not (toks[1].group(2) and toks[2].group(2)):
        return d
    if not toks[3].group(2):  # token ke-4 perintah (c, l, h, ...) -> sudah benar
        return d
    cut = toks[2].end()
    return d[:cut] + 'l' + d[cut:]


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def main():
    ns = '{http://www.w3.org/2000/svg}'
    tree = etree.parse(SRC)
    root = tree.getroot()
    vb = [float(v) for v in root.get('viewBox').split()]
    size = int(vb[2])
    fixed = 0
    for p in root.iter(ns + 'path'):
        n = fix_d(p.get('d'))
        fixed += n != p.get('d')
        p.set('d', n)
    for p in (os.path.join(ROOT, 'branding', 'akar_siaga.svg'), os.path.join(ROOT, 'app_src', 'assets', 'akar_siaga.svg')):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        tree.write(p, xml_declaration=True, encoding='utf-8')
    print(f'path diperbaiki: {fixed} dari {len(list(root.iter(ns + "path")))}')

    # ---- bukti: render versi diperbaiki (tanpa trik) == render versi asli dibaca benar ----
    import numpy as np
    w, h, a = load_paths(SRC, fix_first_m=True)
    _, _, b = load_paths(os.path.join(ROOT, 'branding', 'akar_siaga.svg'), fix_first_m=False)
    ia, ib = np.array(render(a, w, h, 400)), np.array(render(b, w, h, 400))
    diff = int((ia != ib).any(axis=2).sum())
    print(f'uji ekuivalensi: piksel berbeda = {diff}')
    if diff:
        sys.exit('perbaikan path TIDAK ekuivalen')

    # ---- pilih path logo (tanpa latar #0,#1,#8 dan tanpa goresan tipis #4 sub0) ----
    svg_paths = list(root.iter(ns + 'path'))
    logo_ids = [2, 3, 4, 5, 6, 7, 9]
    pale_ids = [3, 5, 6]

    def path_d(i):
        d = svg_paths[i].get('d')
        if i == 4:  # buang subpath 0 (goresan tipis); subpath 1 hanya segitiga kecil -> tulis ulang eksplisit
            subs = load_paths(os.path.join(ROOT, 'branding', 'akar_siaga.svg'), fix_first_m=False)[2][4][0]
            s1 = subs[1]
            return 'M' + 'L'.join(f'{x:.2f},{y:.2f}' for x, y in s1) + 'Z'
        return d

    colors = {i: svg_paths[i].get('fill') for i in range(len(svg_paths))}
    A = 'xmlns:android="http://schemas.android.com/apk/res/android"'

    def vec(width_dp, inner, scale=None):
        g0 = g1 = ''
        if scale:
            g0 = f'  <group android:scaleX="{scale}" android:scaleY="{scale}" android:pivotX="{size/2:g}" android:pivotY="{size/2:g}">\n'
            g1 = '  </group>\n'
        return (f'<?xml version="1.0" encoding="utf-8"?>\n<vector {A}\n    android:width="{width_dp}dp" android:height="{width_dp}dp"\n'
                f'    android:viewportWidth="{size}" android:viewportHeight="{size}">\n{g0}{inner}{g1}</vector>\n')

    def pth(i, fill=None):
        return f'    <path android:fillColor="{fill or colors[i]}" android:pathData="{path_d(i)}"/>\n'

    # adaptive icon
    write(f'{OUT_RES}/drawable/ic_launcher_foreground.xml', vec(108, ''.join(pth(i) for i in logo_ids), scale=0.60))
    bg = (f'    <path android:fillColor="{DARK}" android:pathData="M0,0H{size}V{size}H0Z"/>\n'
          f'    <path android:fillColor="{LIGHT}" android:pathData="M0,0H1764L0,1449Z"/>\n')
    write(f'{OUT_RES}/drawable/ic_launcher_background.xml', vec(108, bg))
    adaptive = (f'<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon {A}>\n'
                '    <background android:drawable="@drawable/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
                '    <monochrome android:drawable="@drawable/ic_launcher_foreground"/>\n</adaptive-icon>\n')
    write(f'{OUT_RES}/mipmap-anydpi-v26/ic_launcher.xml', adaptive)
    write(f'{OUT_RES}/mipmap-anydpi-v26/ic_launcher_round.xml', adaptive)
    # ikon notifikasi (monokrom putih; Android hanya memakai alpha)
    write(f'{OUT_RES}/drawable/ic_stat_akar.xml', vec(24, ''.join(pth(i, '#FFFFFF') for i in pale_ids)))
    # splash & warna
    write(f'{OUT_RES}/values/akar_colors.xml', f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="akar_green">{DARK.upper()}</color>\n</resources>\n')
    lb = ('<?xml version="1.0" encoding="utf-8"?>\n<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <item android:drawable="@color/akar_green"/>\n</layer-list>\n')
    write(f'{OUT_RES}/drawable/launch_background.xml', lb)
    write(f'{OUT_RES}/drawable-v21/launch_background.xml', lb)
    style31 = ('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
               '    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">\n'
               '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
               '        <item name="android:windowSplashScreenBackground">@color/akar_green</item>\n'
               '        <item name="android:windowSplashScreenAnimatedIcon">@drawable/ic_launcher_foreground</item>\n'
               '        <item name="android:windowSplashScreenIconBackgroundColor">@color/akar_green</item>\n'
               '    </style>\n'
               '    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">\n'
               '        <item name="android:windowBackground">?android:colorBackground</item>\n'
               '    </style>\n</resources>\n')
    write(f'{OUT_RES}/values-v31/styles.xml', style31)
    write(f'{OUT_RES}/values-night-v31/styles.xml', style31)

    # ---- PNG: ikon lama (API < 26) + pratinjau ----
    def two_tone(px, ss=3):
        k = px * ss / size
        im = Image.new('RGB', (px * ss,) * 2, DARK)
        ImageDraw.Draw(im).polygon([(0, 0), (1764 * k, 0), (0, 1449 * k)], fill=LIGHT)
        return im.resize((px, px), Image.LANCZOS).convert('RGBA')

    logo = [(subs, c) for i, (subs, c) in enumerate(load_paths(os.path.join(ROOT, 'branding', 'akar_siaga.svg'), fix_first_m=False)[2]) if i in logo_ids]
    s4 = load_paths(os.path.join(ROOT, 'branding', 'akar_siaga.svg'), fix_first_m=False)[2][4]
    logo = [(([s4[0][1]], s4[1]) if i == 4 else (subs, c)) for i, (subs, c) in
            [(i, p) for i, p in enumerate(load_paths(os.path.join(ROOT, 'branding', 'akar_siaga.svg'), fix_first_m=False)[2]) if i in logo_ids]]

    def icon(px, scale, shape):
        base = Image.alpha_composite(two_tone(px), render(logo, size, size, px, ss=2, pad=(1 - scale) / 2))
        m = Image.new('L', (px * 4,) * 2, 0)
        d = ImageDraw.Draw(m)
        box = (0, 0, px * 4 - 1, px * 4 - 1)
        d.ellipse(box, fill=255) if shape == 'round' else d.rounded_rectangle(box, radius=int(px * 4 * .22), fill=255)
        m = m.resize((px, px), Image.LANCZOS)
        out = Image.new('RGBA', (px, px), (0, 0, 0, 0))
        out.paste(base, (0, 0), m)
        return out

    for dens, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        os.makedirs(f'{OUT_RES}/mipmap-{dens}', exist_ok=True)
        icon(px, 0.80, 'square').save(f'{OUT_RES}/mipmap-{dens}/ic_launcher.png')
        icon(px, 0.72, 'round').save(f'{OUT_RES}/mipmap-{dens}/ic_launcher_round.png')
    icon(512, 0.80, 'square').save(os.path.join(ROOT, 'branding', 'play_store_512.png'))
    print('selesai: resource Android di branding/android/res')


if __name__ == '__main__':
    main()
