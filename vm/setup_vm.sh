#!/usr/bin/env bash
# GCP Ubuntu 24.04 VM에서 실행한다: Redroid(도커 안드로이드) + Iris + 봇 실행 환경을 설치한다.
#   사용법: cd ~/kakaobot && bash vm/setup_vm.sh
# 여러 번 실행해도 된다(이미 된 단계는 건너뜀). 카카오톡 설치·로그인은 이 스크립트가 끝난 뒤 로컬 PC에서 한다.
set -euo pipefail

# Iris 공식 스크립트(iris_control install_redroid)와 같은 이미지·기기 정보를 쓴다.
REDROID_IMAGE="${REDROID_IMAGE:-redroid/redroid:14.0.0-latest}"
IRIS_VERSION="${IRIS_VERSION:-v0.34}"            # 2026-11-07 릴리스
DATA_DIR="${DATA_DIR:-$HOME/redroid-data}"       # 안드로이드 /data (카카오톡 데이터가 여기 쌓임)
ADB_TARGET="127.0.0.1:5555"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"   # kakaobot/ 폴더

step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
die()  { printf '\033[31m[실패] %s\033[0m\n' "$*" >&2; exit 1; }

step "1/7 환경 확인"
virt="$(systemd-detect-virt 2>/dev/null || true)"
echo "virt=${virt:-none}  kernel=$(uname -r)  arch=$(uname -m)"
case "$virt" in openvz|lxc|lxc-libvirt) die "컨테이너형 VPS($virt)에서는 binder 모듈을 올릴 수 없습니다." ;; esac

step "2/7 패키지 설치 (docker, adb, python venv)"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io adb python3-venv curl
sudo systemctl enable --now docker

step "3/7 binder 커널 모듈"
BINDER_OPTS='devices="binder,hwbinder,vndbinder"'
if ! lsmod | grep -q '^binder_linux'; then
  if ! sudo modprobe binder_linux devices="binder,hwbinder,vndbinder" 2>/dev/null; then
    # GCP 6.8 커널은 binder가 modules-extra 패키지에 들어 있다 (7.0 커널은 기본 패키지에 포함).
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "linux-modules-extra-$(uname -r)"
    sudo modprobe binder_linux devices="binder,hwbinder,vndbinder"
  fi
fi
lsmod | grep -q '^binder_linux' || die "binder_linux 모듈을 올리지 못했습니다."
echo "binder_linux 로드됨"
# 재부팅 후에도 자동으로 올라오게
echo "binder_linux" | sudo tee /etc/modules-load.d/redroid.conf >/dev/null
echo "options binder_linux $BINDER_OPTS" | sudo tee /etc/modprobe.d/redroid.conf >/dev/null

step "4/7 Redroid 컨테이너 ($REDROID_IMAGE)"
mkdir -p "$DATA_DIR"
if sudo docker ps -a --format '{{.Names}}' | grep -qx redroid; then
  echo "redroid 컨테이너가 이미 있습니다. 건너뜁니다."
  sudo docker start redroid >/dev/null
else
  # adb(5555)와 Iris(3000)는 VM 안(127.0.0.1)에만 연다. Iris API에는 인증이 없다.
  sudo docker run -itd --privileged --name redroid \
    -v "$DATA_DIR":/data \
    -p 127.0.0.1:5555:5555 \
    -p 127.0.0.1:3000:3000 \
    --restart=always \
    "$REDROID_IMAGE" \
    ro.product.model=SM-T970 \
    ro.product.brand=Samsung
fi

step "5/7 안드로이드 부팅 대기 (최대 5분)"
booted=0
for _ in $(seq 1 60); do
  adb connect "$ADB_TARGET" >/dev/null 2>&1 || true
  if [[ "$(adb -s "$ADB_TARGET" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]; then
    booted=1; break
  fi
  sleep 5
done
[[ $booted == 1 ]] || die "안드로이드가 부팅되지 않았습니다. 'sudo docker logs redroid'와 README의 문제 해결을 보세요."
echo "부팅 완료 (Android $(adb -s "$ADB_TARGET" shell getprop ro.build.version.release | tr -d '\r'))"

step "6/7 Iris $IRIS_VERSION 내려받아 안드로이드에 넣기"
mkdir -p "$HERE/vm/iris"
cd "$HERE/vm/iris"
base="https://github.com/dolidolih/Iris/releases/download/$IRIS_VERSION"
curl -fsSLo Iris.apk      "$base/Iris.apk"
curl -fsSLo Iris.apk.MD5  "$base/Iris.apk.MD5"
curl -fsSLo iris_control  "$base/iris_control"
chmod +x iris_control
want="$(awk '{print tolower($1)}' Iris.apk.MD5)"
got="$(md5sum Iris.apk | awk '{print $1}')"
[[ "$want" == "$got" ]] || die "Iris.apk MD5 불일치 (기대 $want, 실제 $got)"
if [[ -f "$HERE/vm/iris-patch/Iris-patched.apk" ]]; then
  # 카카오톡 26.x 대응 패치본 (vm/iris-patch/kakaotalk-26.patch 참고). 공식 Iris가 대응하면 이 파일을 지운다.
  adb -s "$ADB_TARGET" push "$HERE/vm/iris-patch/Iris-patched.apk" /data/local/tmp/Iris.apk >/dev/null
  echo "Iris-patched.apk → /data/local/tmp/Iris.apk (카카오톡 26.x 패치본)"
else
  adb -s "$ADB_TARGET" push Iris.apk /data/local/tmp/Iris.apk >/dev/null
  echo "Iris.apk → /data/local/tmp/Iris.apk (MD5 확인됨)"
fi
cd "$HERE"

step "7/7 봇 venv + systemd 서비스 등록"
python3 -m venv "$HERE/bot/.venv"
"$HERE/bot/.venv/bin/pip" install -q --upgrade pip
"$HERE/bot/.venv/bin/pip" install -q -r "$HERE/bot/requirements.txt"
chmod +x "$HERE/vm/iris_run.sh" "$HERE/vm/kakao_keepfront.sh"
for unit in iris kakaobot kakao-front; do
  sed -e "s|@USER@|$USER|g" -e "s|@HERE@|$HERE|g" "$HERE/vm/systemd/$unit.service" \
    | sudo tee "/etc/systemd/system/$unit.service" >/dev/null
done
sudo systemctl daemon-reload
# 부팅 시 자동 시작만 켜 둔다. 지금 바로 시작하는 건 카카오톡 로그인 뒤에 한다.
sudo systemctl enable iris.service kakaobot.service kakao-front.service >/dev/null

cat <<EOF

설치 완료. 다음 순서로 진행하세요 (README 4~6단계):
  1) 로컬 PC에서 local/connect.sh 로 화면을 띄우고 카카오톡 APK 설치 → 남는 회선 계정으로 로그인
  2) 봇 계정을 단톡방에 초대하고, 그 방에서 메시지를 몇 개 주고받기
  3) VM에서:  sudo systemctl start iris kakaobot
     로그:     journalctl -u iris -u kakaobot -f
EOF
