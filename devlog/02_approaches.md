# 02. 자동화 방식 비교 (Iris · 메신저봇R · LOCO)

**요약:** 부계정을 자동화하는 방식은 세 가지예요. 처음엔 LOCO를 골랐지만 지금 다 막혀 있어서(03), 결국 Iris로 정했어요.

```mermaid
flowchart TB
  A[부계정 자동화] --> I[Iris<br/>루팅 안드로이드의 카톡 DB를 읽음]
  A --> M[메신저봇R<br/>카톡 알림을 읽고 알림으로 답장]
  A --> L[LOCO<br/>카톡 통신 프로토콜을 직접 구현]
  I --> I2[폰 또는 Redroid 필요]
  M --> M2[안드로이드 폰 필요 · 루팅 불필요]
  L --> L2[PC만 있으면 됨 · 2026년 막힘]
```

## 비교

| 방식 | 필요한 것 | 장점 | 단점 |
|---|---|---|---|
| **Iris** | 루팅된 안드로이드 (실물 폰 또는 Redroid) | 원하는 언어로 서버 작성, 입장·퇴장 이벤트, 이미지 전송 | 루팅 필요, 정지 위험 |
| **메신저봇R** | 안드로이드 폰 | 설치가 가장 쉬움 | JavaScript만, 방마다 알림을 켜 둬야 함, 입장·퇴장 감지 어려움, 플레이스토어 버전이 오래됨 |
| **LOCO** (node-kakao 등) | PC만 | 폰이 필요 없음 | 정지 위험이 가장 높음, 2026년 기준 라이브러리가 모두 동작 안 함 |

## 방식별 메모
- **Iris:** 카카오톡 DB를 복호화해서 새 메시지를 HTTP나 WebSocket으로 넘기고, `POST /reply`로 답장해요. 클라이언트는 Python(irispy-client)과 TypeScript(node-iris)가 있어요. 예전 PyKakaoDBBot은 Iris로 대체됐어요(DEPRECATED).
- **메신저봇R:** 카카오톡 알림을 트리거로 JavaScript가 실행돼요. iOS에서는 안 돼요.
- **LOCO:** 카카오톡의 TCP 바이너리 프로토콜이에요(22바이트 헤더 + BSON 본문). 역분석 자료가 공개돼 있지만, 카카오 정책은 비정상 프로그램으로 프로토콜을 호출하는 걸 금지해요.

## 근거
- [Iris](https://github.com/dolidolih/Iris) · [irispy-client](https://github.com/dolidolih/irispy-client) · [node-iris](https://github.com/Tsuki-Chat/node-iris)
- [PyKakaoDBBot (구버전)](https://github.com/dolidolih/PyKakaoDBBot)
- [메신저봇R 알림 답장 예제 gist](https://gist.github.com/jisungbin/0a96a3b90b888416628724673bba0fba)
- [OpenKakao LOCO 프로토콜 문서](https://openkakao.vercel.app/docs/protocol/overview)
