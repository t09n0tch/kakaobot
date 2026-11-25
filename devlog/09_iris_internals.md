# 09. Iris 동작 구조 분석

**요약:** Iris 최신 릴리스(v0.34, 2026-11-07)의 `iris_control` 스크립트와 Python 클라이언트 소스를 직접 읽었어요. 공식 스크립트에 Redroid 설치 기능이 있어서, 그 설정을 그대로 따르기로 했어요.

```mermaid
sequenceDiagram
  participant K as 카카오톡 DB
  participant I as Iris (안드로이드 안, :3000)
  participant B as bot.py (irispy-client)
  B->>I: GET /config (bot_id 받기)
  B->>I: WebSocket /ws 연결
  K-->>I: 새 메시지 감지·복호화
  I-->>B: {msg, room, sender, json}
  B->>B: v.origin으로 이벤트 분류<br/>MSG / NEWMEM / DELMEM
  B->>I: POST /reply {type, room, data}
  I-->>K: 단톡방으로 전송
```

## 릴리스 v0.34 구성
- `Iris.apk`, `Iris.apk.MD5`, `iris_control`, `iris_control.ps1`

## iris_control이 하는 일

| 명령 | 동작 |
|---|---|
| `install` | Iris.apk를 받아 MD5 확인 후 `/data/local/tmp/Iris.apk`로 push |
| `start` | `su root`로 `CLASSPATH=/data/local/tmp/Iris.apk app_process / party.qwer.iris.Main` 실행 |
| `start -v` | 같은 명령을 포그라운드로 실행 (로그가 보임) |
| `status` / `stop` | `ps`에서 `qwer` + `app_process` 프로세스를 찾아 확인·종료 |
| `install_redroid` | Docker 설치, binder 자동 로드 서비스, Redroid 컨테이너 생성 |

`install_redroid`의 Redroid 설정 (우리 스크립트가 따른 기준):
- 이미지 `redroid/redroid:14.0.0-latest`, `--privileged`, `--restart=always`
- `-v ~/data:/data`, 포트 `5555`(adb)와 `3000`(Iris)
- 기기 정보 `ro.product.model=SM-T970`, `ro.product.brand=Samsung` (갤럭시 탭 S7+)

## Iris API에서 알아 둘 것
- 기본 포트 3000. `/reply`, `/query`, `/rooms`, `/ws`, `/dashboard`, `/swagger` 등
- **인증이 없어요.** 포트를 외부에 열면 누구나 메시지를 읽고 보낼 수 있어요.
- DB 키는 Android Keystore(keystore2)에서 카카오톡 uid로 풀어요. 그래서 root가 필요해요.

## irispy-client 0.2.2 소스에서 확인한 것
- `Bot("127.0.0.1:3000")`: 주소는 반드시 `IP:PORT` 형식이에요. `localhost`는 검사에서 걸려요.
- 이벤트: `chat`(전체), `message`(MSG), `new_member`(NEWMEM), `del_member`(DELMEM), `unknown`, `error`
- `chat.reply("...")`는 `POST /reply`에 `{"type":"text","room":"<방 id>","data":"..."}`를 보내요.
- 연결이 끊기면 3초 뒤 자동으로 다시 붙어요.
- 내부 KV 저장소가 현재 폴더에 `iris.db`를 만들어요. 그래서 서비스의 작업 폴더를 정해 줬어요.

## 근거
- [Iris 저장소·릴리스](https://github.com/dolidolih/Iris/releases)
- [irispy-client 소스](https://github.com/dolidolih/irispy-client)
