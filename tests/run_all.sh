#!/bin/bash
# 모든 headless 테스트를 실행하고 요약한다.
# 사용법: bash tests/run_all.sh
set -u
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT_BIN:-/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot}"
TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
tests=(
  test_frac_ops
  test_chart_db
  test_judge_rules
  test_song_clock
  test_save_game
  test_run_flow
  test_bypass
  test_ui_regression
  test_challenge
  test_daily
  test_compose
)
fail=0
for t in "${tests[@]}"; do
  if [ -n "$TIMEOUT_BIN" ]; then
    out=$("$TIMEOUT_BIN" 180 "$GODOT" --headless --path . -s "res://tests/$t.gd" 2>&1)
  else
    out=$("$GODOT" --headless --path . -s "res://tests/$t.gd" 2>&1)
  fi
  code=$?
  summary=$(printf '%s\n' "$out" | grep -E "passed=[0-9]+ failed=[0-9]+" | tail -1)
  if [ -z "$summary" ]; then summary="(요약 없음)"; fi
  echo "$t: $summary (exit $code)"
  if [ $code -ne 0 ]; then
    fail=1
    printf '%s\n' "$out" | grep -E "FAIL|SCRIPT ERROR|Parse Error" | head -5
  fi
done
if [ $fail -eq 0 ]; then echo "ALL TESTS PASSED"; else echo "SOME TESTS FAILED"; fi
exit $fail
