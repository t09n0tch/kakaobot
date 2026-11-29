# 카카오톡 단톡방 GPT 봇 만들기

남는 휴대폰 회선으로 카카오톡 부계정을 만들고, 그 계정이 일반 단톡방에서 GPT로 대화하게 하는 방법이에요. 이 글대로 하면 같은 봇을 처음부터 만들 수 있어요.

- **기준:** 2026-11-26, 카카오톡 26.10.1, Iris v0.34(+패치), Ubuntu 24.04, GCP 서울
- **코드:** `kakaobot/` 폴더 (맨 아래 "코드 구성")

---

## 1. 완성하면 이렇게 돼요

| 입력 | 누가 | 봇의 동작 |
|---|---|---|
| `! <질문>` | 누구나 | 최근 대화·사진을 보고 답함. 최신 정보가 필요하면 웹 검색 |
| (번역 방의 모든 메시지) | 누구나 | 한국어↔영어 자동 번역 |
| `!설정` | 주인 | 이 방 설정 보기 |
| `!설정 역할 witty` / `translator` | 주인 | 방 역할 바꾸기 (짓궂은 도우미 / 번역 방) |
| `!설정 초기화` | 주인 | 이전 대화를 맥락에서 빼기 |
| `!설정 기억` | 주인 | 이 방이 배운 규칙·정보 보기/지우기 |
| `! 카피바라 온천하는 그림 그려줘` | 누구나 | 그림을 그려 방에 보냄 (gpt-image-2.6-flare, 약 20~40초, 같은 사람은 30초 간격) |
| `! 매일 아침 8시마다 오늘의 운세 보내줘` | 주인 | 예약 메시지 (매일·평일·주말·한 번). `!설정 예약`으로 보기/지우기 |
| `! 그게 아니라 …` | 누구나 | 봇이 이 방 규칙으로 기억 |
| `@봇` 멘션 | 누구나 | 봇이 그 방에서 나감 |
| (누가 방에 초대됨) | — | 들어온 사람 이름으로 인사 |

```mermaid
flowchart LR
  U[단톡방 사람들] <-->|카카오톡| K
  subgraph VM[GCP VM · 서울 · e2-medium · Ubuntu 24.04]
    subgraph R[Docker: Redroid Android 14]
      K[카카오톡<br/>부계정] --> DB[(카카오톡 DB)]
      DB --> I[Iris :3000<br/>패치본]
    end
    I <-->|WebSocket·HTTP| B[bot.py]
    B <-->|대화·사진·질문| G[OpenAI]
    B -.->|멘션되면 나가기<br/>adb 화면 조작| K
    W[kakao-front] -.->|카톡을 맨 앞에 유지| K
  end
  L[내 PC<br/>scrcpy] -.->|SSH 터널| R
```

| 구성 요소 | 역할 |
|---|---|
| Redroid | Docker 안에서 도는 안드로이드. 카카오톡 앱을 여기서 실행 |
| Iris | 카카오톡 DB를 읽어 새 메시지를 넘기고, 답장을 보내는 다리 |
| bot.py | 메시지를 받아 명령 처리, GPT 호출 |
| kakao-front | 카카오톡이 화면 맨 앞에 있게 지킴 (4-4) |

---

## 2. 무엇을 골랐고 왜

### 2-1. 부계정을 자동화하는 방법

| 방법 | 필요한 것 | 장점 | 단점 |
|---|---|---|---|
| 카카오 공식 챗봇 | — | 정식 기능 | 채널 1:1 또는 오픈채팅 전용. 일반 단톡방에 못 넣음 |
| LOCO 라이브러리 (node-kakao 등) | PC | 폰이 필요 없음 | 2026년 기준 동작하는 라이브러리 없음, 정지 위험 큼 |
| 메신저봇R | 안드로이드 폰 | 설치 쉬움 | JavaScript만, 알림 기반이라 입장 감지 등이 어려움 |
| **Iris** | 루팅된 안드로이드 (실물 또는 Redroid) | 원하는 언어로 봇 작성, 입장 이벤트, DB 직접 읽기 | root 필요, 비공식이라 정지 위험 |

**Iris를 골랐어요.** 일반 단톡방에서 쓸 수 있고 지금 동작하는 방법 중, 봇을 Python으로 자유롭게 짤 수 있는 건 Iris뿐이었어요.

### 2-2. 안드로이드를 어디서 돌릴까

| 위치 | 장점 | 단점 |
|---|---|---|
| 실물 안드로이드 폰 | 탐지 위험 가장 낮음 | 폰을 24시간 켜 두고 루팅해야 함 |
| 공용 서버의 Redroid | 이미 있는 장비 | root·docker 권한 필요, 인증 없는 포트를 다른 사용자가 쓸 수 있음 |
| **내 클라우드 VM의 Redroid** | 24시간, 내가 root | 에뮬레이터라 탐지 위험이 실물보다 큼, 비용 |

**클라우드 VM을 골랐어요.** 장비를 따로 두지 않고 서버에서 다 돌리고 싶었어요. 정지 위험은 부계정만 써서 감수해요.

### 2-3. 클라우드

| 서비스 | 무료 조건 | 한국 리전 | 비고 |
|---|---|---|---|
| Oracle Always Free | 계속 무료 (ARM 2코어·12GB) | 춘천(제약) | 자리 부족이 잦고, 사용률이 낮으면 회수될 수 있음 |
| **Google Cloud** | $300 크레딧 · 90일 | 서울 | 바로 만들 수 있음 |
| AWS | $100~200 · 6개월 | 서울 | |
| Azure | $200 · 30일 | 한국 중부 | |

**GCP를 골랐어요.** 바로 만들 수 있고 서울 리전이 있어요. GCP Ubuntu 24.04 커널(7.0)에는 Redroid에 필요한 binder 모듈이 기본으로 들어 있어요.

### 2-4. GPT 모델

| 용도 | 고른 모델 | 이유 |
|---|---|---|
| `! 질문` | gpt-6.2-sol | 아래 비교에서 검색·판단·잡담 모두 terra보다 좋고, astra와 거의 같은 품질에 가격은 1/4 |
| 번역 | gpt-6-luna | 아래 비교에서 속도와 자연스러움의 균형이 가장 좋음 |

질문 모델 비교 (봇과 같은 설정: witty 말투 + 웹 검색, 2026-11-28):

| 모델 | 가격 (입력/출력, 100만 토큰) | 검색 질문 | 판단 질문 | 잡담 |
|---|---|---|---|---|
| gpt-6.1-terra | $1 / $5 | 12.5초, 숫자 나열 | 사실만 정리 | 3.8초, 밋밋함 |
| **gpt-6.2-sol** | $2 / $10 | **8.8초, 핵심 짚어 줌** | **사용자 상황까지 확인** | **3.5초, 가장 자연스러움** |
| gpt-6.2-astra | $8 / $40 | 10.2초, sol과 비슷 | 가장 꼼꼼 | 5.0초 |

번역 모델 비교 (메신저체 6문장, 한↔영, 중앙값):

| 모델 | 속도 | 번역 느낌 |
|---|---|---|
| gpt-4.1-mini | 0.70초 | 빠르지만 뉘앙스가 가끔 과하거나 빠짐 |
| gpt-5.4-mini | 0.78초 | 반말을 존댓말로 바꾸는 경우가 있음 |
| gpt-4o-mini | 0.87초 | 딱딱한 직역 |
| **gpt-6-luna** | **1.09초** | 반말·존댓말과 "ㅋㅋ" 같은 메신저 느낌을 잘 살림 |
| gpt-6.1-terra | 1.74초 | 가장 자연스럽지만 느림 |

여러 사람이 빠르게 대화하는 방에서는 번역이 1초대여야 해서 luna를 썼어요.

### 2-5. 봇 내보내기 방법

| 방법 | 장점 | 단점 |
|---|---|---|
| 명령어 (`!나가기` 등) | 명확 | 명령어가 하나 늘어남 |
| **@멘션** | 카톡 기능 그대로, `!` 명령과 안 겹침 | 누구나 내보낼 수 있음 |

**멘션을 골랐어요.** "명령은 `!`, 내보내기는 `@`"로 나누면 헷갈리지 않아요. 멘션은 글자가 아니라 카카오톡이 붙여 주는 멘션 데이터(user_id)로 확인해서, 봇 이름을 그냥 말하는 것으로는 나가지 않아요.

---

## 3. 따라하기

### 3-0. 준비물
- 카카오톡 **부계정**용 휴대폰 번호 (문자 인증용). **본계정은 쓰지 마세요.**
- Google 계정 + 카드 (GCP 무료 체험용)
- OpenAI API 키
- 내 PC (아래 명령은 Mac 기준)
- `kakaobot/` 코드

### 3-1. 내 PC 준비
```bash
brew install --cask google-cloud-sdk android-platform-tools
brew install scrcpy
gcloud init                                   # 로그인 후 결제가 연결된 프로젝트 선택
gcloud config set compute/zone asia-northeast3-a
gcloud services enable compute.googleapis.com
```
`gcloud init`에서 프로젝트 선택이 넘어가 버리면 `gcloud config set project <프로젝트 ID>`로 직접 정해요.

### 3-2. VM 만들기
```bash
gcloud compute instances create kakaobot \
  --zone=asia-northeast3-a --machine-type=e2-medium \
  --image-family=ubuntu-2404-lts-amd64 --image-project=ubuntu-os-cloud \
  --boot-disk-size=30GB --boot-disk-type=pd-balanced
```
방화벽 규칙은 추가하지 않아요. adb와 Iris는 VM 안(127.0.0.1)에만 열고, 접속은 SSH 터널로만 해요.

### 3-3. 코드 올리고 설치 (5~10분)
```bash
gcloud compute scp --recurse --zone asia-northeast3-a ./kakaobot kakaobot:~
gcloud compute ssh kakaobot --zone asia-northeast3-a
cd ~/kakaobot && bash vm/setup_vm.sh          # 끝에 "설치 완료"가 나오면 성공
```
`setup_vm.sh`가 하는 일: Docker·adb 설치 → binder 모듈 로드(재부팅 후에도 유지) → Redroid 컨테이너(Android 14) → 부팅 대기 → **패치한 Iris**(`vm/iris-patch/Iris-patched.apk`)를 안드로이드에 넣기 → 봇 venv → systemd 서비스 3개 등록(`iris`, `kakaobot`, `kakao-front`).

### 3-4. 카카오톡 APK 확인하고 설치
Redroid에는 플레이스토어가 없어서 APK를 직접 넣어요.

| 받는 곳 | 장점 | 단점 |
|---|---|---|
| 내 안드로이드 폰에서 추출 (`adb shell pm path com.kakao.talk` → `adb pull`) | 플레이스토어 원본 | 안드로이드 폰 필요 |
| **APKMirror** (`.apkm`, arm64-v8a) | 폰 없이 가능, 사이트가 서명 연속성 검사 | 제3자 사이트라 직접 서명 확인 필수 |

안드로이드 폰이 없어서 APKMirror를 썼어요.

1. `.apkm`을 빈 폴더에 압축 풀어요 (zip 파일이에요).
2. 서명을 확인해요. 출력이 아래와 같아야 해요.
   ```bash
   apksigner verify --print-certs base.apk     # Android SDK build-tools 안에 있음
   # Signer #1 certificate DN: OU=kakaoteam, O=kakao, C=ko
   # Signer #1 certificate SHA-256 digest: 2b06cc3d47782d7c497c07f17cb5f859cd6bbcb66829f3e67b96b7a44820d2ce
   ```
3. 필요한 파일만 VM으로 올려 설치해요.
   ```bash
   gcloud compute ssh kakaobot --zone asia-northeast3-a --command 'mkdir -p ~/kakao_apk'
   gcloud compute scp --zone asia-northeast3-a base.apk split_config.arm64_v8a.apk \
     split_config.ko.apk split_config.en.apk split_config.xxhdpi.apk split_config.xxxhdpi.apk kakaobot:~/kakao_apk/
   # VM에서
   cd ~/kakao_apk && adb -s 127.0.0.1:5555 install-multiple *.apk     # Success
   ```
   Redroid 이미지에 ARM 번역이 들어 있어서 arm64 앱이 x86 VM에서 돌아요.

### 3-5. 안드로이드를 한국어로 (VM에서)
```bash
adb -s 127.0.0.1:5555 shell 'setprop persist.sys.locale ko-KR; setprop persist.sys.timezone Asia/Seoul; setprop ctl.restart zygote'
```
화면이 한 번 재시작되고, 이후 재부팅해도 유지돼요.

### 3-6. 카카오톡 로그인 (내 PC에서)
```bash
bash local/connect.sh          # SSH 터널 + scrcpy로 안드로이드 화면이 창으로 뜸
```
1. 카카오톡을 열고 부계정 번호로 문자 인증해요.
2. "이 기기에서 카카오톡을 사용할 방식"은 **메인으로 사용하기**를 골라요. 부계정 번호를 다른 폰에서 카카오톡으로 쓰고 있지 않다면 이게 가장 안정적이에요.
3. **로그인이 실패해도 연달아 다시 시도하지 마세요.** 미등록 기기에서 반복 로그인하다 막힌 사례가 있어요.

### 3-7. OpenAI 키와 모델 (VM에서)
```bash
sudo tee /etc/kakaobot.env >/dev/null <<'EOF'
OPENAI_API_KEY=sk-...
OPENAI_MODEL=gpt-6.2-sol
TRANSLATE_MODEL=gpt-6-luna
EOF
sudo chmod 600 /etc/kakaobot.env
```
키는 이 파일에만 둬요. 코드나 git에는 넣지 않아요.

### 3-8. 시작하고 확인
1. 내 본계정으로 봇 계정에 1:1 메시지를 몇 개 보내요 (카카오톡 DB가 만들어져요).
2. VM에서 서비스를 켜요.
   ```bash
   sudo systemctl start iris kakaobot kakao-front
   journalctl -u kakaobot -f        # "웹소켓에 연결되었습니다"가 나오면 연결됨
   ```
3. 1:1 채팅에서 `! 안녕`을 보내 답이 오면 성공이에요.

### 3-9. 주인(설정 권한) 등록
`!설정`은 `bot/rooms.json`의 `owners`에 있는 사람만 쓸 수 있어요. 내 user_id를 찾아 넣어요.
```bash
# 내 본계정으로 봇에게 아무 메시지나 보낸 뒤, VM에서
curl -s -X POST 127.0.0.1:3000/query -H 'Content-Type: application/json' \
  -d '{"query":"SELECT user_id, message FROM chat_logs ORDER BY _id DESC LIMIT 3"}'
```
`~/kakaobot/bot/rooms.json`에서:
```json
"owners": ["<내 user_id>"],
```
`rooms.json`은 메시지마다 다시 읽어서 재시작할 필요가 없어요.

### 3-10. 단톡방에 초대
봇 계정을 단톡방에 초대하면 끝이에요. 방마다 역할을 바꾸려면 그 방에서 `!설정 역할 translator`처럼 보내요.

---

## 4. 알아 둘 동작

### 4-1. `! 질문`에 GPT가 받는 것
- 지금 날짜·시각 (한국 시간)
- 이 방의 최근 대화: 3시간·최대 40개 (6,000자 상한), `[시각 이름] 내용` 형식. 봇 답은 `봇(나)`, 답장은 `(↪ 원래 보낸 사람: 원문) 내용`
- 최근 15분 안의 사진 최대 2장 (긴 변 1024px로 줄임)
- 웹 검색 도구 (필요할 때만 검색, 출처는 끝에 URL 하나)

`/etc/kakaobot.env`에서 조절할 수 있는 값: `BOT_CONTEXT_MESSAGES`, `BOT_CONTEXT_MINUTES`, `BOT_PHOTO_MINUTES`, `BOT_PHOTO_MAX`, `BOT_WEB_SEARCH=0`(검색 끄기), `BOT_COOLDOWN`(같은 사람 재질문 간격, 기본 5초). 바꾼 뒤 `sudo systemctl restart kakaobot`.

**웹 검색을 할 때만 두 번 답해요.** 정확한 답(gpt-6.2-sol)을 스트리밍으로 받다가 웹 검색이 시작되는 순간, 빠른 모델(gpt-6-luna)이 "무엇을 찾아 정리할지"를 1~2문장으로 먼저 보내고, 정확한 답이 끝나면 이어서 보내요. 사람 찾기·기억 같은 다른 도구나 검색 없는 답은 한 번만 보내요. 짧은 답보다 정확한 답이 먼저 끝나면 짧은 답은 버려요. (`FAST_MODEL`)

### 4-2. 말투 바꾸기
- 말투는 `bot/personas/<역할>.txt`만 고치면 돼요. 마크다운 금지·대화 속 지시 무시 같은 동작 규칙은 코드에 따로 있어서, 말투 파일을 어떻게 써도 봇이 망가지지 않아요.
- 새 역할을 만들려면 `personas/`에 txt를 하나 추가하고 `!설정 역할 <이름>`으로 켜요.
- 역할을 정하지 않은 방은 `witty`를 써요.

### 4-3. 방마다 따로 배우는 기억
방마다 `bot/memory/<방 ID>.json`에 기억을 쌓고, 그 방의 GPT 호출에만 붙여요.

| 기억 | 어떻게 쌓이나 | 어디에 쓰이나 |
|---|---|---|
| 규칙 | 누구든 `! 그게 아니라 이럴 때는 진심으로 응원해줘`처럼 바로잡으면, GPT가 기억 도구(`remember_rule`)로 규칙을 저장 | `! 질문` 답변, 번역 |
| 방 정보 | 6시간마다, 대화가 있었던 방의 새 대화를 요약해 갱신 (사람·주제·용어·분위기, 민감정보 제외) | `! 질문` 답변 |

| 멤버 메모 | 6시간마다 요약할 때 말한 사람마다 메모를 갱신하고, 대화 중에 오래 갈 사실(근황·취향·일정)이 나오면 GPT가 `note_person` 도구로 바로 추가 | 그 사람이 말 걸면 그 사람 메모를 앞세워 대응, 다른 멤버 메모는 짧게 참고 |

- 주인은 `!설정 기억`으로 보고, `!설정 기억 지우기 <번호>`, `!설정 기억 초기화`로 지워요.
- 기억은 [공통 규칙]을 바꾸지 못해요. 요약 주기는 `BOT_SUMMARY_HOURS`.

### 4-4. 카카오톡이 항상 앞에 있어야 해요
Redroid에는 구글 플레이 서비스(푸시)가 없어서, 카카오톡이 뒤로 가면 새 메시지를 받지 못해요. `kakao-front` 서비스가 1분마다 확인해서, 다른 앱이 2분 넘게 앞에 있으면 카카오톡을 다시 띄워요. scrcpy로 다른 앱을 오래 써야 하면 `sudo systemctl stop kakao-front`로 잠시 끄고, 끝나면 `start`로 켜요.

### 4-5. 멘션으로 나가기
카카오톡에는 나가기 API가 없어서 `bot/kakao_ui.py`가 adb로 화면을 눌러요.
1. 방 ID로 채팅방을 바로 열어요. 카카오톡이 알림을 누를 때 쓰는 내부 화면을 root로 호출해요.
   ```bash
   su root am start -n com.kakao.talk/.notification.NotificationGatewayActivity \
     -a com.kakao.talk.notification.action.CHAT_ROOM --el chat_id <방 ID> --el recipient_id <봇 user_id>
   ```
2. ☰(메뉴 더보기) → 메뉴 맨 아래까지 내림 → "채팅방 나가기" → 팝업 "채팅방을 나가시겠어요?" [나가기]

카카오톡 업데이트로 화면 글자가 바뀌면 깨질 수 있어요. 실패하면 봇이 방에 알려요.

---

## 5. 카카오톡 26.x 때문에 Iris를 고친 부분

Iris v0.34(최신)는 카카오톡 26.x에서 그대로는 동작하지 않아요. 바뀐 점과 대응이에요. 설치 스크립트가 다 자동으로 처리해요.

| 카카오톡 26.x 변화 | 증상 | 대응 | 위치 |
|---|---|---|---|
| DB가 `databases/<계정 해시>/`로 이동 | Iris `SQLITE_CANTOPEN` | Iris 시작 전 DB 파일을 `databases/`에 심볼릭 링크 | `vm/iris_run.sh` |
| 답장 확인값(referer)이 DataStore(`files/datastore/Hardware.preferences_pb`)로 이동 | 답장이 조용히 버려짐 | referer를 DataStore에서 읽기 | Iris 패치 |
| 답장에 `recipient_id`(받는 계정 id) 필수 | 답장이 조용히 버려짐 | 답장 인텐트에 봇 id 추가 | Iris 패치 |
| 사용자 DB 키 재료(salt)가 `files/datastore/<계정 해시>/Features.preferences_pb`로 이동 | 사람 이름이 안 나옴 | 계정별 폴더에서 salt 찾기 | Iris 패치 |

패치는 `vm/iris-patch/kakaotalk-26.patch`(진단용 `/userdb-query` 포함), 빌드본은 `Iris-patched.apk`예요. 직접 빌드하려면:
```bash
git clone --branch v0.34 https://github.com/dolidolih/Iris && cd Iris
git apply ../kakaobot/vm/iris-patch/kakaotalk-26.patch
echo "sdk.dir=$HOME/Library/Android/sdk" > local.properties   # JDK 17, Android SDK platform 35 필요
./gradlew :app:assembleDebug                                  # → output/Iris-debug.apk
```

---

## 6. 문제 해결

| 증상 | 해결 |
|---|---|
| scrcpy가 켜지자마자 꺼짐 | Redroid에 opus 오디오 인코더가 없음. `--no-audio` (connect.sh에 들어 있음) |
| 내 PC에서 VM으로 SSH가 타임아웃 | 네트워크가 막는 경우가 있음. `IAP=1 bash local/connect.sh`, gcloud 명령에는 `--tunnel-through-iap` |
| 봇이 한동안 반응 안 함 | 카카오톡이 뒤로 갔는지 확인 (4-4). `systemctl is-active kakao-front` |
| 사람 이름이 `사용자1234`로 나옴 | 패치한 Iris인지 확인. 친구가 아닌 멤버는 봇이 그 방을 연 뒤에 이름이 들어온 경우가 있음 |
| 로그 보기 | `journalctl -u iris -u kakaobot -u kakao-front -f` |

---

## 7. 비용과 주의

| 항목 | 비용 |
|---|---|
| VM (e2-medium) | 월 $30 안팎 (무료 크레딧에서 차감, 90일 또는 $300 소진 시 VM 삭제) |
| `! 질문` (gpt-6.2-sol, 입력 $2·출력 $10 / 100만 토큰) | 1번에 약 4~14원 (맥락 길이에 따라), 사진 1장이 붙으면 +약 4원 |
| 웹 검색 | 검색 1번마다 별도 요금 (OpenAI 가격 페이지 확인) |
| 번역 (gpt-6-luna) | 메시지마다 1번 (짧은 문장이라 저렴) |

- 카카오 운영정책상 비공식 자동화·에뮬레이터는 제재 대상이 될 수 있어요. **부계정만 쓰세요.**
- Iris API에는 인증이 없어요. 3000·5555 포트를 VM 밖에 열지 마세요.
- 단톡방 대화와 사진이 OpenAI로 전송돼요. 방 사람들에게 알려 두세요.
- 카카오톡을 업데이트하면 Iris 패치나 나가기 화면 조작이 깨질 수 있어요. 업데이트는 확인 후에 해요.
- 무료 체험이 끝나기 전에 `~/redroid-data`(카카오톡 데이터)를 백업하고 옮길 곳을 정해요.

---

## 코드 구성

| 경로 | 실행 위치 | 역할 |
|---|---|---|
| `vm/setup_vm.sh` | VM | 전체 설치 |
| `vm/iris_run.sh` | VM (`iris` 서비스) | 부팅 대기, DB 링크, Iris 실행 |
| `vm/kakao_keepfront.sh` | VM (`kakao-front` 서비스) | 카카오톡을 맨 앞에 유지 |
| `vm/iris-patch/` | — | 카카오톡 26.x 대응 Iris 패치와 빌드본 |
| `vm/systemd/*.service` | VM | `iris`, `kakaobot`, `kakao-front` |
| `bot/bot.py` | VM (`kakaobot` 서비스) | 봇 본체 |
| `bot/kakao_ui.py` | VM | 화면 조작 (나가기) |
| `bot/room_memory.py` | VM | 방별 기억 (규칙 저장, 6시간마다 방 정보 요약) |
| `bot/personas/*.txt` | VM | 역할별 말투 |
| `bot/rooms.json` | VM | 주인 목록, 방별 역할 (카톡 `!설정`으로 바뀜) |
| `local/connect.sh` | 내 PC | SSH 터널 + scrcpy |
| `test/fake_iris.py` | 아무 데나 | 가짜 Iris로 봇 시험 |

## 참고
- [Iris](https://github.com/dolidolih/Iris) · [irispy-client](https://github.com/dolidolih/irispy-client) · [Redroid](https://github.com/remote-android/redroid-doc)
- [OpenAI GPT-6.1 Terra (가격)](https://openai.com/index/introducing-gpt-6-1-terra/)
- [카카오 운영정책: 비정상 이용](https://talksafety.kakao.com/en/policy/stability/abnormalusage?lang=en)
