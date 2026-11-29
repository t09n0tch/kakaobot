#!/usr/bin/env bash
# Mac mini에서 실행한다: Lima VM 안 안드로이드(카카오톡) 화면을 scrcpy로 띄운다.
#   사용법: bash local/lima_screen.sh
# Mac의 127.0.0.1:25555 → VM 안 adb(127.0.0.1:5555)로 Lima SSH 연결에 터널을 붙인다 (이미 있으면 그대로).
set -euo pipefail
CFG="$HOME/.lima/kakaobot/ssh.config"
PORT=25555

limactl list kakaobot 2>/dev/null | grep -q Running || { echo "Lima VM이 꺼져 있어요: limactl start kakaobot"; exit 1; }
ssh -F "$CFG" -O forward -L "$PORT:127.0.0.1:5555" lima-kakaobot 2>/dev/null || true
adb connect "127.0.0.1:$PORT" >/dev/null
# Redroid에는 opus 오디오 인코더가 없어서 오디오를 끈다.
exec scrcpy -s "127.0.0.1:$PORT" --no-audio --max-size=1280 --video-bit-rate=4M
