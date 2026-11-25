# 04. Mac mini 대안: openkakao-cli

**요약:** LOCO 대신 맥용 공식 카카오톡 앱을 접근성(Accessibility) API로 조작하는 openkakao-cli가 Mac mini에 맞는 대안이었어요. 다만 서버에 올리고 싶다는 요구 때문에 이번에는 Redroid 쪽으로 갔어요.

```mermaid
flowchart LR
  C[openkakao-cli] -->|접근성 API로 화면 구조를 읽고 입력| A[맥 카카오톡 앱<br/>로그인 상태]
  A <-->|공식 앱이 통신| S[카카오 서버]
  C -.->|서버에 직접 접속 안 함| S
```

## 특징
- 공식 앱의 코드 서명을 확인한 뒤, 앱 화면의 UI 구조를 직접 읽어요. 스크린샷을 비교하는 방식이 아니에요.
- **받기:** `openkakao-cli --json notif-watch` (macOS 알림을 한 줄씩 JSON으로 내보냄), 백그라운드용 `ax-watch`
- **보내기:** `openkakao-cli local-send "방이름" "메시지"`. 단톡방은 방 이름으로 지정해요.
- **설치:** `brew tap JungHoonGhae/openkakao && brew install openkakao-cli`

## Mac mini에서 쓸 때 걸리는 점
- GUI 로그인 세션이 있어야 해요 (자동 로그인, 잠자기 끄기).
- 알림 기반이라 해당 단톡방 알림이 켜져 있어야 해요.
- 등록하지 않은 방은 보낼 때마다 Touch ID나 비밀번호를 물어요.
- 보낸 메시지에 서명 줄과 보이지 않는 워터마크가 붙어요 (서명 줄은 끌 수 있음).

## 판단
- Mac mini를 24시간 켜 둘 수 있으면 가장 위험이 낮은 길이에요.
- 사용자가 "서버에 올려서는 못 하냐"고 해서 05번 비교로 넘어갔어요.

## 근거
- [openkakao-cli](https://github.com/JungHoonGhae/openkakao-cli)
