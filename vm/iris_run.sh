#!/usr/bin/env bash
# iris.service가 호출한다: Redroid 부팅을 기다렸다가 Iris를 포그라운드로 실행한다.
# (iris_control start -v 와 같은 명령. 포그라운드로 돌려야 systemd가 죽었을 때 다시 살린다.)
set -u
T="${ADB_TARGET:-127.0.0.1:5555}"

for _ in $(seq 1 120); do          # 최대 10분 대기 (VM 재부팅 직후 대비)
  adb connect "$T" >/dev/null 2>&1
  [[ "$(adb -s "$T" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]] && break
  sleep 5
done

# 카카오톡 26.x는 DB를 databases/<계정별 해시>/ 아래에 둔다. Iris v0.34는 databases/ 바로 아래만 보므로
# 해시 폴더의 DB 파일(-wal, -shm 포함)을 databases/에 심볼릭 링크로 걸어 준다. 링크라서 카카오톡 쪽은 그대로다.
adb -s "$T" shell "su root sh -c '
  D=/data/data/com.kakao.talk/databases
  S=\$(ls -d \$D/*/KakaoTalk.db 2>/dev/null | head -1)
  [ -n \"\$S\" ] || { echo \"[iris_run] 해시 폴더에 KakaoTalk.db 없음 (로그인 전?)\"; exit 0; }
  H=\$(dirname \$S); O=\$(stat -c %u:%g \$H)
  for b in KakaoTalk.db KakaoTalk2.db multi_profile_database.db crypto_database crypto_user_database; do
    for f in \$b \$b-wal \$b-shm; do
      [ -e \$D/\$f ] && [ ! -L \$D/\$f ] && continue   # 진짜 파일이 있으면 건드리지 않음
      ln -sfn \$H/\$f \$D/\$f && chown -h \$O \$D/\$f 2>/dev/null
    done
  done
  echo \"[iris_run] DB 링크: \$H\"
'"

# 이전 Iris가 남아 있으면 정리한다 (두 개가 뜨면 3000 포트가 충돌).
# 패턴을 [.]로 쓰는 건 pkill이 자기 자신을 부른 셸까지 잡지 않게 하려는 것.
adb -s "$T" shell "su root sh -c 'pkill -f party[.]qwer[.]iris[.]Main'" >/dev/null 2>&1 || true
sleep 1

exec adb -s "$T" shell "su root sh -c \"CLASSPATH=/data/local/tmp/Iris.apk app_process / party.qwer.iris.Main\""
