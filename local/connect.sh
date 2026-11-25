#!/usr/bin/env bash
# 로컬 PC(Mac mini 등)에서 실행한다: VM의 adb·Iris 포트를 SSH 터널로 가져오고 scrcpy로 안드로이드 화면을 띄운다.
#   준비(Mac): brew install scrcpy && brew install --cask android-platform-tools google-cloud-sdk
#   사용법:    bash local/connect.sh            (VM, ZONE 환경변수로 바꿀 수 있음)
#   터널 끄기: pkill -f "15555:127.0.0.1:5555"
#   직접 SSH(22번)가 막힌 네트워크면: IAP=1 bash local/connect.sh  (Google IAP를 거쳐 접속)
set -euo pipefail
VM="${VM:-kakaobot}"
ZONE="${ZONE:-asia-northeast3-a}"
LOCAL_ADB=15555     # 로컬 5555는 에뮬레이터 등과 겹칠 수 있어서 다른 번호를 쓴다
LOCAL_IRIS=13000

if ! pgrep -f "$LOCAL_ADB:127.0.0.1:5555" >/dev/null; then
  EXTRA=(); [[ "${IAP:-0}" == 1 ]] && EXTRA=(--tunnel-through-iap)
  gcloud compute ssh "$VM" --zone "$ZONE" ${EXTRA[@]+"${EXTRA[@]}"} -- -N -f \
    -o ExitOnForwardFailure=yes \
    -L "$LOCAL_ADB:127.0.0.1:5555" \
    -L "$LOCAL_IRIS:127.0.0.1:3000"
fi

adb connect "127.0.0.1:$LOCAL_ADB"
echo
echo "APK 설치:      adb -s 127.0.0.1:$LOCAL_ADB install KakaoTalk.apk"
echo "분할 APK일 때: adb -s 127.0.0.1:$LOCAL_ADB install-multiple *.apk"
echo "Iris 대시보드: http://127.0.0.1:$LOCAL_IRIS/dashboard  (Iris 시작 후)"
echo
# Redroid에는 opus 오디오 인코더가 없어서 오디오를 켜 두면 scrcpy가 바로 죽는다. 화면만 쓴다.
# 원격이라 해상도·비트레이트를 낮춰 끊김을 줄인다.
scrcpy -s "127.0.0.1:$LOCAL_ADB" --no-audio --max-size=1280 --video-bit-rate=4M
