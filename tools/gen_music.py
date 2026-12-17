#!/usr/bin/env python3
"""분수 비트: 박자 속 분수 — 오리지널 8비트 4곡 + 타이틀 테마 합성 스크립트.

ChiptunePlayer(addons/Reproductor8Bits)의 채널 구성(Pulse 50% / Pulse 25% / Triangle / Noise)을
참고해 같은 4채널 8비트 음색을 Python+numpy로 오프라인 합성한다.
- 마디 길이 bar_seconds=2.5초를 샘플 단위로 정확히 맞춘다 (44100Hz × 2.5 = 110250 샘플).
- 카운트인 1마디(클릭 count_in_beats개) + data/songs.json의 마디 수만큼 연주.
- 리드 멜로디의 음 시작 시각 = 각 마디의 '경계'(분수 조각이 끝나는 곳)에 정확히 맞춘다.
- 편곡 스타일은 songs.json의 style 필드로 고른다(SONG_STYLE). 곡 id를 코드에 하드코딩하지 않는다.
- 난수 시드는 곡 id의 sha256으로 고정해 다시 실행해도 같은 소리가 나온다.
- 결과: songs.json의 audio 경로(sounds/songN.ogg), sounds/title_theme.ogg, 반주 루프(daily_loop·loop_*).ogg

실행: python3 tools/gen_music.py
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
import tempfile
import wave
from fractions import Fraction
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data" / "songs.json"
SOUNDS = ROOT / "sounds"
SR = 44100          # 합성 내부 샘플레이트
SR_OUT = 22050      # OGG 출력 샘플레이트 (칩튠 대역에 충분하고 웹 용량을 절반으로 줄인다)


def midi(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def names(*notes: str) -> list[int]:
    """['C5', 'E5'] → MIDI 번호 목록."""
    base = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    out = []
    for n in notes:
        letter = n[0]
        rest = n[1:]
        offset = 0
        if rest and rest[0] == "#":
            letter = n[:2]
            rest = n[2:]
        elif rest and rest[0] == "b":
            # 플랫 표기(Bb4, Eb5 …) 지원: 앞 글자에서 반음 내린다
            rest = n[2:]
            offset = -1
        out.append(12 * (int(rest) + 1) + base[letter] + offset)
    return out


class Mix:
    def __init__(self, seconds: float):
        self.buf = np.zeros(int(round(seconds * SR)), dtype=np.float64)

    def add(self, start: float, samples: np.ndarray) -> None:
        i0 = int(round(start * SR))
        if i0 >= len(self.buf) or i0 < 0:
            return
        n = min(len(samples), len(self.buf) - i0)
        if n > 0:
            self.buf[i0:i0 + n] += samples[:n]


def _envelope(length: int, attack: float, decay: float, sustain: float, release: float, hold: float) -> np.ndarray:
    """간단한 ADSR. hold = 음 길이(초). length = 전체 샘플 수."""
    t = np.arange(length) / SR
    env = np.zeros(length, dtype=np.float64)
    a = max(attack, 1e-4)
    att = np.clip(t / a, 0.0, 1.0)
    dec_curve = sustain + (1.0 - sustain) * np.exp(-np.clip(t - a, 0.0, None) / max(decay, 1e-4))
    env = np.where(t < hold, att * dec_curve, 0.0)
    rel_mask = t >= hold
    if np.any(rel_mask):
        env[rel_mask] = sustain * np.exp(-(t[rel_mask] - hold) / max(release, 1e-4))
    return env


def pulse_note(freq: float, dur: float, amp: float = 0.28, duty: float = 0.5, attack: float = 0.004,
               decay: float = 0.18, sustain: float = 0.72, release: float = 0.03, vibrato: float = 0.0,
               detune: float = 0.0) -> np.ndarray:
    hold = max(0.03, dur - 0.012)
    total = hold + release * 4.0
    n = int(round(total * SR))
    t = np.arange(n) / SR
    f = freq * (2.0 ** (detune / 12.0))
    if vibrato > 0.0:
        f = f * (1.0 + vibrato * np.sin(2.0 * np.pi * 5.5 * t) * np.clip(t / 0.12, 0.0, 1.0))
    phase = np.cumsum(f / SR)
    wave_ = np.where(np.mod(phase, 1.0) < duty, 1.0, -1.0)
    env = _envelope(n, attack, decay, sustain, release, hold)
    return wave_ * env * amp


def triangle_note(freq: float, dur: float, amp: float = 0.32, release: float = 0.04) -> np.ndarray:
    hold = max(0.04, dur - 0.015)
    total = hold + release * 4.0
    n = int(round(total * SR))
    t = np.arange(n) / SR
    phase = np.mod(t * freq, 1.0)
    tri = 2.0 * np.abs(2.0 * phase - 1.0) - 1.0
    env = _envelope(n, 0.006, 0.4, 0.85, release, hold)
    return tri * env * amp


def kick(amp: float = 0.42) -> np.ndarray:
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    f = 48.0 + 95.0 * np.exp(-t / 0.028)
    phase = np.cumsum(f / SR)
    body = np.sin(2.0 * np.pi * phase) * np.exp(-t / 0.055)
    click = np.exp(-t / 0.004) * 0.35
    return (body + click) * amp


def snare(rng: np.random.Generator, amp: float = 0.26) -> np.ndarray:
    n = int(0.14 * SR)
    t = np.arange(n) / SR
    noise = rng.uniform(-1.0, 1.0, n)
    # 아주 단순한 하이패스(차분)
    noise = np.diff(noise, prepend=0.0)
    env = np.exp(-t / 0.045) * 0.8 + np.exp(-t / 0.11) * 0.15
    tone = np.sin(2.0 * np.pi * 185.0 * t) * np.exp(-t / 0.04) * 0.35
    return (noise * env + tone) * amp


def hat(rng: np.random.Generator, amp: float = 0.12, length: float = 0.035) -> np.ndarray:
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = rng.uniform(-1.0, 1.0, n)
    noise = np.diff(noise, prepend=0.0) * 0.9
    return noise * np.exp(-t / (length * 0.35)) * amp


def count_click(first: bool, amp: float = 0.36) -> np.ndarray:
    freq = midi(88 if first else 83)  # E6 / B5
    n = int(0.07 * SR)
    t = np.arange(n) / SR
    wave_ = np.where(np.mod(t * freq, 1.0) < 0.5, 1.0, -1.0)
    return wave_ * np.exp(-t / 0.018) * amp


def recipe_boundaries(recipe: list, grid_n: int) -> list[tuple[Fraction, int]]:
    """경계 누적 위치(Fraction)와 조각 시작 위치 목록을 돌려준다."""
    known = sum((Fraction(p[0], p[1]) for p in recipe if p is not None), Fraction(0, 1))
    pieces: list[Fraction] = []
    for p in recipe:
        if p is None:
            pieces.append(Fraction(1, 1) - known)
        else:
            pieces.append(Fraction(p[0], p[1]))
    acc = Fraction(0, 1)
    out: list[tuple[Fraction, int]] = []
    for piece in pieces:
        acc += piece
        out.append((acc, int(acc * grid_n)))
    return out


def piece_boundaries(recipe: list) -> list[Fraction]:
    """각 조각이 '시작'하는 위치(첫 조각은 0) — 리드 멜로디 음 시작점."""
    known = sum((Fraction(p[0], p[1]) for p in recipe if p is not None), Fraction(0, 1))
    pieces = [Fraction(1, 1) - known if p is None else Fraction(p[0], p[1]) for p in recipe]
    starts = [Fraction(0, 1)]
    acc = Fraction(0, 1)
    for piece in pieces[:-1]:
        acc += piece
        starts.append(acc)
    return starts


SONG_STYLE = {
    # --- 1장 (기존 4곡 스타일) ---
    "march_c": {
        # 반달 행진 — 씩씩한 C 장조 행진 (4/4, 96 BPM)
        "chords": [("C", ["C5", "E5", "G5", "C6"], "C3", ["C3", "G3"]),
                   ("Am", ["A4", "C5", "E5", "A5"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "A4", "C5", "F5"], "F2", ["F2", "C3"]),
                   ("G", ["G4", "B4", "D5", "G5"], "G2", ["G2", "D3"])],
        "drum": "march4", "pulses": 8, "bass": "4beat",
    },
    "waltz_am": {
        # 셋잇단 별빛 — 반짝이는 A 단조 6/8 왈츠
        "chords": [("Am", ["A4", "C5", "E5", "A5", "E5", "C5"], "A2", ["A2", "E3", "A3"]),
                   ("F", ["F4", "A4", "C5", "F5", "C5", "A4"], "F2", ["F2", "C3", "F3"]),
                   ("C", ["C5", "E5", "G5", "C6", "G5", "E5"], "C3", ["C3", "G3", "C4"]),
                   ("G", ["G4", "B4", "D5", "G5", "D5", "B4"], "G2", ["G2", "D3", "G3"])],
        "drum": "waltz6", "pulses": 6, "bass": "waltz6",
    },
    "clock_d": {
        # 여덟 조각 시계 — 똑딱똑딱 D 장조
        "chords": [("D", ["D5", "F#5", "A5", "D6", "A5", "F#5", "A5", "D6"], "D3", ["D3", "A3", "D3", "F#3"]),
                   ("Bm", ["B4", "D5", "F#5", "B5", "F#5", "D5", "F#5", "B5"], "B2", ["B2", "F#3", "B2", "D3"]),
                   ("G", ["G4", "B4", "D5", "G5", "D5", "B4", "D5", "G5"], "G2", ["G2", "D3", "G2", "B2"]),
                   ("A", ["A4", "C#5", "E5", "A5", "E5", "C#5", "E5", "A5"], "A2", ["A2", "E3", "A2", "C#3"])],
        "drum": "tick8", "pulses": 8, "bass": "grid8",
    },
    "march_mix": {
        # 리듬 대행진 — 분모가 섞인 C 장조 대행진
        "chords": [("C", ["C5", "E5", "G5", "E5", "C6", "G5", "E5", "G5"], "C3", ["C3", "G3"]),
                   ("G", ["G4", "B4", "D5", "B4", "G5", "D5", "B4", "D5"], "G2", ["G2", "D3"]),
                   ("Am", ["A4", "C5", "E5", "C5", "A5", "E5", "C5", "E5"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "A4", "C5", "A4", "F5", "C5", "A4", "C5"], "F2", ["F2", "C3"])],
        "drum": "march4", "pulses": 8, "bass": "4beat",
    },
    # --- 2장 빠르게, 더 촘촘하게 ---
    "drive_f": {
        # 질주하는 반달 — 120 BPM F 장조 질주
        "chords": [("F", ["F4", "A4", "C5", "F5", "A5", "F5", "C5", "A4"], "F2", ["F2", "C3"]),
                   ("Dm", ["D4", "F4", "A4", "D5", "F5", "D5", "A4", "F4"], "D2", ["D2", "A2"]),
                   ("Bb", ["Bb4", "D5", "F5", "Bb5", "D6", "Bb5", "F5", "D5"], "Bb2", ["Bb2", "F3"]),
                   ("C", ["C5", "E5", "G5", "C6", "E6", "C6", "G5", "E5"], "C3", ["C3", "G3"])],
        "drum": "drive4", "pulses": 8, "bass": "4beat",
    },
    "waltz_g": {
        # 여섯 조각 왈츠 — G 장조 3박 왈츠 (75 BPM, 2.4초 마디)
        "chords": [("G", ["G4", "B4", "D5", "G5", "D5", "B4"], "G2", ["G2", "D3", "G3"]),
                   ("Em", ["E4", "G4", "B4", "E5", "B4", "G4"], "E2", ["E2", "B2", "E3"]),
                   ("C", ["C5", "E5", "G5", "C6", "G5", "E5"], "C3", ["C3", "G3", "C4"]),
                   ("D", ["D5", "F#5", "A5", "D6", "A5", "F#5"], "D3", ["D3", "A3", "D4"])],
        "drum": "waltz3", "pulses": 6, "bass": "waltz3",
    },
    "clock_fast": {
        # 촘촘한 여덟 조각 — E 장조 빠른 똑딱 시계
        "chords": [("E", ["E5", "G#5", "B5", "E6", "B5", "G#5", "B5", "E6"], "E3", ["E3", "B3", "E3", "G#3"]),
                   ("C#m", ["C#5", "E5", "G#5", "C#6", "G#5", "E5", "G#5", "C#6"], "C#3", ["C#3", "G#3", "C#3", "E3"]),
                   ("A", ["A4", "C#5", "E5", "A5", "E5", "C#5", "E5", "A5"], "A2", ["A2", "E3", "A2", "C#3"]),
                   ("B", ["B4", "D#5", "F#5", "B5", "F#5", "D#5", "F#5", "B5"], "B2", ["B2", "F#3", "B2", "D#3"])],
        "drum": "tick8_fast", "pulses": 8, "bass": "grid8",
    },
    "blanks_g": {
        # 빈칸 대행진 — G 장조 행진
        "chords": [("G", ["G4", "B4", "D5", "B4", "G5", "D5", "B4", "D5"], "G2", ["G2", "D3"]),
                   ("Em", ["E4", "G4", "B4", "G4", "E5", "B4", "G4", "B4"], "E2", ["E2", "B2"]),
                   ("C", ["C5", "E5", "G5", "E5", "C6", "G5", "E5", "G5"], "C3", ["C3", "G3"]),
                   ("D", ["D4", "F#4", "A4", "F#4", "D5", "A4", "F#4", "A4"], "D2", ["D2", "A2"])],
        "drum": "march4", "pulses": 8, "bass": "4beat",
    },
    # --- 3장 새로운 분모 ---
    "five_star": {
        # 다섯 조각 별자리 — C 장조 펜타토닉 반짝임 (10 pulses)
        "chords": [("C", ["C5", "D5", "E5", "G5", "A5", "G5", "E5", "D5", "E5", "G5"], "C3", ["C3", "G3"]),
                   ("Am", ["A4", "C5", "D5", "E5", "G5", "E5", "D5", "C5", "D5", "E5"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "G4", "A4", "C5", "D5", "C5", "A4", "G4", "A4", "C5"], "F2", ["F2", "C3"]),
                   ("G", ["G4", "A4", "B4", "D5", "E5", "D5", "B4", "A4", "B4", "D5"], "G2", ["G2", "D3"])],
        "drum": "shuffle", "pulses": 10, "bass": "4beat",
    },
    "twenty_clock": {
        # 스무 조각 시계 — D 장조
        "chords": [("D", ["D5", "F#5", "A5", "F#5", "D6", "A5", "F#5", "A5"], "D3", ["D3", "A3", "D3", "F#3"]),
                   ("A", ["A4", "C#5", "E5", "C#5", "A5", "E5", "C#5", "E5"], "A2", ["A2", "E3", "A2", "C#3"]),
                   ("Bm", ["B4", "D5", "F#5", "D5", "B5", "F#5", "D5", "F#5"], "B2", ["B2", "F#3", "B2", "D3"]),
                   ("G", ["G4", "B4", "D5", "B4", "G5", "D5", "B4", "D5"], "G2", ["G2", "D3", "G2", "B2"])],
        "drum": "drive4", "pulses": 8, "bass": "4beat",
    },
    "twelve_cathedral": {
        # 열두 조각 성당 — A 단조 웅장한 12 pulses
        "chords": [("Am", ["A4", "C5", "E5", "A5", "C6", "A5", "E5", "C5", "E5", "A5", "C6", "E6"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "A4", "C5", "F5", "A5", "F5", "C5", "A4", "C5", "F5", "A5", "C6"], "F2", ["F2", "C3"]),
                   ("C", ["C5", "E5", "G5", "C6", "E6", "C6", "G5", "E5", "G5", "C6", "E6", "G6"], "C3", ["C3", "G3"]),
                   ("G", ["G4", "B4", "D5", "G5", "B5", "G5", "D5", "B4", "D5", "G5", "B5", "D6"], "G2", ["G2", "D3"])],
        "drum": "cathedral", "pulses": 12, "bass": "4beat",
    },
    "finale_c": {
        # 시계탑의 마지막 종 — C 장조 대피날레
        "chords": [("C", ["C5", "E5", "G5", "C6", "E6", "C6", "G5", "E5"], "C3", ["C3", "G3"]),
                   ("F", ["F4", "A4", "C5", "F5", "A5", "F5", "C5", "A4"], "F2", ["F2", "C3"]),
                   ("G", ["G4", "B4", "D5", "G5", "B5", "G5", "D5", "B4"], "G2", ["G2", "D3"]),
                   ("Am", ["A4", "C5", "E5", "A5", "C6", "A5", "E5", "C5"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "A4", "C5", "F5", "A5", "C6", "A5", "F5"], "F2", ["F2", "C3"]),
                   ("G", ["G4", "B4", "D5", "G5", "B5", "D6", "B5", "G5"], "G2", ["G2", "D3"]),
                   ("C", ["C5", "E5", "G5", "C6", "E6", "G6", "E6", "C6"], "C3", ["C3", "G3"]),
                   ("G", ["G4", "B4", "D5", "G5", "B5", "G5", "D5", "B4"], "G2", ["G2", "D3"])],
        "drum": "finale", "pulses": 8, "bass": "4beat",
    },
    # --- 반주 루프용 (오늘의 박자·악보 공방) ---
    "loop_star": {
        "chords": [("C", ["C5", "E5", "G5", "E5"], "C3", ["C3", "G3"]),
                   ("Am", ["A4", "C5", "E5", "C5"], "A2", ["A2", "E3"]),
                   ("F", ["F4", "A4", "C5", "A4"], "F2", ["F2", "C3"]),
                   ("G", ["G4", "B4", "D5", "B4"], "G2", ["G2", "D3"])],
        "drum": "soft4", "pulses": 4, "bass": "4beat",
    },
    "loop_bell": {
        "chords": [("F", ["F4", "A4", "C5", "F5"], "F2", ["F2", "C3"]),
                   ("Dm", ["D4", "F4", "A4", "D5"], "D2", ["D2", "A2"]),
                   ("Bb", ["Bb4", "D5", "F5", "Bb5"], "Bb2", ["Bb2", "F3"]),
                   ("C", ["C5", "E5", "G5", "C6"], "C3", ["C3", "G3"])],
        "drum": "soft4", "pulses": 8, "bass": "4beat",
    },
}


def song_seed(label: str) -> int:
    """곡·루프 id로 고정 시드를 만든다(실행마다 달라지는 hash() 금지)."""
    return int.from_bytes(hashlib.sha256(label.encode("utf-8")).digest()[:4], "big")


def add_bass(mix: Mix, bass_mode: str, bar: float, bar_start: float, bass_root: str, bass_alt: list) -> None:
    alt = bass_alt if bass_alt else [bass_root]
    if bass_mode == "waltz6":
        steps = [0.0, 3.0 / 6.0, 4.0 / 6.0]
        notes_b = [bass_root, alt[0], bass_root]
        durs_b = [3.0 / 6.0, 1.0 / 6.0, 2.0 / 6.0]
        for t0, nb, db in zip(steps, notes_b, durs_b):
            mix.add(bar_start + t0 * bar, triangle_note(midi(names(nb)[0]), db * bar * 0.95, 0.30))
    elif bass_mode == "waltz3":
        seq = [bass_root, alt[0], alt[1] if len(alt) > 1 else bass_root]
        for b, nb in enumerate(seq):
            mix.add(bar_start + b * bar / 3.0, triangle_note(midi(names(nb)[0]), bar / 3.0 * 0.92, 0.30))
    elif bass_mode == "grid8":
        for p in range(4):
            nb = alt[p % len(alt)]
            mix.add(bar_start + p * bar / 4.0, triangle_note(midi(names(nb)[0]), bar / 4.0 * 0.9, 0.29))
    else:  # 4beat
        for b in range(4):
            nb = bass_root if b % 2 == 0 else (alt[1] if len(alt) > 1 else bass_root)
            mix.add(bar_start + b * bar / 4.0, triangle_note(midi(names(nb)[0]), bar / 4.0 * 0.92, 0.3))


def add_drums(mix: Mix, drum: str, bar: float, bar_start: float, rng: np.random.Generator, k: np.ndarray) -> None:
    if drum == "march4":
        mix.add(bar_start, k)
        mix.add(bar_start + bar * 0.5, k * 0.7)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.22))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.24))
        for h in range(8):
            mix.add(bar_start + h * bar / 8.0, hat(rng, 0.075 if h % 2 else 0.05))
    elif drum == "waltz6":
        mix.add(bar_start, k * 0.9)
        mix.add(bar_start + bar * 0.5, k * 0.6)
        mix.add(bar_start + bar * 2.0 / 6.0, snare(rng, 0.17))
        mix.add(bar_start + bar * 5.0 / 6.0, snare(rng, 0.19))
        for h in range(6):
            mix.add(bar_start + h * bar / 6.0, hat(rng, 0.07 if h % 3 == 0 else 0.045, 0.03))
    elif drum == "tick8":
        # 똑딱 시계: 높은 톡(짝수)과 낮은 톡(홀수) + 스네어
        mix.add(bar_start, k)
        mix.add(bar_start + bar * 0.5, k * 0.75)
        for h in range(8):
            mix.add(bar_start + h * bar / 8.0, hat(rng, 0.11 if h % 2 == 0 else 0.075, 0.028))
        mix.add(bar_start + bar * 0.25, snare(rng, 0.2))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.22))
    elif drum == "drive4":
        for b, amp in ((0.0, 0.95), (0.25, 0.72), (0.5, 0.88), (0.75, 0.72)):
            mix.add(bar_start + bar * b, k * amp)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.22))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.24))
        for h in range(16):
            mix.add(bar_start + h * bar / 16.0, hat(rng, 0.07 if h % 4 == 0 else 0.04, 0.026))
    elif drum == "waltz3":
        mix.add(bar_start, k * 0.9)
        for b in (1, 2):
            mix.add(bar_start + bar * b / 3.0, snare(rng, 0.12))
            mix.add(bar_start + bar * b / 3.0, hat(rng, 0.06, 0.03))
        for h in range(6):
            mix.add(bar_start + h * bar / 6.0, hat(rng, 0.055 if h % 2 == 0 else 0.035, 0.025))
    elif drum == "tick8_fast":
        mix.add(bar_start, k)
        mix.add(bar_start + bar * 0.5, k * 0.75)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.2))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.22))
        for h in range(16):
            mix.add(bar_start + h * bar / 16.0, hat(rng, 0.085 if h % 4 == 0 else 0.055, 0.024))
    elif drum == "shuffle":
        mix.add(bar_start, k * 0.9)
        mix.add(bar_start + bar * 0.5, k * 0.65)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.18))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.2))
        for h in range(8):
            mix.add(bar_start + h * bar / 8.0, hat(rng, 0.085 if h % 2 == 0 else 0.05, 0.03))
    elif drum == "cathedral":
        mix.add(bar_start, k * 0.95)
        mix.add(bar_start + bar * 0.5, k * 0.7)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.18))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.2))
        for h in range(12):
            mix.add(bar_start + h * bar / 12.0, hat(rng, 0.06 if h % 3 == 0 else 0.04, 0.025))
    elif drum == "finale":
        for b, amp in ((0.0, 0.95), (0.25, 0.75), (0.5, 0.9), (0.75, 0.78)):
            mix.add(bar_start + bar * b, k * amp)
        mix.add(bar_start + bar * 0.25, snare(rng, 0.22))
        mix.add(bar_start + bar * 0.75, snare(rng, 0.24))
        for h in range(8):
            mix.add(bar_start + h * bar / 8.0, hat(rng, 0.075 if h % 2 == 0 else 0.05))
    elif drum == "soft4":
        mix.add(bar_start, k * 0.5)
        mix.add(bar_start + bar * 0.5, k * 0.35)
        for h in range(8):
            mix.add(bar_start + h * bar / 8.0, hat(rng, 0.04 if h % 2 == 0 else 0.025, 0.03))
    else:
        raise SystemExit(f"알 수 없는 drum 패턴: {drum}")


def _master(buf: np.ndarray, peak_target: float, drive: float, fade_in: int, fade_out: int) -> np.ndarray:
    peak = float(np.max(np.abs(buf))) if len(buf) else 1.0
    if peak > 0:
        buf = buf * (peak_target / peak)
    buf = np.tanh(buf * drive) / np.tanh(drive)
    if len(buf) > fade_in + fade_out:
        if fade_in > 0:
            buf[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
        if fade_out > 0:
            buf[-fade_out:] *= np.linspace(1.0, 0.0, fade_out) ** 1.5
    return buf


def compose_song(song: dict) -> np.ndarray:
    bar = float(song["bar_seconds"])
    count_beats = int(song["count_in_beats"])
    measures = song["measures"]
    total_seconds = bar * (1 + len(measures))
    mix = Mix(total_seconds)
    rng = np.random.default_rng(song_seed(song["id"]))
    style_key = str(song.get("style", "march_c"))
    if style_key not in SONG_STYLE:
        raise SystemExit(f"알 수 없는 style '{style_key}' ({song['id']}) — SONG_STYLE에 추가하세요")
    style = SONG_STYLE[style_key]
    chords = style["chords"]
    drum = style["drum"]
    pulses = int(style.get("pulses", 8))
    bass_mode = str(style.get("bass", "4beat"))
    k = kick()
    # 1) 카운트인 1마디
    for i in range(count_beats):
        t = i * bar / count_beats
        click = count_click(i == 0, 0.40 if i == 0 else 0.34)
        mix.add(t, click)
    # 카운트인 낮은 패드(아주 약하게) — 첫 박자 감각
    mix.add(0.0, triangle_note(midi(48), bar, 0.10, 0.08))
    # 2) 연주 마디
    for m, measure in enumerate(measures):
        recipe = measure["recipe"]
        bar_start = bar * (1 + m)
        _chord_name, lead_tones, bass_root, bass_alt = chords[m % len(chords)]
        lead_notes = names(*lead_tones)
        starts = piece_boundaries(recipe)
        # 리드: 조각이 시작하는 곳(= 이전 조각 경계)에서 음 시작
        for i, st in enumerate(starts):
            frac = float(st)
            nxt = float(starts[i + 1]) if i + 1 < len(starts) else 1.0
            dur = (nxt - frac) * bar
            idx = (i + m) % len(lead_notes)
            note = lead_notes[idx]
            mix.add(bar_start + frac * bar, pulse_note(midi(note), dur, 0.24, 0.5, 0.005, 0.22, 0.70, 0.035, vibrato=0.004))
            if i == 0:
                mix.add(bar_start + frac * bar, pulse_note(midi(note) / 2.0, dur, 0.07, 0.25, 0.008, 0.25, 0.6, 0.04))
        # 아르페지오: 스타일이 정한 pulses만큼 반짝임 (격자와 무관)
        for p in range(pulses):
            t = bar_start + p * bar / pulses
            tone = lead_notes[(p * 2 + m) % len(lead_notes)]
            amp = 0.085 if p % 2 == 0 else 0.06
            mix.add(t, pulse_note(midi(tone), bar / pulses * 0.85, amp, 0.25, 0.003, 0.07, 0.35, 0.02))
        add_bass(mix, bass_mode, bar, bar_start, bass_root, bass_alt)
        add_drums(mix, drum, bar, bar_start, rng, k)
    # 3) 마스터링: 부드러운 소프트 클리핑 + 정규화 + 페이드아웃
    return _master(mix.buf, 0.82, 1.15, 220, int(0.25 * SR))


# 반주 루프 정의 — 오늘의 박자(daily_loop)와 악보 공방(loop_*). 모두 2.5초 마디·96 BPM 4박 기준.
LOOP_DEFS = {
    "daily_loop": {"bars": 8, "bar": 2.5, "style": "march_mix", "seed": "daily-loop", "lead": False, "beat_click": True},
    "loop_march": {"bars": 4, "bar": 2.5, "style": "march_c", "seed": "loop-march", "lead": True},
    "loop_clock": {"bars": 4, "bar": 2.5, "style": "clock_d", "seed": "loop-clock", "lead": True},
    "loop_star": {"bars": 4, "bar": 2.5, "style": "loop_star", "seed": "loop-star", "lead": False},
    "loop_bell": {"bars": 4, "bar": 2.5, "style": "loop_bell", "seed": "loop-bell", "lead": True},
}


def compose_loop(name: str) -> np.ndarray:
    """반복 재생용 반주 루프(리드 경계 정렬 없음). 끝·처음 60ms 페이드로 이음새를 부드럽게."""
    spec = LOOP_DEFS[name]
    bar = float(spec["bar"])
    bars = int(spec["bars"])
    style = SONG_STYLE[spec["style"]]
    chords = style["chords"]
    drum = style["drum"]
    pulses = int(style.get("pulses", 8))
    bass_mode = str(style.get("bass", "4beat"))
    rng = np.random.default_rng(song_seed(spec["seed"]))
    k = kick()
    mix = Mix(bar * bars)
    for m in range(bars):
        bar_start = m * bar
        _chord_name, lead_tones, bass_root, bass_alt = chords[m % len(chords)]
        lead_notes = names(*lead_tones)
        if spec.get("lead"):
            # 4박마다 코드 톤 멜로디 (리듬 베드)
            for b in range(4):
                note = lead_notes[(b * 2 + m) % len(lead_notes)]
                mix.add(bar_start + b * bar / 4.0, pulse_note(midi(note), bar / 4.0 * 0.92, 0.17, 0.5, 0.006, 0.22, 0.65, 0.05))
        for p in range(pulses):
            t = bar_start + p * bar / pulses
            tone = lead_notes[(p * 2 + m) % len(lead_notes)]
            amp = 0.075 if p % 2 == 0 else 0.05
            mix.add(t, pulse_note(midi(tone), bar / pulses * 0.85, amp, 0.25, 0.003, 0.07, 0.35, 0.02))
        add_bass(mix, bass_mode, bar, bar_start, bass_root, bass_alt)
        add_drums(mix, drum, bar, bar_start, rng, k)
        if spec.get("beat_click"):
            for b in range(4):
                mix.add(bar_start + b * bar / 4.0, count_click(b == 0, 0.12 if b == 0 else 0.08))
    edge = int(0.06 * SR)
    return _master(mix.buf, 0.80, 1.1, edge, edge)


def compose_title() -> np.ndarray:
    """타이틀·곡 선택 배경 음악 — 잔잔한 8비트 자장가 (C 장조, 80 BPM, 8마디 = 24초, 루프)."""
    bar = 3.0
    bars = 8
    mix = Mix(bar * bars)
    rng = np.random.default_rng(20261217)
    k = kick()
    chords = [
        ("C", ["C5", "E5", "G5", "E5"], "C3"),
        ("Am", ["A4", "C5", "E5", "C5"], "A2"),
        ("F", ["F4", "A4", "C5", "A4"], "F2"),
        ("G", ["G4", "B4", "D5", "B4"], "G2"),
        ("C", ["C5", "E5", "G5", "C6"], "C3"),
        ("Em", ["E4", "G4", "B4", "G4"], "E2"),
        ("F", ["F4", "A4", "C5", "A4"], "F2"),
        ("G", ["G4", "B4", "D5", "B4"], "G2"),
    ]
    melody = [
        ["E5", "G5", "C6", "G5", "E5", "D5", "E5", "G5"],
        ["A4", "C5", "E5", "C5", "A4", "G4", "A4", "C5"],
        ["F4", "A4", "C5", "A4", "F4", "E4", "F4", "A4"],
        ["G4", "B4", "D5", "B4", "G4", "F#4", "G4", "B4"],
        ["E5", "G5", "C6", "E6", "D6", "C6", "G5", "E5"],
        ["E4", "G4", "B4", "E5", "D5", "B4", "G4", "E4"],
        ["F4", "A4", "C5", "F5", "E5", "C5", "A4", "F4"],
        ["G4", "B4", "D5", "G5", "F5", "D5", "B4", "D5"],
    ]
    for m in range(bars):
        start = m * bar
        _name, tones, bass_root = chords[m]
        tone_notes = names(*tones)
        line_notes = names(*melody[m])
        for p in range(8):
            t = start + p * bar / 8.0
            if p % 2 == 0:
                mix.add(t, pulse_note(midi(line_notes[p]), bar / 8.0 * 1.6, 0.17, 0.5, 0.012, 0.35, 0.55, 0.09, vibrato=0.005))
            mix.add(t, pulse_note(midi(tone_notes[p % 4]), bar / 8.0 * 0.9, 0.055, 0.25, 0.006, 0.1, 0.35, 0.04))
        for b in range(4):
            mix.add(start + b * bar / 4.0, triangle_note(midi(names(bass_root)[0]) * (2.0 if b % 2 else 1.0), bar / 4.0 * 0.92, 0.24))
        for b in (0, 2):
            mix.add(start + b * bar / 4.0, k * 0.32)
        for h in range(4):
            mix.add(start + h * bar / 4.0 + bar / 8.0, hat(rng, 0.03, 0.05))
    buf = mix.buf
    peak = float(np.max(np.abs(buf))) if len(buf) else 1.0
    if peak > 0:
        buf = buf * (0.8 / peak)
    buf = np.tanh(buf * 1.1) / np.tanh(1.1)
    # 루프 이음새: 끝 60ms 페이드아웃, 시작 60ms 페이드인
    fade = int(0.06 * SR)
    buf[-fade:] *= np.linspace(1.0, 0.0, fade)
    buf[:fade] *= np.linspace(0.0, 1.0, fade)
    return buf


def decimate_to_output_rate(samples: np.ndarray) -> np.ndarray:
    """44100 → 22050 Hz: FFT로 11kHz 이상을 잘라(에일리어싱 방지) 절반으로 줄인다. 길이는 정확히 절반(샘플 단위)."""
    n = len(samples)
    if n % 2 != 0:
        n -= 1
        samples = samples[:n]
    m = n // 2
    spec = np.fft.rfft(samples)
    half = spec[: m // 2 + 1].copy()
    half[-1] = 0.0
    out = np.fft.irfft(half, n=m)
    peak = float(np.max(np.abs(out))) if len(out) else 1.0
    if peak > 0.0:
        out = out * (0.92 / peak)
    return out


def write_ogg(samples: np.ndarray, out_path: Path, quality: float = 0.6) -> None:
    """22050Hz 모노 OGG Vorbis로 저장한다. 1순위: soundfile(libsndfile), 2순위: ffmpeg(libvorbis)."""
    down = np.clip(decimate_to_output_rate(samples), -1.0, 1.0).astype(np.float32)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        import soundfile as sf  # type: ignore
        sf.write(str(out_path), down, SR_OUT, format="OGG", subtype="VORBIS", compression_level=quality)
        return
    except Exception:
        pass
    pcm = (down * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as td:
        wav_path = Path(td) / "tmp.wav"
        with wave.open(str(wav_path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR_OUT)
            w.writeframes(pcm.tobytes())
        cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", "4", "-ar", str(SR_OUT), "-ac", "1", str(out_path)]
        subprocess.run(cmd, check=True)


def main() -> None:
    data = json.loads(DATA.read_text(encoding="utf-8"))
    SOUNDS.mkdir(exist_ok=True)
    for idx, song in enumerate(data["songs"], start=1):
        buf = compose_song(song)
        audio = str(song.get("audio") or f"res://sounds/song{idx}.ogg")
        out = SOUNDS / audio.rsplit("/", 1)[-1]
        write_ogg(buf, out, 0.76)
        expected = float(song["bar_seconds"]) * (1 + len(song["measures"]))
        print(f"{out.name}: {len(buf) / SR:.3f}s (기대 {expected:.3f}s), {out.stat().st_size / 1024:.1f} KB, "
              f"style={song.get('style', '?')}, 경계 {sum(len(m['recipe']) for m in song['measures'])}조각")
    title = compose_title()
    out = SOUNDS / "title_theme.ogg"
    write_ogg(title, out, 0.8)
    print(f"{out.name}: {len(title) / SR:.3f}s, {out.stat().st_size / 1024:.1f} KB")
    for name in LOOP_DEFS:
        buf = compose_loop(name)
        out = SOUNDS / f"{name}.ogg"
        write_ogg(buf, out, 0.7)
        print(f"{out.name}: {len(buf) / SR:.3f}s, {out.stat().st_size / 1024:.1f} KB (루프)")


if __name__ == "__main__":
    sys.exit(main())
