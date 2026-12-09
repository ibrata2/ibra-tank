#!/usr/bin/env python3
"""يولّد أصوات IBRA TANK (مدفع، رشاش، انفجارات، محرك…) كملفات WAV — بدون أي ملفات خارجية.
التشغيل: python3 tools/gen_audio.py  (يكتب بمجلد audio/)"""
import numpy as np, wave, os

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'audio')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def env(x, a=0.003, dec=0.5, curve=1.0):
    n = len(x); tt = np.arange(n) / SR
    e = np.minimum(1, tt / max(a, 1e-4)) * np.exp(-tt / max(dec, 1e-4)) ** curve
    return x * e
def lp(x, fc):  # لو باس بسيط (مرشحين متتاليين)
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x); s = 0.0
    for _ in range(2):
        out = np.empty_like(x)
        for i, v in enumerate(x):
            s = (1 - a) * v + a * s; out[i] = s
        x = out
    return x
def lp_sweep(x, f0, f1):
    n = len(x); fcs = f0 * (f1 / f0) ** (np.arange(n) / n)
    out = np.empty_like(x); s1 = s2 = 0.0
    for i in range(n):
        a = np.exp(-2 * np.pi * fcs[i] / SR)
        s1 = (1 - a) * x[i] + a * s1; s2 = (1 - a) * s1 + a * s2; out[i] = s2
    return out
def hp(x, fc): return x - lp(x, fc)
def bp(x, lo, hi): return hp(lp(x, hi), lo)
def sine(f0, d, f1=None):
    tt = t(d); f = f0 if f1 is None else f0 * (f1 / f0) ** (tt / d)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def reverb(x, dec=1.2, mix=0.25, pre=0.02):
    n = int(SR * dec * 1.5)
    ir = rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / SR / (dec / 4))
    ir = lp(ir, 3500); ir[:int(pre * SR)] = 0; ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = np.convolve(x, ir)
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    return dry * (1 - mix) + wet * mix
def sat(x, k=1.5): return np.tanh(x * k) / np.tanh(k)
def norm(x, peak=0.9): return x / (np.max(np.abs(x)) + 1e-9) * peak
def pad(x, d): return np.concatenate([x, np.zeros(int(SR * d))])
def mix(*xs):
    n = max(len(a) for a in xs); out = np.zeros(n)
    for a in xs: out[:len(a)] += a
    return out
def save(name, x, peak=0.9, stereo=False):
    x = norm(x, peak)
    # تلاشي آخر 30 مللي حتى ما يطگ
    f = min(len(x), int(SR * 0.03)); x[-f:] *= np.linspace(1, 0, f)
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
    print('wrote', name, round(len(x) / SR, 2), 's')

def boom(size=1.0, dur=1.6):
    body = env(lp_sweep(noise(dur), 1800 * size ** 0.3, 60), 0.002, 0.35 * size)
    thump = env(sine(70 / size ** 0.2, dur, 28), 0.002, 0.28 * size) * 1.4
    crack = env(hp(noise(0.12), 2000), 0.0005, 0.03) * 0.7
    rumble = env(lp(noise(dur), 120), 0.05, 0.6 * size) * 1.2
    return sat(mix(body, thump, crack, rumble), 1.8)

save('cannon', reverb(mix(boom(1.0, 1.4), env(bp(noise(0.25), 400, 2500), 0.0005, 0.05) * 0.8), 1.6, 0.3))
save('cannon_big', reverb(boom(1.4, 1.8), 2.0, 0.32))
save('mg', mix(env(bp(noise(0.11), 700, 6000), 0.0005, 0.025) * 1.2, env(sine(130, 0.08, 60), 0.0005, 0.02) * 0.8), 0.7)
save('rocket', reverb(mix(env(bp(noise(1.0), 300, 2600), 0.04, 0.35), env(lp_sweep(noise(1.0), 3000, 400), 0.01, 0.5) * 0.6), 0.9, 0.2), 0.75)
save('rail', reverb(mix(env(sine(1800, 0.6, 110), 0.001, 0.18) * 0.5, env(hp(noise(0.5), 3500), 0.001, 0.08), env(sine(60, 0.7, 30), 0.002, 0.25) * 1.2), 1.4, 0.35))
for nm, sz in [('explosion_s', 0.7), ('explosion_m', 1.1), ('explosion_l', 1.7)]:
    x = boom(sz, 1.2 + sz)
    debris = np.zeros(int(SR * (1.2 + sz)))
    for _ in range(int(8 * sz)):  # حجارة وحديد يطيح بعد الانفجار
        at = int(SR * rng.uniform(0.15, 0.9 + sz * 0.4)); d = env(bp(noise(0.05), 1500, 7000), 0.0005, 0.012) * rng.uniform(0.05, 0.18)
        debris[at:at + len(d)] += d[:len(debris) - at]
    save(nm, reverb(mix(x, debris), 1.5 + sz, 0.3))
save('enemy_bullet', mix(env(bp(noise(0.08), 1200, 7000), 0.0005, 0.018), env(sine(200, 0.05, 90), 0.0005, 0.01) * 0.4), 0.55)
save('enemy_shell', reverb(boom(0.8, 1.2), 1.4, 0.35), 0.75)
save('enemy_rocket', reverb(env(bp(noise(0.7), 400, 2200), 0.03, 0.3), 0.8, 0.25), 0.6)
save('ping', mix(env(sine(2400, 0.25, 1700), 0.0005, 0.06) * 0.6, env(sine(3600, 0.2, 3000), 0.0005, 0.03) * 0.3, env(hp(noise(0.05), 3000), 0.0005, 0.008) * 0.5), 0.5)
save('hit', mix(env(hp(noise(0.15), 2500), 0.0005, 0.03), env(sine(300, 0.1, 150), 0.0005, 0.02) * 0.4), 0.5)
save('metal', reverb(mix(env(sine(420, 0.5, 400) + sine(1130, 0.5, 1100) * 0.6 + sine(2300, 0.5) * 0.3, 0.0005, 0.12), env(hp(noise(0.08), 2000), 0.0005, 0.02)), 0.8, 0.3), 0.6)
save('thud', env(lp(noise(0.3), 300), 0.001, 0.06) + env(sine(90, 0.3, 50), 0.001, 0.08), 0.6)
def chime(notes, dur, gap, shape='tri'):
    out = np.zeros(int(SR * (gap * len(notes) + dur)))
    for i, f in enumerate(notes):
        tt = t(dur); w = 2 * np.abs(2 * ((tt * f) % 1) - 1) - 1 if shape == 'tri' else np.sign(np.sin(2 * np.pi * f * tt)) * 0.5
        s = env(w + 0.3 * np.sin(2 * np.pi * f * 2 * tt), 0.004, dur / 3)
        at = int(SR * i * gap); out[at:at + len(s)] += s
    return reverb(out, 0.8, 0.2)
save('pickup', chime([660, 880, 1320], 0.22, 0.07), 0.5)
save('levelup', chime([523, 659, 784, 1046, 1318], 0.35, 0.09, 'sq'), 0.45)
save('mission', chime([392, 523, 659, 784, 1046], 0.45, 0.12), 0.55)
save('click', env(sine(1200, 0.05, 900), 0.0005, 0.012), 0.35)
save('grenade_throw', env(bp(noise(0.25), 500, 3000), 0.05, 0.08), 0.35)
save('whistle', env(sine(2200, 0.9, 700), 0.2, 0.6) * 0.6, 0.35)
save('scream', env(sine(520, 0.5, 220) * (1 + 0.3 * np.sin(2 * np.pi * 7 * t(0.5))), 0.02, 0.2) + env(bp(noise(0.5), 600, 2400), 0.02, 0.15) * 0.3, 0.3)
save('crate', mix(chime([440, 660], 0.18, 0.05) * 0.8, env(lp(noise(0.1), 800), 0.001, 0.03)), 0.45)

def loop(x, xf=0.25):  # حلقة بدون قطع: نمزج النهاية بالبداية
    n = int(SR * xf); a = x[:n]; b = x[-n:]; r = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = a * r + b * (1 - r)
    return y
# محرك ديزل: نبضات منتظمة + تشويش منخفض (اللعبة تغيّر الطبقة حسب السرعة)
d = 3.0; tt = t(d)
pulse = np.sin(2 * np.pi * 32 * tt); pulse = np.sign(pulse) * np.abs(pulse) ** 0.4
eng = lp(pulse, 220) * 0.8 + lp(noise(d), 160) * 0.9 + np.sin(2 * np.pi * 64 * tt) * 0.25
eng *= 1 + 0.15 * np.sin(2 * np.pi * 8 * tt)
save('engine_loop', loop(sat(eng, 1.3)), 0.6)
tracks = np.zeros(int(SR * d))
for i in range(0, len(tracks), int(SR / 11)):  # طگطگة الجنزير
    c = env(bp(noise(0.03), 600, 3500), 0.0005, 0.008) * rng.uniform(0.5, 1); tracks[i:i + len(c)] += c[:len(tracks) - i]
save('tracks_loop', loop(tracks + lp(noise(d), 400) * 0.3), 0.45)
wind = lp(noise(6.0), 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.15 * t(6.0)))
save('wind_loop', loop(wind, 0.8), 0.35)
hel = np.sign(np.sin(2 * np.pi * 18 * t(2.0))) * 0.5 + lp(noise(2.0), 300)
save('heli_loop', loop(lp(hel, 500)), 0.5)
fire = lp(noise(4.0), 900) * 0.5
for i in range(60):
    at = int(rng.uniform(0, 3.9) * SR); c = env(hp(noise(0.02), 2000), 0.0003, 0.004) * rng.uniform(0.3, 1); fire[at:at + len(c)] += c
save('fire_loop', loop(fire, 0.4), 0.4)
