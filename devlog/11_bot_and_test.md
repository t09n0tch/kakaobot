# 11. 봇 뼈대와 가짜 Iris 테스트

**요약:** 접두사 명령에만 답하는 봇 뼈대를 만들고, Iris를 흉내 내는 가짜 서버로 시험했어요. 6개 시나리오 모두 기대대로 동작했어요.

## bot.py 동작

| 입력 | 봇의 반응 |
|---|---|
| `!핑` | `퐁` |
| `!봇 <할 말>` | `generate_reply()` 결과 (지금은 "이름님: 할 말". 여기에 LLM을 붙일 예정) |
| 새 멤버 입장 | `○○님 어서 오세요!` |
| 접두사 없는 대화, 모르는 명령 | 무시 |
| 봇 자신이 보낸 메시지 | 무시 (무한 루프 방지) |
| `BOT_ROOMS`에 없는 방 | 무시 |

설정은 환경변수 `BOT_ROOMS`(반응할 방 이름, 쉼표 구분), `BOT_PREFIX`(기본 `!`), `IRIS_URL`로 바꿔요.

## 가짜 Iris 서버 (test/fake_iris.py)

```mermaid
flowchart LR
  F[fake_iris.py<br/>aiohttp] -->|/ws로 시나리오 메시지 6개| B[bot.py]
  B -->|GET /config| F
  B -->|POST /reply| F
  F --> C{보낸 답 == 기대값?}
```

- Iris와 같은 모양으로 `GET /config`, `GET /ws`, `POST /reply`를 흉내 내요.
- 메시지 형식은 Iris README의 `msg`, `room`, `sender`, `json` 필드와 irispy-client가 읽는 `json` 안의 필드(`chat_id`, `user_id`, `v.origin` 등)를 맞췄어요.

## 결과

| 시나리오 | 기대 | 결과 |
|---|---|---|
| 철수 `!핑` | `퐁` | ✅ |
| 영희 `!봇 안녕 반가워` | `영희님: 안녕 반가워` | ✅ |
| 철수 `그냥 대화` | 무시 | ✅ |
| 봇 자신 `!핑` | 무시 | ✅ |
| 철수 `!없는명령` | 무시 | ✅ |
| 민수 입장 (NEWMEM) | `민수님 어서 오세요!` | ✅ |
| `BOT_ROOMS="다른방"` | 답 0개 | ✅ |
| `BOT_ROOMS="다른방,테스트방"` | 위와 같은 답 3개 | ✅ |

환경: irispy-client 0.2.2, websockets 17.4, aiohttp 3.14.5, Python 3.12

## 한계
- 가짜 서버는 Iris의 실제 메시지 형식을 README와 클라이언트 소스로 추정해서 만든 거예요. 실제 Iris가 보내는 필드가 다르면 단톡방에서 다시 확인해야 해요.
