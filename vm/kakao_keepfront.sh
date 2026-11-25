#!/usr/bin/env bash
# kakao-front.service가 호출한다: 카카오톡이 안드로이드 화면 맨 앞에 있게 지킨다.
# Redroid에는 구글 플레이 서비스(푸시)가 없어서, 카카오톡이 뒤로 가면 새 메시지를 받지 못한다.
# 1분마다 맨 앞 앱을 보고, 카카오톡이 아닌 상태가 GRACE번(기본 2번 = 약 2분) 넘게 이어지면 카카오톡을 앞으로 띄운다.
# 사진 고르기처럼 잠깐 다른 화면을 쓰는 건 방해하지 않으려고 여유를 둔다.
set -u
T="${ADB_TARGET:-127.0.0.1:5555}"
PKG="com.kakao.talk"
INTERVAL="${INTERVAL:-60}"
GRACE="${GRACE:-2}"
miss=0

a() { adb -s "$T" "$@" 2>/dev/null; }

bring_front() {
  a shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER \
    -n "$PKG/.activity.SplashActivity" >/dev/null
}

while true; do
  adb connect "$T" >/dev/null 2>&1
  if [[ "$(a shell getprop sys.boot_completed | tr -d '\r')" == "1" ]]; then
    a shell svc power stayon true >/dev/null           # 화면이 꺼져 잠들지 않게
    top="$(a shell dumpsys activity activities | grep -m1 topResumedActivity | sed -E 's/.* u0 ([^/ ]+)\/.*/\1/' | tr -d '\r')"
    if [[ -z "$(a shell pidof "$PKG" | tr -d '\r')" ]]; then
      echo "카카오톡이 꺼져 있음 → 실행"
      bring_front; miss=0
    elif [[ -n "$top" && "$top" != "$PKG" ]]; then
      miss=$((miss + 1))
      if (( miss > GRACE )); then
        echo "맨 앞 앱이 $top (약 $((miss * INTERVAL / 60))분째) → 카카오톡을 앞으로"
        bring_front; miss=0
      fi
    else
      miss=0
    fi
  fi
  sleep "$INTERVAL"
done
