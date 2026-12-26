#!/usr/bin/env python3
"""
PHYSICS ARENA — Original Asset Generator (zero external dependencies)
Generates:
  - Stylized app icons (512x512, adaptive foreground/background) & splash logo
  - Seamless stylized PBR-friendly albedo textures for Sky Islands, Volcano Arena, Cloud Kingdom
  - Original 16-bit PCM WAV sound effects, upbeat party music loop & ambient tracks
"""
import math
import os
import random
import struct
import wave
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")
ICON_DIR = os.path.join(ROOT, "assets", "icons")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
SR = 22050

for d in (TEX_DIR, ICON_DIR, AUDIO_DIR):
    os.makedirs(d, exist_ok=True)


# ---------------------------------------------------------------------------
# Pure-Python PNG writer (RGBA8)
# ---------------------------------------------------------------------------
def write_png(path, w, h, pixels_rgba):
    def chunk(tag, data):
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(pixels_rgba[y * stride:(y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 6)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", ihdr))
        f.write(chunk(b"IDAT", idat))
        f.write(chunk(b"IEND", b""))


def clamp8(v):
    return max(0, min(255, int(v)))


def lerp(a, b, t):
    return a + (b - a) * t


def smooth(t):
    return t * t * (3.0 - 2.0 * t)


def make_grid(seed, size):
    rng = random.Random(seed)
    return [[rng.random() for _ in range(size)] for _ in range(size)]


def tile_noise(grid, x, y, freq):
    n = len(grid)
    gx = (x * freq) % n
    gy = (y * freq) % n
    x0 = int(gx) % n
    y0 = int(gy) % n
    x1 = (x0 + 1) % n
    y1 = (y0 + 1) % n
    fx = smooth(gx - int(gx))
    fy = smooth(gy - int(gy))
    v00 = grid[y0][x0]
    v10 = grid[y0][x1]
    v01 = grid[y1][x0]
    v11 = grid[y1][x1]
    return lerp(lerp(v00, v10, fx), lerp(v01, v11, fx), fy)


def fbm(grid, u, v, octaves=3, base_freq=4):
    val = 0.0
    amp = 0.5
    norm = 0.0
    freq = base_freq
    for _ in range(octaves):
        val += tile_noise(grid, u, v, freq) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return val / norm


def gen_texture(name, size, fn):
    buf = bytearray(size * size * 4)
    idx = 0
    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            r, g, b, a = fn(u, v)
            buf[idx] = clamp8(r)
            buf[idx + 1] = clamp8(g)
            buf[idx + 2] = clamp8(b)
            buf[idx + 3] = clamp8(a)
            idx += 4
    write_png(os.path.join(TEX_DIR, name), size, size, buf)


def generate_textures():
    s = 128
    g1 = make_grid(11, 16)
    g2 = make_grid(23, 16)
    g3 = make_grid(37, 16)
    g4 = make_grid(51, 16)

    # 1. Stylized vibrant grass with rich saturated greens (not washed out!)
    def grass_fn(u, v):
        n = fbm(g1, u, v, 3, 4)
        n2 = tile_noise(g2, u, v, 12)
        t = n * 0.7 + n2 * 0.3
        r = lerp(42, 86, t)
        g = lerp(128, 178, t)
        b = lerp(34, 62, t)
        if n2 > 0.80:
            r += 10; g += 14; b += 4
        return r, g, b, 255
    gen_texture("tex_grass.png", s, grass_fn)

    # 2. Warm earthy cobblestone plaza (readable contrast under sunlight)
    def cobble_fn(u, v):
        rows = 4
        cols = 4
        ry = v * rows
        row = int(ry)
        rx = u * cols + (0.5 if row % 2 else 0.0)
        fx = rx - int(rx)
        fy = ry - row
        dx = min(fx, 1.0 - fx)
        dy = min(fy, 1.0 - fy)
        edge = min(dx, dy)
        n = fbm(g2, u, v, 2, 4)
        stone_seed = ((int(rx) * 17 + row * 31) % 7) / 7.0
        if edge < 0.085:
            return 72 + n * 14, 68 + n * 14, 58 + n * 12, 255
        bevel = min(1.0, (edge - 0.085) / 0.14)
        shade = lerp(0.80, 1.04, bevel) * lerp(0.86, 1.05, stone_seed)
        r = (146 + n * 24) * shade
        g = (138 + n * 22) * shade
        b = (118 + n * 18) * shade
        return r, g, b, 255
    gen_texture("tex_cobble.png", s, cobble_fn)

    # 3. Deep lush turquoise ocean water with crisp subtle ripples (no blinding white blobs)
    def water_fn(u, v):
        w1 = math.sin((u * 2.0 + math.sin(v * math.tau) * 0.16) * math.tau)
        w2 = math.cos((v * 2.0 + math.cos(u * math.tau) * 0.16) * math.tau)
        n = fbm(g3, u, v, 3, 4)
        foam = max(0.0, (w1 * w2) * 0.5 + 0.5)
        crest = 1.0 if (foam * 0.55 + n * 0.45) > 0.80 else 0.0
        r = lerp(16, 48, n) + crest * 65
        g = lerp(108, 158, n) + crest * 42
        b = lerp(164, 208, n) + crest * 22
        return r, g, b, 255
    gen_texture("tex_water.png", s, water_fn)

    # 4. Chunky volcanic basalt stone
    def basalt_fn(u, v):
        rows = 2
        cols = 2
        ry = v * rows
        row = int(ry)
        rx = u * cols + (0.5 if row % 2 else 0.0)
        fx = rx - int(rx)
        fy = ry - row
        edge = min(fx, 1.0 - fx, fy, 1.0 - fy)
        n = fbm(g4, u, v, 3, 4)
        if edge < 0.06:
            return 34 + n * 12, 32 + n * 12, 42 + n * 14, 255
        bevel = min(1.0, (edge - 0.06) / 0.16)
        r = lerp(58, 98, n) * lerp(0.75, 1.08, bevel)
        g = lerp(56, 92, n) * lerp(0.75, 1.08, bevel)
        b = lerp(68, 112, n) * lerp(0.78, 1.10, bevel)
        return r, g, b, 255
    gen_texture("tex_basalt.png", s, basalt_fn)

    # 5. Glowing stylized lava swirls
    def lava_fn(u, v):
        swirl = math.sin((u * 2.0 + v * 1.0) * math.tau + fbm(g1, u, v, 3, 4) * 5.0)
        t = swirl * 0.5 + 0.5
        if t > 0.72:
            k = (t - 0.72) / 0.28
            return 255, lerp(196, 238, k), lerp(36, 110, k), 255
        elif t > 0.35:
            k = (t - 0.35) / 0.37
            return lerp(212, 248, k), lerp(60, 180, k), lerp(10, 32, k), 255
        else:
            k = t / 0.35
            return lerp(92, 192, k), lerp(16, 52, k), lerp(10, 16, k), 255
    gen_texture("tex_lava.png", s, lava_fn)

    # 6. Rich warm wood planks
    def wood_fn(u, v):
        plank = int(v * 6)
        fy = (v * 6) - plank
        grain = math.sin(u * math.tau * 2.0 + fbm(g2, u, v, 2, 4) * 6.0) * 0.5 + 0.5
        if fy < 0.08 or fy > 0.92:
            return 58, 34, 18, 255
        tint = 0.85 + ((plank * 19) % 5) * 0.05
        return (124 + grain * 34) * tint, (76 + grain * 24) * tint, (38 + grain * 14) * tint, 255
    gen_texture("tex_wood.png", s, wood_fn)

    # 7. Cloud Kingdom glowing rune stone
    def rune_fn(u, v):
        cx = u - 0.5
        cy = v - 0.5
        rad = math.sqrt(cx * cx + cy * cy)
        n = fbm(g3, u, v, 3, 4)
        base_r = lerp(42, 68, n)
        base_g = lerp(34, 54, n)
        base_b = lerp(52, 78, n)
        ring = abs(rad - 0.36) < 0.032 or abs(rad - 0.22) < 0.02
        spoke = (abs(cx) < 0.022 or abs(cy) < 0.022) and rad < 0.36
        if ring or spoke:
            return 64, 212, 238, 255
        return base_r, base_g, base_b, 255
    gen_texture("tex_rune_stone.png", s, rune_fn)

    # 8. Vibrant hazard / bouncy pad checker
    def pad_fn(u, v):
        cx = u - 0.5
        cy = v - 0.5
        d = math.sqrt(cx * cx + cy * cy)
        ring = int(d * 10.0) % 2
        if ring == 0:
            return 236, 174, 24, 255
        return 222, 56, 128, 255
    gen_texture("tex_jumppad.png", s, pad_fn)

    # 9. Moving platform chevron stripes (crisp blue & slate)
    def moving_fn(u, v):
        s_val = (u * 4.0 + v * 2.0) % 1.0
        if s_val < 0.45:
            return 28, 132, 198, 255
        return 52, 66, 98, 255
    gen_texture("tex_moving.png", s, moving_fn)

    # 10. Dirt / cliff underside
    def cliff_fn(u, v):
        strata = math.sin(v * math.tau * 3.0 + fbm(g4, u, v, 2, 4) * 2.0) * 0.5 + 0.5
        return lerp(92, 134, strata), lerp(62, 92, strata), lerp(40, 62, strata), 255
    gen_texture("tex_cliff.png", s, cliff_fn)

    # 11. Frozen Fortress crisp icy tile
    def ice_fn(u, v):
        n = fbm(g1, u, v, 3, 4)
        fx = (u * 4.0) % 1.0
        fy = (v * 4.0) % 1.0
        edge = min(fx, 1.0 - fx, fy, 1.0 - fy)
        crack = 0.0 if edge > 0.045 else 1.0
        r = lerp(110, 162, n) - crack * 28
        g = lerp(172, 214, n) - crack * 24
        b = lerp(218, 244, n) - crack * 10
        return r, g, b, 255
    gen_texture("tex_ice.png", s, ice_fn)

    # 12. Desert Temple warm sandstone blocks
    def sand_fn(u, v):
        ry = v * 4.0
        row = int(ry)
        fx = (u * 3.0 + (0.5 if row % 2 else 0.0)) % 1.0
        fy = ry - row
        edge = min(fx, 1.0 - fx, fy, 1.0 - fy)
        n = fbm(g2, u, v, 2, 4)
        if edge < 0.055:
            return 126, 86, 48, 255
        return lerp(176, 214, n), lerp(132, 168, n), lerp(76, 108, n), 255
    gen_texture("tex_sand.png", s, sand_fn)

    # 13. Neon City sleek dark cyberpunk deck with cyan grid
    def neon_fn(u, v):
        fx = (u * 4.0) % 1.0
        fy = (v * 4.0) % 1.0
        grid = fx < 0.07 or fy < 0.07
        if grid:
            return 42, 218, 255, 255
        n = fbm(g3, u, v, 2, 4)
        return lerp(26, 42, n), lerp(28, 46, n), lerp(48, 72, n), 255
    gen_texture("tex_neon.png", s, neon_fn)

    # 14. Space Station riveted metallic panel
    def space_fn(u, v):
        fx = (u * 2.0) % 1.0
        fy = (v * 2.0) % 1.0
        edge = min(fx, 1.0 - fx, fy, 1.0 - fy)
        n = fbm(g4, u, v, 2, 4)
        if edge < 0.05:
            return 44, 54, 72, 255
        stripe = abs(u - v) < 0.05 or abs((u + v) - 1.0) < 0.05
        if stripe and edge > 0.2:
            return 222, 152, 34, 255
        return lerp(96, 128, n), lerp(108, 142, n), lerp(128, 162, n), 255
    gen_texture("tex_space.png", s, space_fn)

    # 15. Jungle Ruins mossy carved stone
    def moss_fn(u, v):
        n = fbm(g1, u, v, 3, 4)
        fx = (u * 3.0) % 1.0
        fy = (v * 3.0) % 1.0
        if min(fx, 1.0 - fx, fy, 1.0 - fy) < 0.07:
            return 34, 68, 32, 255
        if n > 0.60:
            return lerp(54, 84, n), lerp(118, 152, n), lerp(44, 68, n), 255
        return lerp(92, 118, n), lerp(96, 122, n), lerp(82, 102, n), 255
    gen_texture("tex_moss.png", s, moss_fn)

    # 16. Toy Factory colorful painted block pattern
    def toy_fn(u, v):
        cx = (u * 2.0) % 1.0 - 0.5
        cy = (v * 2.0) % 1.0 - 0.5
        cell = (int(u * 2.0) + int(v * 2.0)) % 2
        stud = math.sqrt(cx * cx + cy * cy) < 0.24
        if cell == 0:
            return (235, 86, 92, 255) if stud else (206, 56, 68, 255)
        return (248, 198, 62, 255) if stud else (218, 162, 36, 255)
    gen_texture("tex_toy.png", s, toy_fn)


# ---------------------------------------------------------------------------
# Stylized App Icons & Splash Logo
# ---------------------------------------------------------------------------
def draw_disc(buf, size, cx, cy, r, col, soft=2.0):
    x0 = max(0, int(cx - r - soft))
    x1 = min(size, int(cx + r + soft + 1))
    y0 = max(0, int(cy - r - soft))
    y1 = min(size, int(cy + r + soft + 1))
    for y in range(y0, y1):
        for x in range(x0, x1):
            d = math.sqrt((x - cx) ** 2 + (y - cy) ** 2)
            if d <= r + soft:
                a = 1.0 if d <= r else max(0.0, 1.0 - (d - r) / soft)
                sa = (col[3] / 255.0) * a
                i = (y * size + x) * 4
                da = buf[i + 3] / 255.0
                out_a = sa + da * (1.0 - sa)
                if out_a > 0:
                    for c in range(3):
                        buf[i + c] = clamp8((col[c] * sa + buf[i + c] * da * (1.0 - sa)) / out_a)
                    buf[i + 3] = clamp8(out_a * 255.0)


def generate_icons():
    size = 512

    # Background: vibrant sky-blue to purple-indigo radial gradient with sunburst rays
    bg = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            nx = (x - size * 0.5) / (size * 0.5)
            ny = (y - size * 0.5) / (size * 0.5)
            d = min(1.4, math.sqrt(nx * nx + ny * ny))
            ang = math.atan2(ny, nx)
            ray = 0.08 if (int((ang + math.pi) / (math.pi / 6.0)) % 2 == 0) else 0.0
            t = max(0.0, min(1.0, d * 0.85))
            r = lerp(34, 88, t) + ray * 120
            g = lerp(196, 36, t) + ray * 140
            b = lerp(255, 168, t) + ray * 80
            i = (y * size + x) * 4
            bg[i] = clamp8(r); bg[i + 1] = clamp8(g); bg[i + 2] = clamp8(b); bg[i + 3] = 255
    write_png(os.path.join(ICON_DIR, "icon_background.png"), size, size, bg)

    # Foreground: glowing stylized arena ring + heroic chibi bomb-brawler emblem
    fg = bytearray(size * size * 4)
    cx = cy = size * 0.5
    # Shockwave ring
    for y in range(size):
        for x in range(size):
            d = math.sqrt((x - cx) ** 2 + (y - cy) ** 2)
            if 138 < d < 176:
                a = 1.0 - abs(d - 157) / 19.0
                i = (y * size + x) * 4
                fg[i] = 255; fg[i + 1] = 216; fg[i + 2] = 68; fg[i + 3] = clamp8(a * 220)
    # Central glossy energy orb hero head
    draw_disc(fg, size, cx, cy + 16, 118, (20, 26, 48, 255), 3.0)
    draw_disc(fg, size, cx, cy + 12, 108, (255, 104, 58, 255), 3.0)
    draw_disc(fg, size, cx - 28, cy - 26, 56, (255, 178, 86, 200), 18.0)
    draw_disc(fg, size, cx - 34, cy - 42, 22, (255, 250, 220, 220), 6.0)
    # Visor / expressive cartoon eyes
    draw_disc(fg, size, cx - 36, cy + 14, 24, (24, 28, 52, 255), 2.0)
    draw_disc(fg, size, cx + 36, cy + 14, 24, (24, 28, 52, 255), 2.0)
    draw_disc(fg, size, cx - 28, cy + 6, 9, (120, 250, 255, 255), 1.5)
    draw_disc(fg, size, cx + 44, cy + 6, 9, (120, 250, 255, 255), 1.5)
    # Crown/star crest on top
    draw_disc(fg, size, cx, cy - 116, 36, (255, 212, 48, 255), 3.0)
    draw_disc(fg, size, cx, cy - 122, 16, (255, 255, 210, 255), 4.0)
    write_png(os.path.join(ICON_DIR, "icon_foreground.png"), size, size, fg)

    # Combined 512 icon
    combo = bytearray(bg)
    for i in range(0, len(combo), 4):
        sa = fg[i + 3] / 255.0
        for c in range(3):
            combo[i + c] = clamp8(fg[i + c] * sa + combo[i + c] * (1.0 - sa))
        combo[i + 3] = 255
    write_png(os.path.join(ICON_DIR, "icon_512.png"), size, size, combo)
    write_png(os.path.join(ICON_DIR, "splash_logo.png"), size, size, combo)


# ---------------------------------------------------------------------------
# Original Synthesized Audio (SFX + Party Music Loop + Ambient)
# ---------------------------------------------------------------------------
def clamp_s(x):
    return max(-1.0, min(1.0, x))


def save_wav(name, samples):
    path = os.path.join(AUDIO_DIR, name)
    data = bytearray()
    for s in samples:
        data += struct.pack("<h", int(clamp_s(s) * 29000))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(data)


def osc_tri(p):
    return 2.0 * abs(2.0 * (p - math.floor(p + 0.5))) - 1.0


def osc_saw(p):
    return 2.0 * (p - math.floor(p + 0.5))


def osc_sq(p, pw=0.5):
    return 1.0 if (p - math.floor(p)) < pw else -1.0


def note_freq(midi):
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def generate_audio():
    rnd = random.Random(2026)

    # Jump (bouncy boing!)
    n = int(SR * 0.18)
    save_wav("sfx_jump.wav", [
        math.sin(2.0 * math.pi * (240.0 + 460.0 * (i / n) ** 0.7) * (i / SR)) * 0.55 * math.exp(-i / (SR * 0.08))
        for i in range(n)
    ])

    # Land thud
    n = int(SR * 0.11)
    save_wav("sfx_land.wav", [
        (math.sin(2.0 * math.pi * (125.0 - 70.0 * i / n) * (i / SR)) * 0.65 + rnd.uniform(-1, 1) * 0.15) * math.exp(-i / (SR * 0.032))
        for i in range(n)
    ])

    # Slide swoosh
    n = int(SR * 0.22)
    lp = 0.0
    sl = []
    for i in range(n):
        t = i / n
        lp = lp * 0.8 + rnd.uniform(-1, 1) * 0.2
        sl.append(lp * 1.4 * math.sin(math.pi * t))
    save_wav("sfx_slide.wav", sl)

    # Punch / Attack swing
    n = int(SR * 0.14)
    save_wav("sfx_attack.wav", [
        (rnd.uniform(-1, 1) * 0.45 + math.sin(2.0 * math.pi * (380 - 240 * i / n) * (i / SR)) * 0.5) * math.exp(-i / (SR * 0.045))
        for i in range(n)
    ])

    # Impact hit (punchy comic smack!)
    n = int(SR * 0.20)
    save_wav("sfx_hit.wav", [
        (math.sin(2.0 * math.pi * (220 - 150 * i / n) * (i / SR)) * 0.75 + osc_sq((520 - 300 * i / n) * (i / SR)) * 0.22 + rnd.uniform(-1, 1) * 0.35) * math.exp(-i / (SR * 0.048))
        for i in range(n)
    ])

    # Throw whoosh
    n = int(SR * 0.16)
    save_wav("sfx_throw.wav", [
        (osc_tri((280 + 440 * i / n) * (i / SR)) * 0.38 + rnd.uniform(-1, 1) * 0.28) * math.sin(math.pi * i / n)
        for i in range(n)
    ])

    # Bounce boing
    n = int(SR * 0.24)
    save_wav("sfx_bounce.wav", [
        math.sin(2.0 * math.pi * (280 + 260 * math.sin(i / SR * 38.0) * math.exp(-i / (SR * 0.12))) * (i / SR)) * 0.55 * math.exp(-i / (SR * 0.11))
        for i in range(n)
    ])

    # Explosion boom
    n = int(SR * 0.58)
    lp = 0.0
    ex = []
    for i in range(n):
        t = i / SR
        lp = lp * 0.87 + rnd.uniform(-1, 1) * 0.13
        sub = math.sin(2.0 * math.pi * (110.0 * math.exp(-t * 4.8)) * t) * 0.85
        ex.append((lp * 2.1 + sub) * math.exp(-t * 4.4))
    save_wav("sfx_explosion.wav", ex)

    # Freeze crystal chime
    n = int(SR * 0.38)
    save_wav("sfx_freeze.wav", [
        (math.sin(2.0 * math.pi * 1046.5 * i / SR) * 0.35 + math.sin(2.0 * math.pi * 1567.9 * i / SR) * 0.28 + rnd.uniform(-1, 1) * 0.18) * math.exp(-i / (SR * 0.14))
        for i in range(n)
    ])

    # Special ability power-up chord
    n = int(SR * 0.34)
    save_wav("sfx_ability.wav", [
        (osc_tri((392 + 260 * i / n) * i / SR) * 0.4 + math.sin(2.0 * math.pi * (587 + 340 * i / n) * i / SR) * 0.35) * math.sin(math.pi * min(1.0, i / (SR * 0.04))) * math.exp(-i / (SR * 0.16))
        for i in range(n)
    ])

    # Shield block clink
    n = int(SR * 0.22)
    save_wav("sfx_shield.wav", [
        (math.sin(2.0 * math.pi * 784 * i / SR) * 0.4 + math.sin(2.0 * math.pi * 1174 * i / SR) * 0.35) * math.exp(-i / (SR * 0.09))
        for i in range(n)
    ])

    # KO ring-out splash/whistle
    n = int(SR * 0.45)
    save_wav("sfx_ko.wav", [
        (math.sin(2.0 * math.pi * (680 - 520 * (i / n) ** 0.7) * i / SR) * 0.45 + rnd.uniform(-1, 1) * 0.16) * math.exp(-i / (SR * 0.22))
        for i in range(n)
    ])

    # UI click
    n = int(SR * 0.06)
    save_wav("sfx_ui.wav", [
        math.sin(2.0 * math.pi * (620 + 280 * i / n) * i / SR) * 0.35 * math.exp(-i / (SR * 0.02))
        for i in range(n)
    ])

    # Countdown beep & Match start fanfare
    n = int(SR * 0.18)
    save_wav("sfx_countdown.wav", [
        osc_tri(523.25 * i / SR) * 0.45 * math.exp(-i / (SR * 0.09))
        for i in range(n)
    ])
    n = int(SR * 0.55)
    save_wav("sfx_start.wav", [
        (osc_tri(note_freq(72 if i < n * 0.33 else (76 if i < n * 0.66 else 84)) * i / SR) * 0.42
         + math.sin(2.0 * math.pi * note_freq(60) * i / SR) * 0.25) * math.exp(-(i % int(n / 3 + 1)) / (SR * 0.18))
        for i in range(n)
    ])

    # Victory & Defeat jingles
    def make_jingle(name, notes):
        out = []
        seg = int(SR * 0.16)
        for m in notes:
            f = note_freq(m)
            for i in range(seg):
                t = i / SR
                out.append((osc_tri(f * t) * 0.42 + math.sin(2.0 * math.pi * f * 2.0 * t) * 0.15) * math.exp(-t * 5.2))
        save_wav(name, out)

    make_jingle("sfx_victory.wav", [60, 64, 67, 72, 76, 79])
    make_jingle("sfx_defeat.wav", [64, 62, 60, 55, 52])

    # Upbeat looping party music (~6.4s loop at 125 BPM)
    bpm = 125.0
    beat_s = 60.0 / bpm
    step_s = beat_s * 0.5
    steps = 32
    melody = [72, 76, 79, 84, 79, 76, 74, 77, 81, 84, 81, 77, 71, 74, 79, 83,
              72, 76, 79, 84, 86, 84, 79, 76, 74, 77, 81, 79, 76, 74, 72, 0]
    bass =   [48, 48, 55, 48, 53, 53, 48, 53, 55, 55, 50, 55, 48, 52, 55, 52]
    total = int(steps * step_s * SR)
    music = [0.0] * total
    for st in range(steps):
        start = int(st * step_s * SR)
        m_note = melody[st]
        b_note = bass[(st // 2) % len(bass)]
        length = int(step_s * SR)
        for j in range(length):
            idx = start + j
            if idx >= total:
                break
            t = j / SR
            val = 0.0
            if m_note > 0:
                mf = note_freq(m_note)
                val += (osc_tri(mf * t) * 0.22 + math.sin(2.0 * math.pi * mf * 2.0 * t) * 0.06) * math.exp(-t * 6.5)
            bf = note_freq(b_note)
            val += math.sin(2.0 * math.pi * bf * t) * 0.28 * math.exp(-t * 4.0)
            # Soft bouncy kick on even beats
            if st % 2 == 0:
                kf = 120.0 * math.exp(-t * 28.0) + 42.0
                val += math.sin(2.0 * math.pi * kf * t) * 0.30 * math.exp(-t * 14.0)
            # Crisp shaker hi-hat on off-beats
            if st % 2 == 1:
                val += rnd.uniform(-1, 1) * 0.08 * math.exp(-t * 36.0)
            music[idx] = val * 0.72
    save_wav("music_party.wav", music)

    # Gentle atmospheric wind/island ambience (~3.5s seamless loop)
    amb_n = int(SR * 3.5)
    lp = 0.0
    amb = []
    for i in range(amb_n):
        ph = i / amb_n * math.tau
        lp = lp * 0.96 + rnd.uniform(-1, 1) * 0.04
        swell = 0.65 + 0.35 * math.sin(ph)
        amb.append(lp * 0.45 * swell)
    save_wav("amb_arena.wav", amb)


if __name__ == "__main__":
    print("Generating Physics Arena textures...")
    generate_textures()
    print("Generating Physics Arena icons & splash...")
    generate_icons()
    print("Generating Physics Arena SFX, music & ambience...")
    generate_audio()
    print("Done! Assets written to assets/")
