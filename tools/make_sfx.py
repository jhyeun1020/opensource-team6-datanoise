"""Data Noise 효과음 합성기 (담당 D · 연출)

게임에 쓰는 효과음·환경음을 전부 수식으로 직접 만든다. 외부 녹음 파일을 쓰지 않으므로
저작권·라이선스 걱정이 없고, 같은 시드로 언제 다시 실행해도 똑같은 소리가 나온다.

    python tools/make_sfx.py            # assets/sfx/*.wav 생성 (44.1 kHz, 16-bit, 모노)

필요한 것: Python 3 + NumPy.  소리를 고치려면 아래 함수의 숫자를 바꾸고 다시 실행한다.
루프 소리(amb_*, server_hum, terminal_hum, monster_static)는 끝과 처음이 이어지게 만든다.
루프 설정은 게임 쪽(scripts/sound.gd)에서 켠다.
"""
import pathlib
import sys
import wave

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets" / "sfx"
rng = np.random.default_rng(6)  # 6조. 고정 시드 → 매번 같은 결과


# ---------------------------------------------------------------- 기본 도구

def tt(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.standard_normal(int(dur * SR))


def band(x, lo=0.0, hi=None):
    """FFT 필터 (버터워스 2차 모양). 원형 필터라 루프 소리에 이음새가 생기지 않는다."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    m = np.ones_like(f)
    if lo > 0:
        m /= np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi:
        m /= np.sqrt(1 + (f / hi) ** 4)
    return np.fft.irfft(X * m, len(x))


def reson(x, freqs, q=20.0, gains=None):
    """공명 봉우리만 남긴다 (나무 문 삐걱임, 금속 울림)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    m = np.zeros_like(f)
    for i, fc in enumerate(freqs):
        g = 1.0 if gains is None else gains[i]
        m += g * np.exp(-(((f - fc) / (fc / q)) ** 2))
    return np.fft.irfft(X * m, len(x))


def decay(dur, tau):
    return np.exp(-tt(dur) / tau)


def hump(dur, a, b, total):
    """a~b 초 구간에서 부드럽게 올라갔다 내려가는 창."""
    t = tt(total)
    w = np.zeros_like(t)
    inside = (t >= a) & (t < b)
    w[inside] = np.sin(np.pi * (t[inside] - a) / (b - a)) ** 2
    return w


def sh(dur, rate, lo=0.0, hi=1.0):
    """샘플 앤 홀드: rate Hz 마다 무작위 값으로 바뀌는 계단 신호 (글리치 게이트)."""
    n = int(dur * SR)
    vals = rng.uniform(lo, hi, int(dur * rate) + 2)
    return vals[(np.arange(n) * rate / SR).astype(int)]


def crush(x, bits=6, hold=3):
    """비트크러시: 해상도와 샘플레이트를 깎아 디지털 깨짐 소리로."""
    y = np.repeat(x[::hold], hold)[: len(x)]
    q = 2 ** (bits - 1)
    return np.round(y * q) / q


def saw(freq_t):
    ph = np.cumsum(freq_t) / SR
    return 2 * (ph % 1.0) - 1


def sq(freq_t):
    ph = np.cumsum(freq_t) / SR
    return np.sign(np.sin(2 * np.pi * ph))


def sine(freq_t):
    ph = np.cumsum(freq_t) / SR
    return np.sin(2 * np.pi * ph)


def const(dur, v):
    return np.full(int(dur * SR), float(v))


def put(buf, x, start):
    """buf 의 start 초 위치에 x 를 더한다."""
    i = int(start * SR)
    j = min(len(buf), i + len(x))
    if i < len(buf):
        buf[i:j] += x[: j - i]
    return buf


def stutter(x, start, chunk, reps):
    """start 초의 chunk 초 조각을 reps 번 되풀이 (화면이 튀는 듯한 소리)."""
    i = int(start * SR)
    c = int(chunk * SR)
    piece = x[i : i + c].copy()
    for r in range(1, reps + 1):
        a = i + r * c
        if a + c > len(x):
            break
        x[a : a + c] = piece
    return x


def loopify(x, xf=0.25):
    """끝부분을 처음과 겹쳐 페이드해서 이음새 없는 루프로."""
    n = int(xf * SR)
    w = np.linspace(0, 1, n)
    return np.concatenate([x[-n:] * (1 - w) + x[:n] * w, x[n:-n]])


def save(name, x, peak=0.9, fade=True):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    if fade:
        a = min(len(x) // 4, int(0.002 * SR))
        r = min(len(x) // 4, int(0.015 * SR))
        x[:a] *= np.linspace(0, 1, a)
        x[-r:] *= np.linspace(1, 0, r)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(f"{name:16s} {len(x) / SR:5.2f}s")


# ---------------------------------------------------------------- 부품 소리

def thud(dur, hi, tau, f_lo=70.0):
    t = tt(dur)
    body = band(noise(dur), 30, hi) * np.exp(-t / tau)
    knock = np.sin(2 * np.pi * f_lo * t) * np.exp(-t / (tau * 1.3)) * 0.6
    return body / (np.max(np.abs(body)) + 1e-9) + knock


def metal_click(dur=0.08, ring=1900.0):
    t = tt(dur)
    c = band(noise(dur), 2000, 9000) * np.exp(-t / 0.004)
    c /= np.max(np.abs(c)) + 1e-9
    return c + np.sin(2 * np.pi * ring * t) * np.exp(-t / 0.03) * 0.35


def creak(dur, f0, f1, f2, wood=(520, 1040, 1630, 2350)):
    """끼익: 경첩이 붙었다 미끄러지는 펄스열을 나무 공명으로 거른다."""
    t = tt(dur)
    s = t / dur
    f = np.where(s < 0.5, f0 + (f1 - f0) * s * 2, f1 + (f2 - f1) * (s - 0.5) * 2)
    f = f * (1 + 0.12 * band(noise(dur), 0, 6) / 0.05)
    ph = np.cumsum(np.maximum(f, 5) / SR)
    imp = np.zeros_like(t)
    idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    imp[idx] = rng.uniform(0.5, 1.0, len(idx))
    x = reson(imp + noise(dur) * 0.02, wood, q=10, gains=(1, 0.8, 0.5, 0.3))
    x /= np.max(np.abs(x)) + 1e-9
    return x * hump(dur, 0, dur, dur) ** 0.5


def bell(dur, freq, tau=0.5):
    t = tt(dur)
    return (np.sin(2 * np.pi * freq * t) * np.exp(-t / tau)
            + 0.35 * np.sin(2 * np.pi * 2 * freq * t) * np.exp(-t / (tau * 0.4))
            + 0.15 * np.sin(2 * np.pi * 3.01 * freq * t) * np.exp(-t / (tau * 0.2)))


def crackle(dur, rate, lo=900, hi=9000):
    imp = np.zeros(int(dur * SR))
    n = rng.poisson(rate * dur)
    imp[rng.integers(0, len(imp), n)] = rng.uniform(-1, 1, n)
    return band(imp, lo, hi)


# ---------------------------------------------------------------- 플레이어

def make_steps():
    for i in range(4):
        d = 0.3
        t = tt(d)
        x = thud(d, 420 + 120 * i, 0.03, 90 + 12 * i)
        click = band(noise(d), 2500, 9000) * np.exp(-t / 0.004)
        x += click / np.max(np.abs(click)) * 0.35
        x += band(noise(d), 1500, 5000) * hump(d, 0.02, 0.13, d) * 4.0 * (0.6 + 0.2 * i)
        save(f"step_{i + 1}", x, 0.8)


def make_flash_click():
    d = 0.09
    x = np.zeros(int(d * SR))
    put(x, metal_click(0.06, 3200), 0.0)
    put(x, metal_click(0.05, 2600) * 0.6, 0.014)
    save("flash_click", x, 0.7)


# ---------------------------------------------------------------- 문

def make_doors():
    d = 1.0
    x = np.zeros(int(d * SR))
    put(x, metal_click(0.1), 0.0)
    put(x, creak(0.7, 38, 75, 45) * 0.8, 0.08)
    put(x, band(noise(0.6), 100, 600) * hump(0.6, 0, 0.6, 0.6) * 1.5, 0.15)
    save("door_open", x, 0.75)

    d = 0.8
    x = np.zeros(int(d * SR))
    put(x, band(noise(0.32), 100, 700) * hump(0.32, 0, 0.32, 0.32) * 2.0, 0.0)
    put(x, thud(0.45, 320, 0.06, 68), 0.28)
    put(x, metal_click(0.1) * 0.7, 0.31)
    save("door_close", x, 0.8)

    d = 1.9
    x = np.zeros(int(d * SR))
    put(x, metal_click(0.1), 0.0)
    put(x, creak(1.5, 22, 62, 28), 0.12)
    save("door_creak", x, 0.8)

    d = 0.65
    x = np.zeros(int(d * SR))
    for k, s in enumerate([0.0, 0.1, 0.19, 0.34]):
        put(x, metal_click(0.1, 1700 + 150 * k) * (1 - 0.15 * k), s)
        put(x, thud(0.15, 500, 0.02, 110) * 0.5, s + 0.004)
    save("door_locked", x, 0.8)

    d = 1.2
    x = np.zeros(int(d * SR))
    put(x, band(noise(0.12), 200, 1200) * hump(0.12, 0, 0.12, 0.12) * 1.2, 0.0)
    put(x, thud(1.0, 260, 0.16, 52) * 1.4, 0.1)
    crack = band(noise(0.2), 800, 4000) * decay(0.2, 0.025)
    put(x, crack / np.max(np.abs(crack)) * 0.9, 0.1)
    for k in range(6):
        put(x, metal_click(0.08, 1500 + 200 * k) * 0.35 * np.exp(-k / 3), 0.16 + 0.05 * k + rng.uniform(0, 0.02))
    save("door_slam", np.tanh(x * 1.6), 0.95)


def make_gate():
    d = 3.4
    t = tt(d)
    x = np.zeros_like(t)
    blast = crush(noise(0.9), 4, 6) * sh(0.9, 28, 0.1, 1.0) ** 2 * decay(0.9, 0.35)
    put(x, blast * 1.2, 0.0)
    rumble = band(noise(d), 18, 110)
    x += rumble / np.max(np.abs(rumble)) * hump(d, 0.1, 3.3, d) * 0.9
    grind = band(saw(np.linspace(46, 62, len(t))), 0, 700) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t))
    x += grind * hump(d, 0.3, 3.0, d) * 0.45
    put(x, thud(0.5, 200, 0.12, 45) * 1.2, 2.95)
    save("gate_open", np.tanh(x * 1.4), 0.95)


# ---------------------------------------------------------------- 터미널 · 미니게임

def make_terminal():
    d = 1.3
    t = tt(d)
    x = np.zeros_like(t)
    put(x, thud(0.3, 300, 0.05, 60) * 0.8, 0.0)
    hum = band(sq(const(d, 120)), 0, 900) * 0.25 * hump(d, 0.02, 1.3, d)
    x += hum
    sw = np.geomspace(220, 1100, int(0.3 * SR))
    put(x, sine(sw) * hump(0.3, 0, 0.3, 0.3) * 0.35, 0.05)
    for f, s, l in [(880, 0.45, 0.08), (1320, 0.58, 0.12)]:
        b = sine(const(l, f)) + 0.3 * sine(const(l, 3 * f))
        put(x, b * hump(l, 0, l, l) ** 0.3 * 0.45, s)
    save("term_boot", x, 0.8)

    d = 0.08
    b = sine(const(d, 1046)) + 0.15 * sq(const(d, 1046))
    save("key_beep", b * decay(d, 0.03), 0.6)

    d = 0.55
    t = tt(d)
    buzz = band(sq(const(d, 110)) + sq(const(d, 116.5)), 0, 3000)
    gate = np.zeros_like(t)
    gate[(t < 0.2) | ((t > 0.26) & (t < 0.5))] = 1
    x = crush(buzz * gate * sh(d, 32, 0.4, 1.0), 4, 4)
    x += band(noise(d), 1000, 6000) * (sh(d, 40) > 0.7) * 0.4
    save("error_buzz", np.tanh(x * 2), 0.85)

    d = 2.2
    x = np.zeros(int(d * SR))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        put(x, bell(1.6, f, 0.55) * 0.5, 0.1 * k)
    clear = band(noise(1.0), 1000, 8000) * decay(1.0, 0.25) * (sh(1.0, 30) > 0.35)
    put(x, clear / np.max(np.abs(clear)) * 0.35, 0.0)
    save("purify_done", x, 0.8)


# ---------------------------------------------------------------- 괴물

def make_monster():
    # 몸에서 계속 나는 지지직 (위치 소리, 루프)
    d = 4.0
    t = tt(d)
    x = crackle(d, 28) * 6
    x += band(noise(d), 2000, 8000) * sh(d, 18) ** 2 * 0.25
    tone = band(sq(const(d, 87)), 0, 2000) * (sh(d, 14) > 0.7) * 0.15
    x += tone
    x = crush(x, 6, 2)
    x = np.tanh(x / np.max(np.abs(x)) * 6)  # 튀는 딱딱이를 눌러 전체가 고르게 들리게
    save("monster_static", loopify(x, 0.3), 0.7, fade=False)

    # 무거운 발걸음 + 질질 끄는 소리
    for i in range(2):
        d = 0.7
        x = thud(d, 260, 0.06, 52 + 6 * i) * 1.2
        x += band(noise(d), 300, 2500) * hump(d, 0.1, 0.55, d) * 3.0
        x += crackle(d, 20) * 2.5 * hump(d, 0, 0.5, d)
        save(f"monster_step_{i + 1}", x, 0.85)

    # 추격 시작: 찢어지는 글리치 비명
    d = 1.5
    t = tt(d)
    f = np.interp(t, [0, 0.25, 0.9, 1.5], [300, 900, 520, 380]) + 40 * np.sin(2 * np.pi * 9 * t)
    f *= 1 + 0.03 * sh(d, 25, -1, 1)
    v = saw(f) + 0.6 * saw(f * 1.497) + 0.3 * saw(f * 0.5)
    v *= np.sin(2 * np.pi * 63 * t)
    v = band(v, 200, 6000)
    v = crush(v / np.max(np.abs(v)), 6, 4)
    v = stutter(v, 0.62, 0.032, 5)
    env = np.minimum(1, t / 0.02) * np.clip((d - t) / 0.35, 0, 1)
    v = v * env
    put(v, band(noise(0.25), 500, 9000) * decay(0.25, 0.08) * 0.8, 0.0)
    save("monster_screech", np.tanh(v * 2.2), 0.95)

    # 빛에 굳음: 전기 튀는 소리
    d = 0.85
    t = tt(d)
    zap = band(noise(d), 3000, 12000) * (sh(d, 60) > 0.45) * decay(d, 0.3)
    zap /= np.max(np.abs(zap))
    x = zap * 0.7
    x += band(sq(const(d, 60)), 0, 1500) * decay(d, 0.35) * 0.4
    x += sine(np.geomspace(2000, 200, len(t))) * decay(d, 0.2) * 0.25
    save("monster_frozen", x, 0.85)

    # 첫 등장: 낮게 부풀어 오르는 깨진 소리
    d = 2.4
    t = tt(d)
    g = saw(const(d, 55) * (1 + 0.02 * np.sin(2 * np.pi * 0.7 * t))) * np.sin(2 * np.pi * 82 * t)
    g = band(g, 40, 1200) * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * t))
    g = crush(g / np.max(np.abs(g)), 5, 5)
    g += crackle(d, 60) * 4
    g *= hump(d, 0, d, d) ** 0.7
    save("monster_wake", np.tanh(g * 1.8), 0.9)


# ---------------------------------------------------------------- 플레이어 상태

def make_body():
    d = 0.8
    t = tt(d)
    x = np.zeros_like(t)
    for s, a in [(0.0, 1.0), (0.26, 0.7)]:
        dd = 0.35
        tb = tt(dd)
        f = 40 + 35 * np.exp(-tb / 0.03)
        put(x, sine(f) * np.exp(-tb / 0.09) * a, s)
    save("heartbeat", band(x, 0, 220), 0.9)

    d = 2.4
    t = tt(d)
    x = np.zeros_like(t)
    wall = crush(noise(0.95), 3, 5) * sh(0.95, 22, 0.3, 1.0)
    put(x, wall, 0.0)
    put(x, sine(np.interp(tt(0.95), [0, 0.95], [700, 180])) * 0.6, 0.0)
    x[int(0.95 * SR):] = 0
    tail = sine(const(1.4, 45)) * decay(1.4, 0.6) * 0.35 + sine(const(1.4, 4100)) * decay(1.4, 0.9) * 0.03
    put(x, tail, 1.0)
    save("death", np.tanh(x * 2.5), 0.95)

    d = 0.9
    t = tt(d)
    rise = np.exp((t - d) / 0.25)
    x = band(noise(d), 300, 6000) * rise * 0.6
    x += sine(np.geomspace(200, 800, len(t))) * rise * 0.3
    save("respawn", x, 0.7)

    d = 4.0
    t = tt(d)
    x = np.zeros_like(t)
    for f in [220.0, 277.18, 329.63, 440.0]:
        x += sine(const(d, f)) + sine(const(d, f * 1.004)) * 0.7
    x *= np.minimum(1, t / 0.9) * np.clip((d - t) / 1.6, 0, 1)
    x += band(noise(d), 200, 1200) * hump(d, 0, d, d) * 0.4
    save("win", x, 0.6)


# ---------------------------------------------------------------- UI

def make_ui():
    d = 1.0
    x = np.zeros(int(d * SR))
    put(x, bell(0.9, 1318.5, 0.35), 0.0)
    put(x, bell(0.9, 1975.5, 0.35) * 0.7, 0.09)
    save("ui_chime", x, 0.5)

    d = 0.7
    x = np.zeros(int(d * SR))
    put(x, bell(0.6, 1046.5, 0.25), 0.0)
    put(x, bell(0.6, 1568.0, 0.3), 0.08)
    save("quiz_ok", x, 0.55)

    d = 0.4
    t = tt(d)
    x = band(sq(const(d, 196)) + sq(const(d, 185)), 0, 2000) * hump(d, 0, d, d) ** 0.4
    save("quiz_no", x, 0.5)

    for name, d, rate in [("paper", 0.6, 90), ("paper_unfold", 1.0, 70)]:
        t = tt(d)
        grains = np.zeros_like(t)
        n = int(rate * d)
        for s in rng.uniform(0, d * 0.9, n):
            g = decay(0.03, rng.uniform(0.003, 0.012)) * rng.uniform(0.2, 1.0)
            put(grains, g, s)
        x = band(noise(d), 1500, 9000) * grains
        x += band(noise(d), 300, 1500) * hump(d, 0, d, d) * 0.15
        save(name, x, 0.6)


# ---------------------------------------------------------------- 환경음 (루프)

def make_ambience():
    # 건물 전기 험 + 환기구 바람 (16초 루프: 주파수를 1/16 Hz 배수로 맞춰 이음새가 없다)
    d = 16.0
    t = tt(d)
    x = np.zeros_like(t)
    for k, a in [(1, 1.0), (2, 0.5), (3, 0.25), (4, 0.12)]:
        x += np.sin(2 * np.pi * 60 * k * t) * a * 0.08
    buzz = band(sq(const(d, 120)), 1000, 4000) * 0.01
    x += buzz
    air = band(noise(d), 30, 380)
    air = air / np.max(np.abs(air))
    x += air * (0.55 + 0.25 * np.sin(2 * np.pi * t / 16) + 0.1 * np.sin(2 * np.pi * 3 * t / 16)) * 0.6
    save("amb_hum", x, 0.6, fade=False)

    # 데이터 노이즈 층: 정제할수록 작아진다 (12초 루프)
    d = 12.0
    t = tt(d)
    drone = band(saw(const(d, 41.25)) + saw(const(d, 43.75)), 0, 300) * 0.35
    drone *= 0.7 + 0.3 * np.sin(2 * np.pi * t / 12)
    stat = band(noise(d), 1000, 6000) * sh(d, 9) ** 3 * 0.18
    x = drone + stat + crackle(d, 6) * 2.0
    for s in rng.uniform(0, d - 0.1, 14):
        l = 0.03
        put(x, sine(const(l, rng.choice([2093, 2637, 3136, 3520]))) * hump(l, 0, l, l) * 0.08, s)
    save("amb_noise", loopify(x, 0.4), 0.6, fade=False)

    # 서버실 팬 소리 (8초 루프)
    d = 8.0
    t = tt(d)
    fan = band(noise(d), 150, 1800)
    fan = fan / np.max(np.abs(fan))
    fan += reson(noise(d), [240, 480, 720], q=40) * 3
    x = fan * 0.5 + np.sin(2 * np.pi * 120 * t) * 0.08 + np.sin(2 * np.pi * 1730 * t) * 0.01
    save("server_hum", x, 0.6, fade=False)

    # 정제 안 된 터미널 웅웅 + 째깍 (4초 루프)
    d = 4.0
    t = tt(d)
    x = band(sq(const(d, 60)), 0, 600) * 0.3
    x += band(noise(d), 2000, 7000) * 0.03
    for k in range(16):
        put(x, metal_click(0.02, 2400) * 0.08, k * 0.25)
    save("terminal_hum", x, 0.6, fade=False)

    # 멀리서 들리는 소리 (무작위로 가끔)
    d = 1.4
    x = np.zeros(int(d * SR))
    for s, a in [(0.0, 1.0), (0.32, 0.8), (0.55, 0.9)]:
        put(x, band(thud(0.3, 500, 0.04, 85), 0, 600) * a, s)
    save("amb_knock", x, 0.8)

    d = 0.9
    t = tt(d)
    x = crackle(d, 140, 2000, 10000) * (t < 0.5) * 3
    x += band(sq(const(d, 120)), 0, 1500) * hump(d, 0.05, 0.45, d) * 0.2
    save("amb_spark", x, 0.8)

    save("amb_creak", band(creak(1.8, 18, 40, 22), 0, 1500), 0.8)


def make_alarm():
    # 멀리서 울리는 먹먹한 2음 경보 (2.6초 루프 = 비상등이 한 번 밝아졌다 어두워지는 시간)
    d = 2.6
    x = np.zeros(int(d * SR))
    for s, f in [(0.0, 587.0), (0.65, 466.0)]:
        l = 0.6
        tone = sine(const(l, f)) + 0.3 * sine(const(l, 2 * f)) + 0.12 * sine(const(l, 3 * f))
        put(x, tone * hump(l, 0, l, l) ** 0.35, s)
    save("alarm", band(x, 200, 1400), 0.6, fade=False)


if __name__ == "__main__":
    make_steps()
    make_flash_click()
    make_doors()
    make_gate()
    make_terminal()
    make_monster()
    make_body()
    make_ui()
    make_ambience()
    make_alarm()
    print("->", OUT)
