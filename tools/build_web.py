#!/usr/bin/env python3
"""Build the Web version of fraction-beat (Godot 4.8, WebGL2 / no threads).

Steps:
  1. Copy runtime files to build/release-src (no editor tools, reference demos, addons, docs, tests, tools, caches).
  2. Strip editor-only settings (editor_plugins, MCP game helper autoload) from project.godot.
  3. Subset Noto Sans KR to the glyphs actually used by scripts/scenes/data.
  4. Run headless Web export (thread support off) into build/web.
  5. Add .nojekyll, font license, Korean HTML lang, PWA manifest/service worker, and print size report.

Run: python3 tools/build_web.py
(Adapted from the prior fraction-gems / fractional-spire projects' tools/build_web.py.)
"""

from __future__ import annotations

import gzip
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RELEASE = BUILD / "release-src"
WEB_OUT = BUILD / "web"
GODOT = Path(os.environ.get("GODOT_BIN", "/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot"))
UVX = Path(os.environ.get("UVX_BIN", "/Users/kimhongnyeon/.local/bin/uvx"))
FONT_SOURCE = ROOT / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
GLYPHS = BUILD / "glyphs.txt"

ROOT_IGNORE = {".godot", "build", "docs", "_ref", "_original", "tools", "tests", ".git", ".github", ".DS_Store",
               "_editor.log", "_editor_pid", "README.md", "CHANGELOG.md", "CREDITS.md"}
# 편집기 전용·연구용 애드온은 웹 빌드에서 제외한다 (godot_ai, gdfxr(효과음 생성 도구), ChiptunePlayer(채널 구성 참고용))
ADDON_IGNORE = {"godot_ai", "gdfxr", "Reproductor8Bits", "chiptune_player"}


def run(cmd: list[str], timeout: int = 300) -> None:
    print("$", " ".join(str(c) for c in cmd))
    result = subprocess.run(cmd, timeout=timeout, text=True, capture_output=True)
    if result.stdout.strip():
        print(result.stdout.strip()[-2000:])
    if result.stderr.strip():
        print(result.stderr.strip()[-2000:])
    if result.returncode != 0:
        raise SystemExit(f"command failed ({result.returncode}): {cmd[0]}")


def ignore_entries(directory: str, names: list[str]) -> set[str]:
    rel = Path(directory).resolve().relative_to(ROOT)
    ignored = {n for n in names if n in {".DS_Store", "_editor.log", "_editor_pid"}}
    if rel == Path("."):
        ignored.update(n for n in names if n in ROOT_IGNORE)
    elif rel == Path("addons"):
        ignored.update(n for n in names if n in ADDON_IGNORE)
    return ignored


def collect_glyphs() -> str:
    chars: set[str] = {chr(c) for c in range(0x20, 0x7F)}
    chars.update("★☆·—…“”‘’（）[]{}<>→←↑↓■◆◇♥♡×÷±•◀▶▸")
    exts = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".json"}
    for base in (ROOT / "scripts", ROOT / "scenes", ROOT / "data"):
        if not base.exists():
            continue
        for path in base.rglob("*"):
            if path.is_file() and path.suffix in exts:
                chars.update(path.read_text(encoding="utf-8", errors="ignore"))
    chars.update((ROOT / "project.godot").read_text(encoding="utf-8", errors="ignore"))
    return "".join(sorted(c for c in chars if ord(c) >= 0x20 and c not in "\r\n"))


def subset_font(release: Path) -> None:
    if not FONT_SOURCE.exists():
        raise SystemExit(f"font not found: {FONT_SOURCE}")
    uvx_env: str = os.environ.get("UVX_BIN", "")
    if uvx_env:
        uvx = uvx_env if Path(uvx_env).exists() else shutil.which(uvx_env)
    else:
        uvx = str(UVX) if UVX.exists() else shutil.which("uvx")
    pyftsubset = shutil.which("pyftsubset")
    if not uvx and not pyftsubset:
        raise SystemExit("uvx 또는 pyftsubset(fonttools)이 필요합니다")
    GLYPHS.write_text(collect_glyphs(), encoding="utf-8")
    print(f"font subset glyphs: {len(GLYPHS.read_text(encoding='utf-8'))}")
    target = release / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
    target.parent.mkdir(parents=True, exist_ok=True)
    subset_args = [
        str(FONT_SOURCE),
        f"--text-file={GLYPHS}",
        f"--output-file={target}",
        "--layout-features=*",
        "--no-hinting",
    ]
    if uvx:
        cmd = [str(uvx), "--from", "fonttools==4.55.0", "pyftsubset", *subset_args]
    else:
        cmd = [str(pyftsubset), *subset_args]
    run(cmd, timeout=240)


# PulseLite UI SFX 중 실제로 쓰는 이벤트의 추천 파일만 남긴다 (CC BY 4.0 출처는 크레딧에 표시).
# 쓰는 이벤트: button_click, button_hover, toggle_on/off, error, notification, transition, coin_pickup, reward, level_up
PULSE_KEEP = {
    "click/click_03.wav", "hover/hover_01.wav", "toggle/toggle_01.wav", "toggle/toggle_02.wav",
    "error/error_01.wav", "notify/notify_02.wav", "whoosh/whoosh_06.wav", "coin/coin_01.wav",
    "reward/reward_05.wav", "level_up/level_up_01.wav",
}


def prune_pulse_lite(release: Path) -> None:
    sounds_dir = release / "addons" / "pulselite_ui" / "sounds"
    if not sounds_dir.exists():
        return
    removed = 0
    for wav in list(sounds_dir.rglob("*.wav")):
        rel = wav.relative_to(sounds_dir).as_posix()
        if rel not in PULSE_KEEP:
            wav.unlink()
            imp = wav.with_suffix(".wav.import")
            if imp.exists():
                imp.unlink()
            removed += 1
    for d in sorted([d for d in sounds_dir.rglob("*") if d.is_dir()], key=lambda p: len(p.parts), reverse=True):
        try:
            d.rmdir()
        except OSError:
            pass
    print(f"pruned PulseLite UI sounds: removed {removed} unused wav files")


# 실제로 쓰는 아이콘만 남긴다 (lock: 잠금 카드, star/cog/speaker/speaker_mute/checkmark/info: UI 여유분)
ICON_KEEP = {"lock.svg", "star.svg", "cog.svg", "speaker.svg", "speaker_mute.svg", "checkmark.svg", "info.svg"}


def prune_art(release: Path) -> None:
    icons = release / "art" / "icons"
    if icons.exists():
        removed = 0
        for svg in list(icons.glob("*.svg")):
            if svg.name not in ICON_KEEP:
                svg.unlink()
                imp = svg.with_suffix(".svg.import")
                if imp.exists():
                    imp.unlink()
                removed += 1
        print(f"pruned unused icons: removed {removed} svg files")


def strip_editor_only_settings(path: Path) -> None:
    out: list[str] = []
    skip_section = False
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped == "[editor_plugins]":
            skip_section = True
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            skip_section = False
        if skip_section or stripped.startswith("_mcp_game_helper="):
            continue
        out.append(line)
    path.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")


def write_pwa_files(web_out: Path) -> None:
    """PWA: manifest + service worker (오프라인 캐시·홈 화면 설치). index.html에 등록 스크립트 추가."""
    pck = web_out / "index.pck"
    build_id = hashlib.sha256(pck.read_bytes()).hexdigest()[:10] if pck.exists() else "dev"
    manifest = {
        "name": "분수 비트: 박자 속 분수",
        "short_name": "분수 비트",
        "description": "마디(1)를 분수 악보로 채우고 조각이 끝나는 박자에 별북을 두드리는 리듬 게임",
        "lang": "ko",
        "start_url": "./",
        "scope": "./",
        "display": "standalone",
        "orientation": "landscape",
        "background_color": "#171a35",
        "theme_color": "#171a35",
        "icons": [
            {"src": "index.icon.png", "sizes": "128x128", "type": "image/png", "purpose": "any"},
            {"src": "index.apple-touch-icon.png", "sizes": "180x180", "type": "image/png", "purpose": "any"},
        ],
    }
    (web_out / "manifest.webmanifest").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    sw_js = f"""// 분수 비트: 박자 속 분수 — 서비스 워커 (오프라인 실행·홈 화면 설치)
const CACHE_NAME = 'fraction-beat-{build_id}';
const CORE_ASSETS = [
  './', './index.html', './index.js', './index.wasm', './index.pck',
  './index.icon.png', './index.apple-touch-icon.png', './index.png',
  './index.audio.worklet.js', './index.audio.position.worklet.js',
  './manifest.webmanifest'
];
self.addEventListener('install', (event) => {{
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_ASSETS).catch(() => undefined)).then(() => self.skipWaiting())
  );
}});
self.addEventListener('activate', (event) => {{
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key)))).then(() => self.clients.claim())
  );
}});
self.addEventListener('fetch', (event) => {{
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== location.origin) return;
  if (request.mode === 'navigate') {{
    event.respondWith(
      fetch(request).then((response) => {{
        if (response && response.ok) {{
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put('./index.html', copy));
        }}
        return response;
      }}).catch(() => caches.match('./index.html', {{ ignoreSearch: true }}))
    );
    return;
  }}
  event.respondWith(
    caches.match(request, {{ ignoreSearch: true }}).then((cached) => {{
      if (cached) return cached;
      return fetch(request).then((response) => {{
        if (response && response.ok) {{
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
        }}
        return response;
      }}).catch(() => caches.match('./index.html'));
    }})
  );
}});
"""
    (web_out / "sw.js").write_text(sw_js, encoding="utf-8")
    index = web_out / "index.html"
    html = index.read_text(encoding="utf-8")
    if 'rel="manifest"' not in html:
        html = html.replace("</head>", '\t\t<link rel="manifest" href="manifest.webmanifest" />\n\t\t<meta name="theme-color" content="#171a35" />\n\t</head>')
    if "serviceWorker.register('sw.js')" not in html:
        reg = """\t\t<script>
if ('serviceWorker' in navigator && location.protocol !== 'file:') {
\tvar hadController = !!navigator.serviceWorker.controller;
\tvar reloadedForSw = false;
\tnavigator.serviceWorker.addEventListener('controllerchange', function () {
\t\t// 새 빌드의 서비스 워커가 기존 캐시를 교체하면 새 자산으로 한 번만 다시 연다
\t\tif (hadController && !reloadedForSw) { reloadedForSw = true; location.reload(); }
\t});
\twindow.addEventListener('load', function () {
\t\tnavigator.serviceWorker.register('sw.js').catch(function (err) { console.warn('SW registration failed', err); });
\t});
}
\t\t</script>
"""
        html = html.replace("</body>", reg + "\t</body>")
    index.write_text(html, encoding="utf-8")


def main() -> None:
    if not GODOT.exists():
        raise SystemExit(f"Godot not found: {GODOT}")

    BUILD.mkdir(parents=True, exist_ok=True)
    (BUILD / ".gdignore").touch()
    for path in (RELEASE, WEB_OUT):
        if path.exists():
            shutil.rmtree(path)

    shutil.copytree(ROOT, RELEASE, ignore=ignore_entries)
    shutil.copy2(ROOT / "export_presets.cfg", RELEASE / "export_presets.cfg")
    strip_editor_only_settings(RELEASE / "project.godot")
    prune_pulse_lite(RELEASE)
    prune_art(RELEASE)
    subset_font(RELEASE)

    run([str(GODOT), "--headless", "--path", str(RELEASE), "--import"], timeout=300)
    # 첫 import 때 프로젝트 기본 글꼴(Noto Sans KR)을 먼저 읽어 경고가 날 수 있어 한 번 더 import해 캐시를 안정화한다.
    run([str(GODOT), "--headless", "--path", str(RELEASE), "--import"], timeout=300)
    (RELEASE / "build" / "web").mkdir(parents=True, exist_ok=True)
    run(
        [
            str(GODOT),
            "--headless",
            "--path",
            str(RELEASE),
            "--export-release",
            "Web",
            "build/web/index.html",
        ],
        timeout=300,
    )

    exported = RELEASE / "build" / "web"
    if not (exported / "index.html").exists():
        raise SystemExit("export finished without build/web/index.html")
    shutil.copytree(exported, WEB_OUT)

    (WEB_OUT / ".nojekyll").touch()
    shutil.copy2(ROOT / "assets" / "fonts" / "NotoSansKR-OFL.txt", WEB_OUT / "NotoSansKR-OFL.txt")
    index = WEB_OUT / "index.html"
    html = index.read_text(encoding="utf-8")
    index.write_text(html.replace('<html lang="en">', '<html lang="ko">'), encoding="utf-8")
    write_pwa_files(WEB_OUT)

    print("\nWeb build:")
    total = 0
    gzip_total = 0
    for path in sorted(WEB_OUT.iterdir()):
        if not path.is_file() or path.name.startswith("."):
            continue
        size = path.stat().st_size
        total += size
        gz = len(gzip.compress(path.read_bytes(), compresslevel=9)) if size > 50000 else 0
        gzip_total += gz
        extra = f"  gzip {gz / 1024 / 1024:5.2f} MB" if gz else ""
        print(f"  {path.name:32s} {size / 1024:9.1f} KB{extra}")
    print(f"  {'TOTAL':32s} {total / 1024 / 1024:9.2f} MB  gzip(50KB+) {gzip_total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    try:
        main()
    except subprocess.TimeoutExpired as exc:
        print(f"timeout: {exc}", file=sys.stderr)
        raise SystemExit(1)
