"""
sound.py - the film's music and sounds, all of them made here from nothing (no library, no licence to ask for).
  "<Blender>/5.3/python/bin/python.exe" tools/film/sound.py <out.wav>
48 kHz, stereo. The times come from cut.json. The spine is the father's horn: once whole, once broken off, once far away.
"""
import json, math, os, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
CUT = json.load(open(os.path.join(HERE, "cut.json"), encoding="utf-8"))
R = 48000; LONG = CUT["seconds"]; N = int(R * LONG)
rng = np.random.default_rng(11)
T = np.arange(N) / R
bus = {k: np.zeros((N, 2)) for k in ("dry", "hall", "wide")}


def put(name, sound, at, loud=1.0, pan=0.0):
	"""lays a sound (one row, or two) on a bus; pan -1 left, 1 right"""
	s = np.asarray(sound, float); s = s[:, None] * np.array([math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)]) * 1.414 if s.ndim == 1 else s
	i = int(at * R); a, z = max(i, 0), min(i + len(s), N)
	if z > a: bus[name][a:z] += s[a - i:z - i] * loud


def time(seconds): return np.arange(int(seconds * R)) / R
def noise(n): return rng.standard_normal(n)
def ramp(t, a, z): x = np.clip((t - a) / max(z - a, 1e-9), 0, 1); return x * x * (3 - 2 * x)


def band(x, lo=None, hi=None, order=2):
	"""a soft band out of a sound, by its spectrum"""
	n = len(x); X = np.fft.rfft(x, axis=0); f = np.fft.rfftfreq(n, 1 / R) + 1e-6; g = np.ones(len(f))
	if lo: g *= 1 / np.sqrt(1 + (lo / f) ** (2 * order))
	if hi: g *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
	return np.fft.irfft(X * (g[:, None] if X.ndim == 2 else g), n, axis=0)


def sweep(x, low, high, steps=48):
	"""a sound through a filter that moves: low, high are curves as long as the sound"""
	n = len(x); size = n // steps + 1; out = np.zeros(n); w = np.hanning(size * 2)
	for k in range(-1, steps + 1):
		a = k * size; i, j = max(a, 0), min(a + size * 2, n)
		if j <= i: continue
		m = min((i + j) // 2, n - 1); out[i:j] += band(x[i:j] * w[i - a:j - a], low[m], high[m], 3)
	return out


def saw(freq, t, voices=7, spread=0.006, top=40):
	"""many strings on one note"""
	out = np.zeros((len(t), 2)); f = np.broadcast_to(freq, t.shape)
	for v in range(voices):
		d = 1 + spread * (v - (voices - 1) / 2) / max(voices - 1, 1) * 2; ph = 2 * np.pi * np.cumsum(f * d) / R + rng.uniform(0, 6.28)
		s = np.zeros(len(t))
		for k in range(1, top):
			if k * f.max() * d > 9000: break
			s += np.sin(k * ph) / k
		p = v / max(voices - 1, 1); out[:, 0] += s * math.cos(p * math.pi / 2); out[:, 1] += s * math.sin(p * math.pi / 2)
	return out / voices


# ------------------------------------------------------------------ the horn
def horn(notes, seconds, cut=None):
	"""notes: [from, to, pitch, how hard]; cut: the breath is taken away at this moment"""
	t = time(seconds); n = len(t); blow = np.zeros(n); pitch = np.full(n, notes[0][2], float)
	for a, b, hz, hard in notes:
		on = t >= a; pitch = np.where(on, hz * (1 - 0.055 * np.exp(-np.maximum(t - a, 0) / 0.055)), pitch)
		env = hard * ramp(t, a, a + 0.12) * (1 - ramp(t, b - 0.45, b)) * (0.88 + 0.12 * ramp(t, a + 0.5, a + 1.7)); blow = np.where(on & (t < b), env, np.where(on, 0, blow))
	swell = ramp(t, notes[-1][0] + 0.8, notes[-1][0] + 1.8)
	pitch = pitch * (1 + swell * 0.0045 * np.sin(2 * np.pi * 4.6 * t) + 0.0016 * np.sin(2 * np.pi * 0.9 * t + 1))
	if cut:
		e = ramp(t, cut, cut + 0.16); blow = blow * (1 - e); pitch = pitch * (1 - 0.10 * ramp(t, cut - 0.05, cut + 0.16))
	ph = 2 * np.pi * np.cumsum(pitch) / R; s = np.zeros(n)
	for k in range(1, 20):
		f = k * pitch; bright = (blow + 1e-6) ** (0.5 + 0.28 * k); body = 1 / (1 + ((f - 520) / 430) ** 2) + 0.18 + 0.10 / (1 + ((f - 1250) / 300) ** 2)
		s += bright * body * k ** -0.6 * np.sin(k * ph + 0.091 * k * k)
	return s * 0.5 + band(noise(n), 200, 1800) * 0.05 * blow


D3, A3, D4 = 146.83, 220.0, 293.66
CALL = [[0.05, 0.75, D3, 0.78], [0.80, 3.3, A3, 1.0]]


# ------------------------------------------------------------------ strokes
def drum(size=1.0, hard=1.0):
	"""a great war drum: the skin drops in pitch, the stick clicks, the shell hums"""
	t = time(1.9 * size); f = 44 / size + 62 / size * np.exp(-t / 0.045); ph = 2 * np.pi * np.cumsum(f) / R
	s = np.sin(ph) * np.exp(-t / (0.42 * size)) + 0.45 * np.sin(1.59 * ph + 0.4) * np.exp(-t / (0.16 * size)) + 0.25 * np.sin(2.14 * ph) * np.exp(-t / (0.10 * size)) + 0.18 * np.sin(2.65 * ph) * np.exp(-t / 0.07)
	s += band(noise(len(t)), 90, 700) * np.exp(-t / 0.055) * 0.9 * hard + band(noise(len(t)), 1200, 5000) * np.exp(-t / 0.008) * 0.6 * hard + band(noise(len(t)), 420, 1900) * np.exp(-t / 0.030) * 1.35 * hard
	return np.tanh(s * 1.7 * (0.7 + 0.5 * hard)) * 0.8


def stick(hard=1.0):
	t = time(0.35); ph = 2 * np.pi * np.cumsum(175 + 90 * np.exp(-t / 0.02)) / R
	return (np.sin(ph) * np.exp(-t / 0.07) + band(noise(len(t)), 400, 3500) * np.exp(-t / 0.03) * 0.9) * hard * 0.6


def deep(seconds=2.2, a=62, b=27):
	t = time(seconds); f = b + (a - b) * np.exp(-t / 0.35); return np.tanh(1.6 * np.sin(2 * np.pi * np.cumsum(f) / R)) * np.exp(-t / (seconds * 0.33))


def brass(note, seconds, hard=1.0):
	"""the great low breath of many horns together"""
	t = time(seconds); out = np.zeros((len(t), 2)); env = ramp(t, 0, 0.05) * np.exp(-np.maximum(t - 0.22, 0) / (seconds * 0.34))
	for m, g in ((1, 1.0), (2, 0.9), (3, 0.5), (4, 0.35)):
		out += saw(note * m * (1 + 0.012 * np.exp(-t / 0.05)), t, 5, 0.008, 30) * g
	hi = 260 + 1900 * hard * env; o = np.stack([sweep(out[:, c], np.full(len(t), 25.0), hi, 40) for c in (0, 1)], 1)
	return np.tanh(o * env[:, None] * 2.4) * 0.62


def rise(seconds, lo=300, hi=6500):
	t = time(seconds); u = t / seconds; s = sweep(noise(len(t)), lo * (hi / lo) ** u * 0.55, lo * (hi / lo) ** u * 1.6, 60) * u ** 2.2
	tone = np.sin(2 * np.pi * np.cumsum(110 * 2 ** (u * 1.5)) / R) * u ** 3 * 0.18 * (0.7 + 0.3 * np.sin(2 * np.pi * (6 + 9 * u) * t)); return s * 1.5 + tone


def whoosh(seconds=0.5, top=2600):
	t = time(seconds); u = t / seconds; c = 250 + top * np.exp(-((u - 0.55) / 0.2) ** 2); return sweep(noise(len(t)), c * 0.5, c * 1.5, 30) * np.exp(-((u - 0.55) / 0.22) ** 2) * 1.6


def metal(modes, seconds, decay):
	t = time(seconds); s = np.zeros(len(t))
	for f, g in modes: s += g * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (decay * (300 / f) ** 0.5))
	return s


def clank(k=1.0):
	f = rng.uniform(380, 620) * k; return metal([(f, 1), (f * 2.76, 0.7), (f * 5.4, 0.45), (f * 1.52, 0.5), (f * 8.9, 0.25)], 0.5, 0.06) + band(noise(int(0.5 * R)), 900, 6000) * np.exp(-time(0.5) / 0.012) * 0.7


def bell(note=146.8, seconds=6.0):
	return metal([(note * 0.5, 0.8), (note, 1.0), (note * 1.19, 0.75), (note * 1.5, 0.45), (note * 2, 0.7), (note * 2.51, 0.3), (note * 2.66, 0.25), (note * 3.01, 0.3), (note * 4.17, 0.2), (note * 5.43, 0.12)], seconds, seconds * 0.30) * 0.35 + 0


def heart(): 
	t = time(0.5); a = lambda f0, f1, d: np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / 0.03)) / R) * np.exp(-t / d)
	s = np.zeros(int(0.9 * R)); n = len(t); s[:n] += a(80, 42, 0.085); i = int(0.27 * R); s[i:i + n] += 0.7 * a(95, 52, 0.06); return np.tanh(s * 1.8)


def breath(seconds, out=True):
	t = time(seconds); u = t / seconds; e = np.sin(np.pi * np.clip(u, 0, 1)) ** 1.5; c = 900 - 350 * u if out else 600 + 500 * u
	return (sweep(noise(len(t)), np.full(len(t), 0) + c * 0.45, c * 1.9, 24) + 0.5 * band(noise(len(t)), 2200, 5200)) * e * (0.85 + 0.15 * np.sin(2 * np.pi * 23 * t))


def step(soft=1.0):
	t = time(0.22); return (band(noise(len(t)), 160, 900) * np.exp(-t / 0.035) + 0.45 * band(noise(len(t)), 1500, 5200) * np.exp(-((t - 0.03) / 0.03) ** 2)) * soft


def leaves(hard=1.0):
	"""a heavy foot in dead leaves"""
	t = time(0.26); n = len(t); crisp = band(noise(n), 1400, 8000) * np.exp(-((t - 0.05) / 0.045) ** 2) * (0.4 + 0.6 * (rng.uniform(0, 1, n) > 0.55)); low = np.sin(2 * np.pi * np.cumsum(48 + 60 * np.exp(-t / 0.02)) / R) * np.exp(-t / 0.06)
	return (crisp * 0.55 + band(noise(n), 150, 700) * np.exp(-t / 0.04) * 0.8 + low * 1.1) * hard


def twig(hard=1.0):
	"""a dry branch under a foot"""
	t = time(0.2); s = np.zeros(len(t))
	for a, g in ((0.0, 1.0), (0.011, 0.5), (0.034, 0.7), (0.052, 0.3)): s += g * np.where(t >= a, np.exp(-np.maximum(t - a, 0) / 0.006), 0) * (band(noise(len(t)), 900, 4500) + 0.8 * np.sin(2 * np.pi * 1650 * (t - a)))
	return s * hard


def growl(seconds, a=72, z=150, open_=1.0):
	"""the throat of the dead: a voice that breaks in itself, through a mouth that opens"""
	t = time(seconds); n = len(t); u = t / seconds; jit = np.interp(t, np.linspace(0, seconds, int(seconds * 90) + 2), rng.uniform(-1, 1, int(seconds * 90) + 2)); f0 = (a + (z - a) * u ** 1.6) * (1 + 0.07 * jit)
	ph = 2 * np.pi * np.cumsum(f0) / R; s = sum(np.sin(k * ph + 0.4 * k) / k ** 0.75 for k in range(1, 42)); s = s * (0.6 + 0.4 * np.sign(np.sin(ph / 2))) + 0.9 * noise(n) * (0.35 + 0.65 * (np.sin(ph) > 0.2))
	F1, F2 = 380 + 520 * u * open_, 950 + 650 * u * open_; o = sweep(s, F1 * 0.75, F1 * 1.3, 40) * 1.0 + sweep(s, F2 * 0.8, F2 * 1.22, 40) * 0.75 + band(s, 2300, 3600) * 0.35
	return np.tanh(o * 0.55 * ramp(t, 0, 0.09))


def scrape(seconds):
	"""steel drawn over stone"""
	t = time(seconds); n = len(t); catch = np.interp(t, np.linspace(0, seconds, int(seconds * 46)), rng.uniform(0.15, 1, int(seconds * 46)) ** 1.6); x = noise(n) * catch
	ring = sum(g * band(x, f * 0.985, f * 1.015, 3) for f, g in ((1130, 3.0), (1910, 3.2), (2870, 2.8), (4230, 2.4), (5630, 1.6))); return ring * 1.5 + band(x, 1600, 9000) * 0.30 + band(x, 120, 420) * 0.5


def thud(hard=1.0):
	"""steel into cloth and bone"""
	t = time(0.5); n = len(t); return (np.sin(2 * np.pi * np.cumsum(58 + 120 * np.exp(-t / 0.018)) / R) * np.exp(-t / 0.09) * 1.2 + band(noise(n), 200, 1600) * np.exp(-t / 0.03) + band(noise(n), 2500, 8000) * np.exp(-((t - 0.012) / 0.012) ** 2) * 0.6) * hard


def wind(seconds, lo=140, hi=620, gust=0.45):
	n = int(seconds * R); t = time(seconds); g = 0.55 + gust * np.interp(t, np.linspace(0, seconds, max(4, int(seconds / 0.7))), rng.uniform(-1, 1, max(4, int(seconds / 0.7))))
	return np.stack([sweep(noise(n), lo * (0.8 + 0.6 * g), hi * (0.5 + 0.9 * g), 40) * g for _ in (0, 1)], 1)


# ------------------------------------------------------------------ the places the sound is in
def room(seconds, dull, early=()):
	n = int(seconds * 1.6 * R); t = np.arange(n) / R; out = np.zeros((n, 2))
	for c in (0, 1):
		x = noise(n); a, b = band(x, 90, dull), band(x, 90, dull * 0.32); k = np.exp(-t / (seconds * 0.12)); out[:, c] = (a * k + b * (1 - k)) * np.exp(-6.9 * t / seconds) * ramp(t, 0, 0.02)
		for late, much in early:
			i = int((late * (1 + 0.04 * c)) * R); w = band(np.eye(1, 4096, 0)[0], 120, dull * 0.7); out[i:i + 4096, c] += w * much * 18
	return out / np.sqrt((out ** 2).sum(0))


def through(x, h):
	n = len(x) + len(h); m = 1 << (n - 1).bit_length(); return np.fft.irfft(np.fft.rfft(x, m, axis=0) * np.fft.rfft(h, m, axis=0), m, axis=0)[:len(x)]


at = {s["name"]: s["at"] for s in CUT["shots"]}; beat = CUT["beat"]; go, stop = CUT["drums"]

# ---- 1. the wood: he comes nearer every time the light fails
put("dry", wind(4.9, 120, 420) , 0, 0.30); put("hall", wind(4.9, 900, 2600, 0.3), 0, 0.13); put("dry", wind(4.9, 480, 1500, 0.35), 0, 0.11)
put("dry", twig(), 0.46, 0.30, 0.35); put("hall", twig(), 0.46, 0.30); put("dry", breath(0.62, False), 0.62, 0.10, -0.1)
t = time(4.75); d = saw(36.7, t, 5, 0.01, 24) + 0.7 * saw(38.9, t, 5, 0.012, 20)  # two notes too near one another
u = t / 4.6; dd = np.stack([sweep(d[:, c], np.full(len(t), 22.0), 90 + 520 * u ** 2, 40) for c in (0, 1)], 1) * (0.25 + 0.75 * u[:, None] ** 1.5); dd *= (1 - ramp(t, 4.42, 4.46))[:, None]; put("dry", dd, 0, 0.85)
F = CUT["looks"]  # [he is looked at from, to]; between them the head turns away, and he runs
for i in (1, 2):
	away, back = F[i - 1][1], F[i][0]; put("dry", whoosh(0.34, 1500), away - 0.10, 0.42, -0.5 if i == 1 else 0.5); put("dry", whoosh(0.34, 2100), back - 0.27, 0.55, 0.4 if i == 1 else -0.4)
	for k in range(4 if i == 1 else 3): put("dry", leaves(0.8 + 0.25 * i), away + 0.13 + k * 0.115, 0.34 + 0.16 * i, (0.7 - 0.22 * k) * (1 if i == 1 else -1)); put("hall", leaves(1.0), away + 0.13 + k * 0.115, 0.16)
	put("dry", drum(1.15, 0.6 + 0.25 * i), back + 0.01, 0.70 + 0.16 * i); put("hall", drum(1.2, 0.5), back + 0.01, 0.38); put("dry", brass(36.7, 0.9, 0.55 + 0.2 * i), back + 0.01, 0.34 + 0.14 * i)
dark, face = F[2][1], F[3][0]; tt = time(0.34); fl = band(noise(len(tt)), 180, 1700) * np.abs(np.sin(2 * np.pi * 17 * tt)) * np.exp(-((tt - 0.15) / 0.13) ** 2); put("dry", fl, dark - 0.24, 0.50); put("dry", breath(0.30, False), dark + 0.01, 0.55, 0.1); put("dry", leaves(1.5), dark + 0.05, 0.75, 0.0); put("dry", leaves(1.6), dark + 0.15, 0.85, 0.1)
put("dry", brass(36.7, 1.6, 1.4), face, 1.0); put("dry", drum(1.3, 1.3), face, 1.0); put("hall", deep(2.0, 80, 26), face, 0.8); put("dry", whoosh(0.3, 3800), face - 0.20, 0.5); put("dry", growl(0.42, 88, 120), face + 0.01, 0.55)
t = time(0.36); scr = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.05 * np.sin(2 * np.pi * 31 * t))) / R) for f in (1318, 1397, 1480, 2217, 2349)) * np.exp(-t / 0.3); put("dry", scr, face, 0.06); scr_ = scr.copy()

# ---- 2, 3. the valley: the horn, and the night it stopped
put("dry", wind(8.2, 110, 380, 0.4), 4.6, 0.26); put("hall", wind(8.2, 700, 2000, 0.35), 4.6, 0.05)
t = time(9.0); e = ramp(t, 0, 2.2) * (1 - ramp(t, 5.6, 7.4))
pad = sum(g * saw(f, t, 7, 0.007, 14) for f, g in ((73.42, 1.0), (110.0, 0.7), (146.83, 0.5), (174.61, 0.45), (220.0, 0.30)))
pad = np.stack([band(pad[:, c], 40, 620, 2) for c in (0, 1)], 1) * e[:, None]; put("hall", pad, 4.7, 0.24); put("dry", pad, 4.7, 0.10)
for when, how in CUT["horn"]:
	if how == "whole": h = horn(CALL, 4.0); put("wide", h, when, 0.52, 0.12); put("dry", band(h, 80, 1500), when, 0.17, 0.12)
	if how == "broken": h = horn([[0.05, 0.65, D3, 0.7], [0.70, 3.0, A3, 0.95]], 3.4, cut=1.12); put("wide", h, when, 0.52, 0.2); put("dry", band(h, 80, 1500), when, 0.17, 0.2)
	if how == "far": h = band(horn([[0.05, 0.8, D3, 0.6], [0.86, 3.6, A3, 0.75]], 4.2), 110, 760, 2); put("wide", h, when, 0.44, -0.1); put("dry", h, when, 0.05, -0.1)
for i in range(9): put("dry", step(0.5), at["child"] + 0.35 + i * 0.5, 0.10 if i % 2 else 0.13, -0.05)
for k in range(7): put("hall", deep(0.8, 70, 34), at["castle"] + 0.62 + k * 0.215 + 0.03 * k, 0.10 + 0.016 * k)  # each light that goes out
put("dry", heart(), 12.35, 0.95); put("dry", heart(), 13.0, 0.75)

# ---- 5 to 8. the drums
bars = int(round((stop - go) / beat)); quiet = (at["doctor"], at["doctor"] + 5 * beat)
for b in range(bars):
	w = go + b * beat; k = b % 4; inside = quiet[0] - 1e-6 <= w < quiet[1] - 1e-6; loud = 0.92 + 0.20 * (b / bars)
	if inside: continue
	put("dry", drum(1.12 if k == 0 else 1.0, 1.0 if k in (0, 2) else 0.7), w, loud * (1.0 if k == 0 else 0.8)); put("hall", drum(1.1, 0.8), w, 0.34 * loud)
	pat = {0: (0.5,), 1: (0.5, 0.75), 2: (0.5,), 3: (0.25, 0.5, 0.75)}[k]
	for p in pat: put("dry", stick(0.7 + 0.3 * (p == 0.5)), w + p * beat, 0.66 * loud, 0.35 if p != 0.5 else -0.35); put("hall", stick(0.7), w + p * beat, 0.16 * loud)
low = [36.71, 36.71, 43.65, 38.89, 36.71, 36.71, 32.70, 36.71]
for i, w in enumerate((at["gate"], at["yard"], at["market"], at["market"] + 2 * beat, at["market"] + 4 * beat, at["market"] + 6 * beat, at["market"] + 8 * beat)):
	put("dry", brass(low[i], 2.2 if i < 2 else 1.5, 0.8 + 0.08 * i), w, 0.74 + 0.02 * i); put("hall", deep(1.8), w, 0.42)
# strings that saw away at one note, faster than the drum
def saws(a, z, notes, loud):
	t = time(z - a); q = beat / 4; f = np.array([notes[int(x / q) % len(notes)] for x in t]); g = np.exp(-((t % q) / q) * 2.2) * ramp(t % q, 0, 0.012)
	s = saw(f, t, 7, 0.009, 26); s = np.stack([band(s[:, c], 110, 2600, 2) for c in (0, 1)], 1) * g[:, None] * (0.45 + 0.55 * ramp(t, 0, z - a))[:, None]; put("dry", s, a, loud); put("hall", s, a, loud * 0.45)
saws(at["yard"], at["doctor"], [146.83, 146.83, 174.61, 146.83, 155.56, 146.83, 138.59, 146.83], 0.58)
saws(at["market"], stop, [146.83, 220.0, 174.61, 220.0, 146.83, 233.08, 174.61, 233.08, 146.83, 220.0, 185.0, 220.0, 146.83, 207.65, 174.61, 155.56], 0.70)
# the portcullis
w = at["gate"]; put("dry", band(noise(int(2.6 * R)), 30, 160) * ramp(time(2.6), 0, 0.3) * (1 - ramp(time(2.6), 2.2, 2.6)), w, 0.55)
x = 0.05
while x < 2.35: put("dry", clank(rng.uniform(0.75, 1.1)), w + x, 0.13, rng.uniform(-0.5, 0.5)); put("hall", clank(0.6), w + x, 0.10); x += rng.uniform(0.085, 0.125)
put("dry", rise(1.4, 250, 4200), at["yard"] - 1.4, 0.30); put("dry", rise(1.2, 300, 6000), at["doctor"] - 1.2, 0.34)
# the Catacombs: water, a breath, then everything at once
put("dry", wind(3.2, 60, 170, 0.3), at["doctor"], 0.30)
for x, p in ((0.35, -0.5), (1.25, 0.6), (1.95, -0.2)):
	t = time(0.12); put("wide", np.sin(2 * np.pi * np.cumsum(900 + 1300 * t / 0.12) / R) * np.exp(-t / 0.018), at["doctor"] + x, 0.22, p)
put("hall", breath(0.95), at["doctor"] + 0.72, 0.26, 0.15); put("dry", breath(0.95), at["doctor"] + 0.72, 0.12, 0.15)
t = time(3.0); s = saw(73.42, t, 5, 0.012, 20) * 0.6 + saw(77.8, t, 5, 0.01, 20) * 0.5; s = np.stack([sweep(s[:, c], np.full(len(t), 40.0), 100 + 700 * (t / 3) ** 3, 30) for c in (0, 1)], 1) * ((t / 3) ** 1.6)[:, None]; put("dry", s, at["doctor"], 0.55)
put("dry", rise(1.5, 300, 7000), quiet[1] - 1.5, 0.36); put("dry", brass(34.65, 1.3, 1.2), quiet[1], 0.8); put("hall", deep(1.6, 80, 26), quiet[1], 0.6)
# quick pictures: something to hear in each
for nm in ("market", "sword", "running", "engine", "tower", "bell", "wood", "hall", "rush"): put("dry", whoosh(0.42, 2600), at[nm] - 0.23, 0.24, rng.uniform(-0.6, 0.6))
hit = at["sword"] + 0.285; put("dry", whoosh(0.36, 5200), hit - 0.22, 0.95, 0.25); put("dry", thud(1.1), hit, 0.95, -0.05); put("hall", thud(0.8), hit, 0.4); t = time(0.9); put("dry", metal([(1870, 1), (2790, 0.8), (4310, 0.7), (6120, 0.5)], 0.9, 0.20) * ramp(t, 0, 0.02), hit + 0.01, 0.07, -0.3); put("dry", growl(0.32, 120, 74, 0.5), hit + 0.02, 0.42, -0.2)
for i, (dt, g) in enumerate(((0.05, 1.0), (0.135, 0.7), (0.20, 1.2))):
	t = time(2.2); crack = band(noise(len(t)), 900, 9000) * np.exp(-t / 0.022) * 1.2 + band(noise(len(t)), 38, 240) * np.exp(-t / 0.6) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t + 3 * np.sin(5 * t))) * (0.4 if i < 2 else 1.0); put("dry", crack, at["tower"] + dt, 0.55 * g, (0.5, 0.2, -0.5)[i]); put("hall", crack, at["tower"] + dt, 0.24 * g)
for k in range(16): t = time(0.10); put("wide", band(noise(len(t)), 500, 2400) * np.sin(np.pi * t / 0.10) ** 2, at["tower"] + 0.02 + k * 0.034, 0.05, rng.uniform(-0.9, 0.9))  # wings
put("hall", bell(116.5, 4.0), at["bell"] + 0.10, 0.80); put("dry", bell(116.5, 3.0), at["bell"] + 0.10, 0.40); put("dry", clank(0.45), at["bell"] + 0.10, 0.22)
for k in range(7): x = k * 0.088; put("dry", step(2.2), at["running"] + x, 0.36, rng.uniform(-0.8, 0.8)); put("dry", thud(0.35), at["running"] + x + 0.03, 0.34, rng.uniform(-0.8, 0.8))
for g, p in ((74, -0.6), (92, 0.5), (63, 0.1)): put("dry", growl(0.62, g, g * 1.5), at["running"] + rng.uniform(0, 0.06), 0.26, p)
t = time(1.0); beam = band(noise(len(t)), 60, 420) * np.exp(-t / 0.30) + sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.25 * np.exp(-t / 0.2) + 0.03 * np.sin(2 * np.pi * 13 * t))) / R) for f in (88, 131, 207)) * np.exp(-t / 0.25) * 0.35; put("dry", beam, at["engine"] + 0.02, 0.7); put("dry", deep(1.0, 95, 34), at["engine"] + 0.27, 0.65); put("dry", whoosh(0.5, 1700), at["engine"] + 0.12, 0.85); put("hall", clank(0.4), at["engine"] + 0.29, 0.30)
there = at["wood"] + 0.33; put("dry", whoosh(0.30, 1200), there - 0.18, 0.55, -0.2); put("dry", scr_, there, 0.075); put("dry", growl(0.26, 60, 52, 0.2), there, 0.40)
put("dry", thud(1.6), at["hall"] + 0.0, 0.8); put("hall", drum(0.9, 1.2), at["hall"] + 0.0, 0.7); put("dry", thud(1.5), at["hall"] + 0.27, 0.75); put("hall", thud(1.5), at["hall"] + 0.27, 0.8); put("dry", wind(0.75, 300, 2400, 0.2) * np.sin(np.pi * np.linspace(0, 1, int(0.75 * R)))[:, None], at["hall"] + 0.02, 0.45)
for k in range(8): put("dry", thud(0.55 + 0.09 * k), at["rush"] + k * 0.072, 0.30 + 0.055 * k, 0.12 * (-1) ** k)
put("dry", growl(0.62, 82, 205), at["rush"], 1.0); put("hall", growl(0.62, 82, 200), at["rush"], 0.35); put("dry", breath(0.25, False), at["rush"] + 0.36, 0.3)
put("dry", rise(2.1, 200, 8000), stop - 2.1, 0.42)

# ---- 9. the king: one stroke, and nothing under it
put("dry", drum(1.4, 1.3), at["king"], 1.0); put("dry", brass(36.71, 2.8, 1.4), at["king"], 0.95); put("hall", deep(2.6, 80, 25), at["king"], 0.8)
t = time(2.8); s = np.stack([band(saw(146.83 * 2, t, 7, 0.010, 8)[:, c] + 0.8 * saw(155.56 * 2, t, 7, 0.010, 8)[:, c], 200, 1700) for c in (0, 1)], 1) * (ramp(t, 0.3, 2.3) * (1 - ramp(t, 2.5, 2.6)))[:, None]; put("hall", s, at["king"], 0.26)
put("dry", heart(), at["king"] + 1.3, 0.62); put("dry", heart(), at["king"] + 2.05, 0.78)
t = time(2.25); sc_ = scrape(2.25) * (0.35 + 0.65 * np.abs(np.sin(2 * np.pi * 0.78 * t + 0.4)) ** 0.6) * ramp(t, 0, 0.15) * (1 - ramp(t, 2.0, 2.25)); put("dry", sc_, at["king"] + 0.32, 0.20, -0.45); put("hall", sc_, at["king"] + 0.32, 0.13, -0.45)
for k in range(4): put("hall", thud(0.8), at["king"] + 0.30 + k * 0.62, 0.42); put("dry", clank(0.35), at["king"] + 0.32 + k * 0.62, 0.05, 0.2)

# ---- 10, 11. the candle, and the name
t = time(8.2); e = ramp(t, 0.4, 3.2) * (1 - ramp(t, 6.6, 8.1))
pad = sum(g * saw(f, t, 7, 0.006, 12) for f, g in ((73.42, 1.0), (110.0, 0.8), (146.83, 0.6), (185.0, 0.42), (220.0, 0.40), (293.66, 0.22)))  # and here it turns to the light
pad = np.stack([sweep(pad[:, c], np.full(len(t), 40.0), 420 + 1100 * ramp(t, 2.8, 4.2), 40) for c in (0, 1)], 1) * e[:, None]; put("hall", pad, at["window"], 0.42); put("dry", pad, at["window"], 0.16)
crackle = np.zeros(int(3.2 * R))
for _ in range(26): i = rng.integers(0, len(crackle) - 400); crackle[i:i + 400] += noise(400) * np.exp(-np.arange(400) / 40) * rng.uniform(0.2, 1)
put("dry", band(crackle, 800, 7000), at["window"], 0.10)
put("dry", drum(1.4, 1.1), at["title"] + 0.02, 1.0); put("dry", brass(36.71, 4.2, 1.0), at["title"] + 0.02, 0.85); put("hall", deep(3.0, 80, 27), at["title"] + 0.02, 0.8); put("hall", bell(146.8, 5.0), at["title"] + 0.02, 0.45)
put("dry", rise(1.1, 250, 4200), at["title"] - 1.1, 0.24); put("dry", wind(5.0, 110, 360, 0.4) * (1 - ramp(time(5.0), 3.8, 5.0))[:, None], at["title"], 0.22)

# ------------------------------------------------------------------ together
def small(x):
	"""what a telephone can say of a low note: its overtones, made out of the note itself (a small speaker gives nothing below 400 Hz)"""
	low = np.stack([band(x[:, c], 45, 260, 3) for c in (0, 1)], 1); w = np.hanning(4801); lev = np.sqrt(np.convolve((low ** 2).mean(1), w / w.sum(), "same"))[:, None] + 0.02
	y = np.tanh(2.6 * low / lev); y = (y + 0.5 * np.abs(y)) * lev; return np.stack([band(y[:, c], 300, 1900, 2) for c in (0, 1)], 1)


bus["dry"] += 4.2 * small(bus["dry"] + 0.4 * bus["hall"])
mix = bus["dry"] + 0.55 * through(bus["hall"], room(2.8, 3800, ((0.031, 0.5), (0.053, 0.35)))) + 0.9 * bus["hall"] * 0.35
mix += 0.75 * through(bus["wide"], room(4.6, 2300, ((0.29, 0.45), (0.63, 0.30), (1.02, 0.18)))) + bus["wide"] * 0.30
mix = np.stack([band(mix[:, c], 24, 17000, 2) for c in (0, 1)], 1)
mix[:, :] *= (1 - ramp(T, LONG - 0.35, LONG - 0.02))[:, None]
# the peaks are held softly, so that the quiet stays quiet and the strokes are strokes
env = np.abs(mix).max(1); k = int(0.004 * R); env = np.convolve(env, np.ones(k) / k, "same"); goal = 0.62 * np.percentile(env, 99.7); gain = np.minimum(1, (goal / np.maximum(env, 1e-6)) ** 0.55)
g2 = np.interp(np.arange(N), np.arange(0, N, 480), np.minimum.reduceat(gain, np.arange(0, N, 480))); g2 = np.convolve(g2, np.hanning(4801) / np.hanning(4801).sum(), "same"); mix *= g2[:, None]
mix = np.tanh(mix / np.abs(mix).max() * 1.65) ; mix *= 0.89 / np.abs(mix).max()
def heard(x):
	"""loudness as people hear it (ITU-R BS.1770: a lift for the highs, a cut for the lows, silence not counted), LUFS"""
	n = len(x); f = np.fft.rfftfreq(n, 1 / R); w = 2j * np.pi * f
	f1, G, Q = 1681.97, 10 ** (3.999843 / 20), 0.7071752; w0 = 2 * np.pi * f1; shelf = (G * (1j * w.imag / w0) ** 2 + (G ** 0.4996667741545416 / Q) * (1j * w.imag / w0) + 1) / ((1j * w.imag / w0) ** 2 + (1 / Q) * (1j * w.imag / w0) + 1)
	w1 = 2 * np.pi * 38.135; high = (1j * w.imag / w1) ** 2 / ((1j * w.imag / w1) ** 2 + (1 / 0.5003270) * (1j * w.imag / w1) + 1)
	y = np.fft.irfft(np.fft.rfft(x, axis=0) * (shelf * high)[:, None], n, axis=0); k, h = int(0.4 * R), int(0.1 * R); c = np.cumsum(np.vstack([np.zeros((1, 2)), y ** 2]), 0); p = ((c[k::h] - c[:-k:h][:len(c[k::h])]) / k).sum(1); L = -0.691 + 10 * np.log10(p + 1e-12)
	g = p[L > -70]; g2 = -0.691 + 10 * np.log10(g.mean()) - 10; return -0.691 + 10 * np.log10(p[(L > -70) & (L > g2)].mean()), L.max()


for _ in range(3): lufs, top = heard(mix); mix = mix * 10 ** ((-14.0 - lufs) / 20); over = np.abs(mix); mix = np.where(over > 0.72, np.sign(mix) * (0.72 + 0.165 * np.tanh((over - 0.72) / 0.165)), mix)
print("SAVED loudness", round(heard(mix)[0], 1), "LUFS, loudest moment", round(heard(mix)[1], 1), "peak", round(20 * math.log10(np.abs(mix).max()), 2), "dB")
out = sys.argv[1]; os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
with wave.open(out, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((np.clip(mix + rng.uniform(-1, 1, mix.shape) / 65536, -1, 1) * 32767).astype("<i2").tobytes())
rms = [round(20 * math.log10(max(1e-6, float(np.sqrt((mix[int(a * R):int((a + 1) * R)] ** 2).mean())))), 1) for a in range(int(LONG))]
print("SAVED", out, "loudness of each second:", rms)
