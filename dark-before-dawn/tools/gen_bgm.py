# -*- coding: utf-8 -*-
"""《Dark Before Dawn》BGM 生成器（numpy 版）
   bgm_calm_dawn.wav  66 BPM  D 小调  58.2s  竞技场前 5 分钟
   bgm_boss_heran.wav 152 BPM D 弗里几亚 25.3s  赫岚登场后
两首都是整数小节循环，混响做圆周卷积、尾音回绕，可无缝 loop。
"""
import numpy as np
import wave, os

SR = 32000
rng = np.random.default_rng(20261030)


def midi_f(n):
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def adsr(n, atk, rel, sus=1.0):
    e = np.full(n, sus, dtype=np.float64)
    a = min(n, int(atk * SR))
    r = min(n, int(rel * SR))
    if a > 1:
        e[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    if r > 1:
        e[n - r:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    return e


def additive(freq, n, harmonics, amp=1.0, atk=0.01, rel=0.05, detune=0.0,
             decay=None, phase_rand=True):
    """加法合成：harmonics = [(倍数, 相对音量), ...]"""
    t = np.arange(n, dtype=np.float64) / SR
    ph0 = rng.uniform(0, 2 * np.pi) if phase_rand else 0.0
    out = np.zeros(n, dtype=np.float64)
    nyq = SR * 0.5
    for mult, a in harmonics:
        f = freq * mult
        if f >= nyq * 0.95:
            continue
        if detune:
            out += a * 0.5 * np.sin(2 * np.pi * f * (1.0 + detune) * t + ph0)
            out += a * 0.5 * np.sin(2 * np.pi * f * (1.0 - detune) * t + ph0 * 1.7)
        else:
            out += a * np.sin(2 * np.pi * f * t + ph0)
    env = adsr(n, atk, rel)
    if decay is not None:
        env *= np.exp(-t / decay)
    return out * amp * env


def pad(freq, dur, amp, atk=2.5, rel=3.5, bright=0.0):
    n = int(dur * SR)
    hs = [(h, 1.0 / h ** (1.35 - bright)) for h in range(1, 13)]
    return additive(freq, n, hs, amp, atk=atk, rel=rel, detune=0.0018)


def bell(freq, dur, amp):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for mult, a, tau in ((1, 1.0, 1.5), (2.76, .5, .8), (5.4, .25, .38), (8.93, .12, .2)):
        if freq * mult < SR * 0.46:
            out += a * np.sin(2 * np.pi * freq * mult * t) * np.exp(-t / tau)
    out *= np.minimum(1.0, t / 0.004)
    return out * amp


def bass_note(freq, dur, amp, decay):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    nyq = SR * 0.45
    h = 1
    while freq * h < nyq and h <= 14:
        out += np.sin(2 * np.pi * freq * h * t) / h ** 0.9
        h += 1
    out += 0.55 * np.sin(2 * np.pi * freq * 0.5 * t)
    env = np.exp(-t / decay) * np.minimum(1.0, t / 0.002)
    return out * env * amp


def kick(amp=1.0, f0=150.0, f1=46.0, decay=0.085):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.022)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t / decay)
    click = rng.standard_normal(n) * np.exp(-t / 0.0035) * 0.5
    click = np.diff(np.concatenate([[0.0], click]))       # 高通，做出“啪”的起手
    out = body + click * 0.6
    out = np.tanh(out * 1.6) / 1.6
    return out * amp


def bandpass_noise(n, lo, hi, amp, decay, seed_gain=1.0):
    x = rng.standard_normal(n)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    mask = np.zeros_like(f)
    mask[(f >= lo) & (f <= hi)] = 1.0
    # 边缘做柔和过渡
    m2 = mask.copy()
    m2[(f >= lo * 0.6) & (f < lo)] = 0.5
    m2[(f > hi) & (f <= hi * 1.4)] = 0.4
    y = np.fft.irfft(X * m2, n)
    y /= (np.max(np.abs(y)) or 1.0)
    t = np.arange(n) / SR
    return y * np.exp(-t / decay) * amp * seed_gain


def snare(amp=0.5):
    n = int(0.25 * SR)
    noise = bandpass_noise(n, 1200, 7000, 1.0, 0.055)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.045) * 0.7
    return (noise * 0.9 + body) * amp


def hat(amp=0.15, dur=0.05, open_=False):
    n = int((0.22 if open_ else dur) * SR)
    return bandpass_noise(n, 6500, 15000, 1.0, 0.09 if open_ else 0.012, amp)


def tom(freq=110.0, amp=0.35):
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    f = freq * (1.0 + 0.55 * np.exp(-t / 0.03))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / 0.16) * amp


def add(buf, sig, t0, pan=0.0):
    """把 sig 混入立体声缓冲 buf（循环回绕），pan: -1 左 ~ 1 右"""
    n = buf.shape[1]
    start = int(t0 * SR)
    m = len(sig)
    idx = (start + np.arange(m)) % n
    gl = np.sqrt(0.5 * (1.0 - pan)) * 1.4142
    gr = np.sqrt(0.5 * (1.0 + pan)) * 1.4142
    np.add.at(buf[0], idx, sig * gl * 0.5)
    np.add.at(buf[1], idx, sig * gr * 0.5)


def make_ir(length=2.4, damp=0.55, predelay=0.018):
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal((2, n))
    # 高频衰减更快：与短平滑核卷积
    k = np.ones(6) / 6.0
    for c in range(2):
        noise[c] = np.convolve(noise[c], k, 'same')
    env = np.exp(-t / (length * 0.42))
    ir = noise * env
    pd = int(predelay * SR)
    ir = np.concatenate([np.zeros((2, pd)), ir], axis=1)
    ir /= np.sqrt(np.sum(ir ** 2, axis=1, keepdims=True))
    return ir


def circ_reverb(buf, ir, wet=0.3):
    n = buf.shape[1]
    L = 1 << int(np.ceil(np.log2(n + ir.shape[1])))
    out = np.zeros_like(buf)
    for c in range(2):
        Y = np.fft.irfft(np.fft.rfft(buf[c], L) * np.fft.rfft(ir[c], L), L)
        out[c] = Y[:n]
        tail = Y[n:]
        out[c][:len(tail)] += tail[:n]
    return buf * (1.0 - wet) + out * wet * 2.2


def shelf_eq(buf, sub_fc=45.0, hi_fc=2200.0, hi_gain_db=3.0, sr=SR):
    """母带均衡：切掉无用的超低频（笔记本音箱放不出来），抬一点空气感"""
    n = buf.shape[1]
    f = np.fft.rfftfreq(n, 1.0 / sr)
    g = np.ones_like(f)
    # 2 阶高通形状
    g *= (f ** 2) / (f ** 2 + sub_fc ** 2 + 1e-9)
    g = np.maximum(g, 1e-4)
    # 高频搁架（平滑过渡）
    hi = 10 ** (hi_gain_db / 20.0)
    w = np.clip((f - hi_fc * 0.6) / (hi_fc * 1.6), 0.0, 1.0)
    w = w * w * (3 - 2 * w)
    g *= (1.0 + (hi - 1.0) * w)
    for c in range(2):
        buf[c] = np.fft.irfft(np.fft.rfft(buf[c]) * g, n)
    return buf


def master(buf, drive=1.0, peak_db=-1.5):
    x = np.tanh(buf * drive) / np.tanh(drive)
    # 去直流
    x -= x.mean(axis=1, keepdims=True)
    p = np.max(np.abs(x)) or 1.0
    return x * (10 ** (peak_db / 20.0) / p)


def save_wav(path, buf):
    x = np.clip(buf, -1.0, 1.0)
    pcm = (x.T * 32767.0).astype('<i2')
    with wave.open(path, 'wb') as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())
    rms = np.sqrt(np.mean(x ** 2))
    print('%s  %.1fs  rms %.1fdB  peak %.2f  %.1fMB' % (
        os.path.basename(path), buf.shape[1] / SR, 20 * np.log10(rms),
        np.max(np.abs(x)), os.path.getsize(path) / 1e6))


# =========================================================================
# 1) 《黎明之前》66 BPM，16 小节
# =========================================================================
def build_calm():
    bpm, bars = 66.0, 16
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * bars
    n = int(total * SR)
    buf = np.zeros((2, n))

    def T(b, bt=0.0):
        return (b * 4 + bt) * beat

    # 低频持续音 D2 / A2，两小节换一口气
    for k in range(0, bars, 2):
        add(buf, pad(midi_f(38), bar * 2 + 2.0, 0.16, atk=2.8, rel=3.2), T(k), pan=-0.12)
        add(buf, pad(midi_f(45), bar * 2 + 2.0, 0.06, atk=3.2, rel=3.6), T(k), pan=0.12)

    # 和弦 Dm - Bb - Gm - A
    chords = [
        (38, [50, 53, 57], [62, 65, 69]),
        (34, [46, 50, 53], [58, 62, 65]),
        (31, [43, 46, 50], [55, 58, 62]),
        (33, [45, 49, 52], [57, 61, 64]),
    ]
    for s in range(4):
        bass, mid, high = chords[s]
        t0 = T(s * 4)
        dur = bar * 4
        add(buf, pad(midi_f(bass), dur + 1.0, 0.10, atk=2.0, rel=3.0), t0, pan=-0.08)
        for i, note in enumerate(mid):
            pan = (-0.42, 0.0, 0.42)[i]
            add(buf, pad(midi_f(note), dur + 2.0, 0.085, atk=3.4, rel=4.2), t0, pan=pan)
        for i, note in enumerate(high):
            pan = (0.26, -0.3, 0.34)[i]
            add(buf, pad(midi_f(note), dur + 2.0, 0.038, atk=2.6, rel=4.6), t0, pan=pan)

    # 钟琴动机（左右轮换）
    motif = [
        [(0, 0.0, 74), (1, 2.5, 69), (2, 0.0, 77), (3, 2.0, 76)],
        [(4, 0.0, 70), (5, 2.5, 74), (6, 0.0, 77), (7, 2.0, 84)],
        [(8, 0.0, 67), (9, 2.5, 74), (10, 0.0, 82), (11, 2.0, 81)],
        [(12, 0.0, 69), (13, 2.5, 73), (14, 0.0, 76), (15, 2.0, 74)],
    ]
    for i, sect in enumerate(motif):
        for j, (b_i, bt, note) in enumerate(sect):
            pan = 0.34 if (i + j) % 2 else -0.34
            add(buf, bell(midi_f(note), 3.4, 0.24), T(b_i, bt), pan=pan)

    # 心跳
    for b_i in range(bars):
        for bt in (0.0, 2.0):
            add(buf, bell(52.0, 0.5, 0.16), T(b_i, bt))

    # 风声：低通噪声 + 缓慢起伏
    t = np.arange(n) / SR
    w = rng.standard_normal(n)
    W = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    W[(f > 700)] *= np.exp(-(f[f > 700] - 700) / 500.0)
    wind = np.fft.irfft(W, n)
    wind /= np.max(np.abs(wind))
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * t / total * 3)
    buf += wind * (0.035 + 0.045 * lfo) * 0.5

    buf = circ_reverb(buf, make_ir(2.8, damp=0.5, predelay=0.03), wet=0.40)
    buf = shelf_eq(buf, sub_fc=42.0, hi_fc=2600.0, hi_gain_db=2.5)
    buf = master(buf, 1.0)

    # 接缝极短的等功率淡入淡出，彻底消掉“咔”
    k = int(0.010 * SR)
    ramp = np.sin(0.5 * np.pi * np.arange(k) / k)
    buf[:, :k] *= ramp
    buf[:, n - k:] *= ramp[::-1]
    p = np.max(np.abs(buf))
    return buf / p * 10 ** (-1.5 / 20.0)


# =========================================================================
# 2) 《蚀雾使·赫岚》152 BPM，16 小节
# =========================================================================
def build_boss():
    bpm, bars = 152.0, 16
    beat = 60.0 / bpm
    bar = beat * 4
    step = beat / 4.0
    total = bar * bars
    n = int(total * SR)
    buf = np.zeros((2, n))

    def T(b, s=0.0):
        return (b * 16 + s) * step

    # 底鼓
    for b in range(bars):
        for st in range(4):
            add(buf, kick(1.0 if st in (0, 2) else 0.78), T(b, st * 4))
        if b % 2 == 1:
            add(buf, kick(0.6, decay=0.05), T(b, 14))

    # 军鼓
    for b in range(bars):
        add(buf, snare(0.56), T(b, 4))
        add(buf, snare(0.64), T(b, 12))
        if b % 4 == 3:
            add(buf, snare(0.42), T(b, 14))
            add(buf, snare(0.32), T(b, 15))

    # 踩镲
    for b in range(bars):
        for st in range(16):
            a = 0.26 if st % 4 == 0 else (0.18 if st % 2 == 0 else 0.10)
            add(buf, hat(a), T(b, st), pan=0.25 if st % 2 else -0.25)
        if b % 4 == 3:
            add(buf, hat(0.2, open_=True), T(b, 14), pan=0.2)

    # 通鼓过门
    for b in range(2, bars, 4):
        add(buf, tom(132, 0.30), T(b, 12), pan=-0.3)
        add(buf, tom(104, 0.32), T(b, 14), pan=0.3)
        add(buf, tom(82, 0.34), T(b, 15))

    # 贝斯 riff（D 与 b2 的 Eb）
    riff = [38, 38, 38, 0, 38, 38, 39, 38, 38, 38, 38, 0, 36, 36, 38, 38]
    for b in range(bars):
        for st in range(16):
            note = riff[st]
            if note:
                add(buf, bass_note(midi_f(note), 0.2, 0.26, 0.075), T(b, st))

    # 和声刺 Dm / Bb / Gm / A
    stabs = [[50, 53, 57, 62], [46, 50, 53, 58], [43, 46, 50, 55], [45, 49, 52, 57]]
    for b in range(bars):
        chord = stabs[(b // 2) % 4]
        for st in (6, 14):
            for i, note in enumerate(chord):
                sig = bass_note(midi_f(note + 12), 0.35, 0.095, 0.085)
                add(buf, sig, T(b, st), pan=(-0.3, 0.0, 0.0, 0.3)[i])

    # 高音长音 D5 + 后半段的小二度 Eb5
    add(buf, pad(midi_f(86), total, 0.05, atk=3.0, rel=3.0), 0.0, pan=0.0)
    add(buf, pad(midi_f(74), total, 0.045, atk=2.0, rel=2.0), 0.0, pan=-0.15)
    add(buf, pad(midi_f(75), bar * 4, 0.032, atk=2.0, rel=2.0), T(12), pan=0.18)

    # 合唱垫
    for b in range(0, bars, 2):
        chord = stabs[(b // 2) % 4]
        for i, note in enumerate(chord[1:]):
            add(buf, pad(midi_f(note - 12), bar * 2 + 0.8, 0.05, atk=1.2, rel=1.4),
                T(b), pan=(-0.3, 0.0, 0.3)[i])

    buf = circ_reverb(buf, make_ir(1.8, damp=0.6, predelay=0.012), wet=0.26)
    buf = shelf_eq(buf, sub_fc=48.0, hi_fc=2000.0, hi_gain_db=3.5)
    buf = master(buf, 1.3, peak_db=-1.2)

    k = int(0.004 * SR)
    ramp = np.sin(0.5 * np.pi * np.arange(k) / k)
    buf[:, :k] *= ramp
    p = np.max(np.abs(buf))
    return buf / p * 10 ** (-1.2 / 20.0)


if __name__ == '__main__':
    # 生成结果直接写进游戏的音频目录
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio', 'bgm')
    save_wav(os.path.join(out, 'bgm_calm_dawn.wav'), build_calm())
    save_wav(os.path.join(out, 'bgm_boss_heran.wav'), build_boss())
