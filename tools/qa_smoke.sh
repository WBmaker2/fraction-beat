#!/bin/bash
# ego-browser 웹 스모크 테스트: 타이틀 → 곡 선택 → 1곡 시작(배너) 화면을 캡처한다.
# 사용법: bash tools/qa_smoke.sh [URL]
#   URL 기본값: http://127.0.0.1:8765/  (build/web 에서 python3 -m http.server 8765 --bind 127.0.0.1 실행 후)
# 사전 조건: ego-browser(ego lite) 설치. Playwright/Chromium headless 대신 ego-browser를 사용한다.
set -euo pipefail

URL="${1:-http://127.0.0.1:8765/}"
STAMP="$(date +%s)"
SPACE="fraction beat smoke ${STAMP}"
OUT_DIR="${QA_OUT_DIR:-/tmp}"

if ! command -v ego-browser >/dev/null 2>&1; then
  echo "ego-browser가 없습니다. ego-browser 스킬의 references/install.md를 참고해 설치하세요." >&2
  exit 1
fi
if [ -z "${QA_SKIP_SKILL:-}" ]; then
  ego-browser skill >/dev/null 2>&1 || true
fi

TITLE_SHOT="${OUT_DIR}/fb_qa_title_${STAMP}.png"
SELECT_SHOT="${OUT_DIR}/fb_qa_select_${STAMP}.png"
STAGE_SHOT="${OUT_DIR}/fb_qa_stage_${STAMP}.png"

ego-browser nodejs <<EOF
const task = await createTaskSpace("${SPACE}");
const page = task.page("p1");
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
await page.cdp("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
await page.goto("${URL}${URL.includes("?") ? "&" : "?"}qa=${STAMP}");
await page.waitForSelector("canvas", { timeout: 30000 });
await sleep(4200);
await page.screenshot({ path: "${TITLE_SHOT}" });
await page.mouse.click(254, 423, { label: "click start button" });
await sleep(1700);
await page.screenshot({ path: "${SELECT_SHOT}" });
await page.mouse.click(184, 376, { label: "choose song 1" });
await sleep(1100);
await page.screenshot({ path: "${STAGE_SHOT}" });
await task.finish({ keep: [] });
console.log("QA screenshots:", "${TITLE_SHOT}", "${SELECT_SHOT}", "${STAGE_SHOT}");
EOF
