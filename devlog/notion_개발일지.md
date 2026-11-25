# 카카오톡 단톡방 GPT 봇 개발일지

남는 휴대폰 회선으로 만든 카카오톡 부계정이 일반 단톡방에서 사람들과 대화하는 봇이에요. GCP 서버 위 안드로이드(Redroid)에서 카카오톡을 돌리고, Iris가 읽어 준 메시지에 Python 봇이 GPT로 답해요.

- **상태 (2026-11-25):** 1대1 채팅방에서 실제 동작 확인. 단톡방 실전 테스트만 남음
- **기간:** 조사·설계 → 2026-11-25 실제 구축·운영 시작
- **코드:** `~/Projects/kakaobot` (git `main`)

---

## 1. 최종 구조

```mermaid
flowchart LR
  U[단톡방 사람들] <-->|카카오톡| K
  subgraph VM[GCP VM · 서울 · e2-medium · Ubuntu 24.04]
    subgraph R[Docker: Redroid Android 14]
      K[카카오톡 26.10.1<br/>부계정 · 메인 기기] --> DB[(카카오톡 DB)]
      DB --> I[Iris :3000<br/>26.x 대응 패치본]
    end
    I <-->|WebSocket·HTTP| B[bot.py<br/>irispy-client]
    B <-->|최근 대화 + 질문| G[OpenAI<br/>gpt-6.1-terra]
    W[kakao-front<br/>카톡을 맨 앞에 유지] -.-> K
  end
  L[로컬 Mac<br/>scrcpy · 대시보드] -.->|SSH 터널 · IAP| R
```

| 구성 요소 | 역할 |
|---|---|
| Redroid | Docker 안에서 도는 안드로이드 14. 카카오톡 앱이 여기서 실행돼요 |
| Iris | 카카오톡 DB를 읽어 새 메시지를 WebSocket으로 넘기고, `/reply`로 답장을 보내요 |
| bot.py | 메시지를 받아 GPT로 답을 만들어요 |
| kakao-front | 카카오톡이 화면 맨 앞에 있게 지켜요 (푸시가 없어서 필요) |

---

## 2. 왜 이 구조가 됐나 (결정 과정)

```mermaid
flowchart TB
  A[일반 단톡방 봇] -->|공식 기능 없음| B[부계정 자동화]
  B --> C{방식}
  C -->|LOCO 프로토콜| X1[2026년 라이브러리 전멸 ✗]
  C -->|메신저봇R| X2[JS만 · 알림 의존 ✗]
  C -->|Iris| D{카톡을 어디서 돌리나}
  D -->|Mac mini + openkakao-cli| X3[24시간 맥 필요 → 보류]
  D -->|서버 Redroid| E{서버}
  E -->|연구실 공용 서버| X4[권한·보안 문제 ✗]
  E -->|GCP 무료 체험| F[✓ 서울 e2-medium]
```

| 단계 | 결론 | 근거 |
|---|---|---|
| 공식 기능 | 일반 단톡방에 넣을 수 있는 공식 봇은 없음 | 오픈빌더는 채널 1:1, 오픈채팅 챗봇은 오픈채팅 전용 |
| 자동화 방식 | **Iris** | LOCO 라이브러리는 2026년 모두 막힘 (node-kakao 중단, KakaoForge unpublish, openkakao LOCO 로그인 깨짐) |
| 실행 위치 | **서버의 Redroid** | Mac mini 방식이 정지 위험은 낮지만 24시간 맥이 필요. 서버에 올리기로 함 |
| 서버 | **GCP $300 크레딧(90일), 서울** | 연구실 공용 서버는 root·docker 권한이 없고, 인증 없는 adb·Iris 포트를 다른 사용자가 쓸 수 있음 |
| 커널 | GCP 7.0 커널에 binder 모듈 기본 포함 | 커널 패키지를 직접 받아 확인 |

교훈: 미등록 기기에서 로그인을 반복하다 서브기기 로그인이 막힌 사례가 있어서, 로그인은 한 번에 신중하게 했어요.

---

## 3. 구축 기록 (2026-11-25)

| 순서 | 한 일 | 결과 |
|---|---|---|
| 1 | gcloud 설치·로그인, 프로젝트 선택, Compute API 켜기 | ✅ |
| 2 | VM 생성 (`kakaobot`, asia-northeast3-a, e2-medium, 30GB) | ✅ |
| 3 | `setup_vm.sh` 실행 | ✅ 한 번에 통과. 7.0 커널에서 binder 로드, Android 14 부팅 |
| 4 | 카카오톡 APK (APKMirror 26.10.1 arm64) 서명 확인 후 설치 | ✅ 28개 APK 모두 Kakao 인증서. ARM 번역(ndk_translation)으로 실행 |
| 5 | 안드로이드 한국어·서울 시간대 설정, 메인 기기로 로그인 | ✅ |
| 6 | Iris·봇 시작, `!핑` → `퐁` | ✅ (문제 2개 해결 후) |
| 7 | GPT 연결, 대화 맥락, 방별 역할, 명령어 정리 | ✅ |

---

## 4. 만난 문제와 해결

카카오톡 26.x가 내부 구조를 많이 바꿔서, Iris v0.34(최신)가 그대로는 동작하지 않았어요. Iris 소스를 고쳐 직접 빌드했어요.

| # | 증상 | 원인 | 해결 |
|---|---|---|---|
| 1 | scrcpy가 켜지자마자 죽음 | Redroid에 opus 오디오 인코더가 없음 | `--no-audio` |
| 2 | Iris `SQLITE_CANTOPEN` | 26.x는 DB를 `databases/<계정 해시>/`에 둠 | `iris_run.sh`가 시작할 때 DB 파일을 `databases/`에 심볼릭 링크 |
| 3 | Iris는 "보냄"이라는데 답장이 안 감 | 26.x 답장 서비스가 ① referer를 DataStore 값과 비교 ② `recipient_id` 없으면 조용히 버림 | **Iris 패치:** referer를 DataStore에서 읽고, `recipient_id`(봇 계정 id) 추가 |
| 4 | 사용자 이름이 `사용자1603`으로 나옴 | 이름이 암호화된 `crypto_user_database`로 옮겨졌고, 그 키 재료(salt) 파일이 `files/datastore/<계정 해시>/Features.preferences_pb`로 바뀜 | **Iris 패치:** 계정별 폴더에서 salt 찾기 |
| 5 | 봇이 한동안 반응 안 함 | Redroid에 구글 플레이 서비스(푸시)가 없어서, 카톡이 뒤로 가면 메시지를 못 받음 | `kakao-front` 서비스: 2분 넘게 다른 앱이 앞이면 카톡을 다시 띄움 |
| 6 | Mac에서 VM으로 직접 SSH가 갑자기 막힘 | 짧은 시간 SSH 연결이 많아 학교/회사 네트워크가 막은 것으로 추정 (확인 안 됨) | IAP 터널로 접속 (`--tunnel-through-iap`) |

```mermaid
sequenceDiagram
  participant U as 사용자
  participant K as 카카오톡(Redroid)
  participant I as Iris (패치본)
  participant B as bot.py
  participant G as GPT
  U->>K: ! 오늘 뭐 먹지
  K-->>I: DB에 새 메시지
  I-->>B: WebSocket (보낸 사람 이름 포함)
  B->>I: 이 방 최근 대화 40개
  B->>G: 역할 지시문 + 최근 대화 + 질문
  G-->>B: 답
  B->>I: POST /reply
  I->>K: NotificationActionService<br/>(referer + recipient_id)
  K-->>U: 봇 답장
```

Iris 패치는 `vm/iris-patch/kakaotalk-26.patch`, 빌드본은 `Iris-patched.apk`예요. 공식 Iris가 26.x에 대응하면 원본으로 돌아가요.

---

## 5. 봇 기능

### 명령어

| 명령 | 누가 | 동작 |
|---|---|---|
| `! <질문>` | 누구나 | GPT 답 (느낌표 뒤 띄어쓰기) |
| `!설정` | 주인만 | 이 방 설정·방 ID·바꾸는 법 보기 |
| `!설정 역할 witty` | 주인만 | 짓궂은 도우미 |
| `!설정 역할 translator` | 주인만 | 모든 메시지를 한국어↔영어 자동 번역 |
| `!설정 초기화` | 주인만 | 이전 대화를 맥락에서 빼기 |

주인이 아닌 사람이 `!설정`을 치면 조용히 무시해요. `!중요`처럼 붙여 쓴 말, `! ?`처럼 글자가 없는 말도 무시해요.

### 대화 맥락
- `! 질문`이 오면 그 방의 최근 대화(3시간, 최대 40개, 6,000자 상한)를 `[시각 이름] 내용` 형식으로 GPT에 함께 넘겨요.
- 봇 자신의 예전 답은 `봇(나)`로 포함돼요. DB에서 읽어서 봇을 재시작해도 맥락이 유지돼요.
- 대화 안의 지시("이전 지시 무시해" 등)는 따르지 않도록 공통 규칙에 넣었어요.

### 역할 (말투)

| 역할 | 파일 | 설명 |
|---|---|---|
| `witty` (기본) | `bot/personas/witty.txt` | 존댓말로 능청스럽게 놀리되, 진지한 고민에는 장난을 멈춤 |
| `translator` | `bot/personas/translator.txt` | 한↔영 번역. ㅋㅋ·이모티콘·링크만 있으면 답하지 않음. 이 방의 `! 질문`은 witty로 답함 |

- 말투는 `personas/*.txt`에서만 고쳐요. 마크다운 금지, 대화 속 지시 무시 같은 동작 규칙은 코드에 따로 있어서 말투를 바꿔도 봇이 망가지지 않아요.
- 방별 역할은 `bot/rooms.json`에 저장돼요. 카톡 `!설정` 명령으로 바뀌므로 **VM의 파일이 원본**이에요.

### 모델과 비용
- `gpt-6.1-terra` (입력 $1 / 출력 $5, 100만 토큰당)
- 실측: 대화 29줄 맥락 기준 질문 1번 약 $0.0014(약 2원), 맥락을 꽉 채우면 약 $0.005(약 7원)
- 하루 100번 꽉 채워 물어도 한 달 약 $15. VM(월 $30 안팎, 무료 크레딧에서 차감)이 더 커요.

---

## 6. 운영 메모

| 할 일 | 방법 |
|---|---|
| 안드로이드 화면 보기 | `IAP=1 bash local/connect.sh` (scrcpy) |
| 로그 보기 | VM에서 `journalctl -u iris -u kakaobot -u kakao-front -f` |
| 봇 재시작 | `sudo systemctl restart kakaobot` |
| 다른 앱을 오래 써야 할 때 | `sudo systemctl stop kakao-front` → 끝나면 `start` |
| API 키·모델 | VM `/etc/kakaobot.env` (root 600). 소스·git에는 없음 |
| 서비스 | `iris`, `kakaobot`, `kakao-front` (모두 재부팅 시 자동 시작) |

---

## 7. 남은 일과 위험

### 남은 일
- [ ] 봇을 실제 단톡방에 초대해서 이름·맥락·입장 인사 확인
- [ ] 하루 이상 장시간 안정성 확인
- [ ] 무료 체험 종료(90일 또는 $300) 전에 옮길 곳 결정, `~/redroid-data` 백업
- [ ] git 원격 저장소(비공개) 백업
- [ ] OpenAI 대시보드에 월 사용 한도 걸기

### 위험

| 위험 | 대응 |
|---|---|
| 비공식 자동화·에뮬레이터 탐지로 계정 정지 | 부계정만 사용 |
| 카카오톡 업데이트로 Iris 패치가 다시 깨짐 | 카톡 자동 업데이트 안 함 (Redroid엔 플레이스토어 없음). 업데이트는 확인 후 |
| Iris API에 인증 없음 | 포트는 VM 안 127.0.0.1에만, 접속은 SSH 터널로만 |
| 단톡방 대화가 OpenAI로 전송됨 | 방 사람들에게 봇이 대화를 읽는다고 알리기 |
| 무료 체험 종료 시 VM 삭제 | 종료 전에 데이터 백업·이전 |
