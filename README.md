# 카카오톡 단톡방 봇 (GCP + Redroid + Iris)

남는 회선으로 만든 카카오톡 부계정을 GCP 서버 위 안드로이드(Redroid)에 로그인시키고,
Iris가 읽어 준 메시지에 Python 봇이 답하는 구조예요.

```
 [단톡방 사람들]
       │  카카오톡
       ▼
 ┌──────────────── GCP VM (서울, Ubuntu 24.04) ─────────────────┐
 │  ┌──── Docker: Redroid (Android 14) ────┐                    │
 │  │  카카오톡 앱 (부계정 로그인)          │                    │
 │  │     │ DB                              │                    │
 │  │  Iris ── :3000 (HTTP·WebSocket) ──────┼──► bot.py (Python) │
 │  └──────────── adb :5555 ───────────────┘     irispy-client  │
 └───────────────────────┬──────────────────────────────────────┘
                         │ SSH 터널 (포트는 밖에 열지 않음)
                 로컬 PC: scrcpy 화면 · Iris 대시보드
```

## 폴더 구성

| 경로 | 어디서 실행 | 하는 일 |
|---|---|---|
| `vm/setup_vm.sh` | VM | Docker·adb 설치, binder 모듈, Redroid 컨테이너, Iris 내려받기, systemd 등록 |
| `vm/iris_run.sh` | VM (systemd가 호출) | 안드로이드 부팅을 기다렸다가 Iris를 실행 |
| `vm/systemd/*.service` | VM | `iris`, `kakaobot` 서비스 (재부팅 시 자동 시작) |
| `bot/bot.py` | VM | 봇 본체. `!핑`, `!봇 <할 말>`, 입장 인사 |
| `local/connect.sh` | 로컬 PC | SSH 터널 + scrcpy로 안드로이드 화면 띄우기 |
| `test/fake_iris.py` | 아무 데나 | 가짜 Iris 서버로 `bot.py` 시험 |

## 1. GCP 가입과 준비 (로컬 PC)
1. <https://cloud.google.com/free> 에서 무료 체험을 시작해요. 카드를 등록하면 $300 크레딧(90일)을 받아요.
2. gcloud CLI를 설치하고 로그인해요.
   ```bash
   brew install --cask google-cloud-sdk     # Mac 기준
   gcloud init                               # 로그인 + 프로젝트 만들기/선택
   gcloud services enable compute.googleapis.com
   ```

## 2. VM 만들기 (로컬 PC)
```bash
gcloud compute instances create kakaobot \
  --zone=asia-northeast3-a \
  --machine-type=e2-medium \
  --image-family=ubuntu-2404-lts-amd64 --image-project=ubuntu-os-cloud \
  --boot-disk-size=30GB --boot-disk-type=pd-balanced
```
- 서울 리전, 2 vCPU·4GB예요. 느리면 VM을 멈춘 뒤 `e2-standard-2`로 바꿔요.
- 방화벽 규칙은 추가하지 않아요. adb와 Iris는 VM 안(127.0.0.1)에만 열고, 접속은 SSH 터널로만 해요.

## 3. 코드 올리고 설치 (VM)
```bash
# 로컬 PC: 이 폴더를 가져와서(.venv 제외) VM에 복사
rsync -av --exclude .venv sjw@<연구실서버>:/hdd/hdd3/sjw/kakaobot ./
gcloud compute scp --recurse --zone asia-northeast3-a ./kakaobot kakaobot:~

# VM 접속 후 설치 (5~10분)
gcloud compute ssh kakaobot --zone asia-northeast3-a
cd ~/kakaobot && bash vm/setup_vm.sh
```
마지막에 "설치 완료"가 나오면 돼요. 중간에 멈추면 [8. 문제 해결](#8-문제-해결)을 보세요.

## 4. 카카오톡 설치와 로그인 (로컬 PC)
```bash
brew install scrcpy && brew install --cask android-platform-tools
bash local/connect.sh          # 안드로이드 화면이 창으로 떠요
```
1. 다른 터미널에서 카카오톡 APK를 설치해요: `adb -s 127.0.0.1:15555 install KakaoTalk.apk`
   - Redroid에는 플레이스토어가 없어서 APK를 직접 넣어야 해요. 카카오 공식 서명이 맞는지 확인되는 곳에서 받으세요.
   - 분할 APK(.apkm/.xapk)면 압축을 풀고 `install-multiple *.apk`로 설치해요.
2. scrcpy 창에서 카카오톡을 열고, 남는 회선 번호의 계정으로 로그인해요(문자 인증).
   - 기기 정보가 갤럭시 탭(SM-T970)으로 설정돼 있어서 카카오톡이 태블릿으로 인식할 수 있어요. 이 경우 휴대폰 계정에 태블릿을 추가로 붙이는 흐름이 나올 수 있어요 (추정이에요).
   - **로그인 실패를 여러 번 반복하지 마세요.** 미등록 기기에서 로그인을 반복하다 서브기기 로그인이 막힌 사례가 있어요.
3. 봇 계정을 단톡방에 초대하고, 그 방에서 메시지를 몇 개 주고받아요. Iris가 읽을 DB가 채워져요.

## 5. 봇 시작 (VM)
```bash
sudo systemctl start iris kakaobot
journalctl -u iris -u kakaobot -f     # "웹소켓에 연결되었습니다"가 나오면 연결된 것
```
단톡방에서 `!핑`을 보내서 `퐁`이 오면 성공이에요.

## 6. 봇 설정 바꾸기
`/etc/systemd/system/kakaobot.service`의 `Environment=` 줄을 고치고 `sudo systemctl daemon-reload && sudo systemctl restart kakaobot` 해요.

| 변수 | 기본값 | 뜻 |
|---|---|---|
| `BOT_ROOMS` | (비움) | 반응할 방 이름, 쉼표로 구분. 비우면 모든 방 |
| `BOT_PREFIX` | `!` | 명령 접두사 |
| `IRIS_URL` | `127.0.0.1:3000` | Iris 주소. 반드시 `IP:PORT` (localhost 안 됨) |

대화 기능(LLM)은 `bot/bot.py`의 `generate_reply()`만 바꾸면 붙어요.

## 7. 로컬에서 봇만 시험하기
VM 없이 `bot.py`의 동작을 확인할 수 있어요.
```bash
uv venv test/.venv && uv pip install --python test/.venv/bin/python -r bot/requirements.txt aiohttp
cd test && .venv/bin/python fake_iris.py 39001 ../bot/bot.py    # "결과: 통과"
```

## 8. 문제 해결

| 증상 | 확인·조치 |
|---|---|
| 5단계에서 부팅이 안 끝남 | `sudo docker logs redroid`. adb가 안 붙으면 `docker run` 끝에 `androidboot.redroid_gpu_mode=guest`를 붙여 컨테이너를 다시 만들어요 (`sudo docker rm -f redroid` 후 setup 재실행). |
| 재부팅 후 binder가 없음 | `sudo apt install linux-modules-extra-$(uname -r)` 후 `sudo modprobe binder_linux` |
| 컨테이너가 조금 돌다 죽음 | VM 사양을 올려 보고(`e2-standard-2`), `dmesg`에서 binder 관련 오류를 봐요. 7.0 커널과 Redroid의 궁합은 확인하지 못했어요. |
| Iris가 안 뜸 | `journalctl -u iris`. 수동 실행: `cd vm/iris && ./iris_control start -v` |
| 봇이 답을 안 함 | `journalctl -u kakaobot`. `BOT_ROOMS`의 방 이름이 카카오톡 표시 이름과 같은지 확인 |

## 9. 비용과 주의할 점
- 무료 체험은 90일이 지나거나 $300을 다 쓰면 끝나고, VM도 같이 사라져요. 옮겨 갈 거면 그 전에 `~/redroid-data`를 백업해요.
- Iris API에는 인증이 없어요. 포트를 VM 밖에 열지 마세요.
- 카카오 운영정책상 비공식 자동화와 에뮬레이터 환경은 제재 대상이 될 수 있어요. 본계정은 쓰지 마세요.

## 근거로 삼은 자료
- Iris v0.34 (2026-11-07): <https://github.com/dolidolih/Iris> — `iris_control install_redroid`의 Redroid 설정을 그대로 따랐어요.
- irispy-client 0.2.2: <https://github.com/dolidolih/irispy-client>
- Redroid: <https://github.com/remote-android/redroid-doc>
- PyKakaoDBBot (구버전, 로그인·문제 해결 참고): <https://github.com/dolidolih/PyKakaoDBBot>
