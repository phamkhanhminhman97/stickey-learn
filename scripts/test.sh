#!/bin/sh
# Chạy toàn bộ test.
# Bộ công cụ dòng lệnh trên máy này nạp plugin macro TestingMacros chập chờn: đo ngày 29/11/2026, khoảng một nửa số lần
# biên dịch lại test thất bại (4/8 ở chế độ mặc định, 4/8 với -j 1), nên song song hoá không phải nguyên nhân.
# Script thử biên dịch lại tối đa 10 lần, chỉ thử lại khi lỗi duy nhất là plugin, rồi chạy test bằng --skip-build.
set -u
cd "$(dirname "$0")/.."

LOG="${TMPDIR:-/tmp}/stickylearn-build-tests.log"
tries=0
until swift build --build-tests > "$LOG" 2>&1; do
  tries=$((tries + 1))
  real=$(grep 'error:' "$LOG" | grep -v -E 'TestingMacros|SwiftCompile|Build failed|nonzero exit code' | head -5)
  if [ -n "$real" ]; then
    echo "Lỗi biên dịch thật (không phải lỗi plugin):"
    echo "$real"
    exit 1
  fi
  if [ "$tries" -ge 10 ]; then
    echo "Plugin TestingMacros vẫn lỗi sau $tries lần thử."
    exit 1
  fi
  echo "Plugin TestingMacros chưa nạp được (lần $tries), thử lại..."
done
swift test --skip-build
