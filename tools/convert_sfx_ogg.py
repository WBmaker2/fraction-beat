#!/usr/bin/env python3
"""sounds/wav_tmp/*.wav (gdfxr 생성) → sounds/*.ogg 변환 후 wav_tmp 삭제.
실행: ~/.local/bin/uv run --with soundfile --with numpy python tools/convert_sfx_ogg.py
"""
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "sounds" / "wav_tmp"
DST = ROOT / "sounds"

def main() -> None:
    files = sorted(SRC.glob("*.wav"))
    if not files:
        raise SystemExit("sounds/wav_tmp 에 wav 파일이 없습니다. 먼저 tools/gen_sfx.gd를 실행하세요.")
    for wav in files:
        data, sr = sf.read(str(wav), dtype="float32")
        if data.ndim > 1:
            data = data.mean(axis=1)
        peak = float(np.max(np.abs(data))) if len(data) else 1.0
        if peak > 0.98:
            data = data * (0.98 / peak)
        out = DST / (wav.stem + ".ogg")
        sf.write(str(out), data.astype(np.float32), sr, format="OGG", subtype="VORBIS", compression_level=0.55)
        print(f"{out.name}: {len(data) / sr:.2f}s, {out.stat().st_size / 1024:.1f} KB (sr={sr})")
        wav.unlink()
    try:
        SRC.rmdir()
    except OSError:
        pass

if __name__ == "__main__":
    main()
