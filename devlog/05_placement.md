# 05. 배치 구조: 하이브리드 vs 전부 서버

**요약:** LOCO가 막혀서 어떤 방식이든 "카카오톡 앱이 실제로 도는 기기"가 하나 필요해요. 그 기기를 어디에 두느냐로 두 구조를 비교했고, 전부 서버에 올리는 쪽(Redroid + Iris)을 골랐어요.

## 구조 A: 하이브리드 (카톡은 Mac mini, 봇 로직은 서버)

```mermaid
flowchart LR
  G[단톡방] <--> M[Mac mini<br/>카카오톡 앱 + openkakao-cli]
  M -->|notif-watch 메시지를 HTTP POST| S[서버<br/>봇 로직 · LLM]
  S -->|답장 텍스트| M
  M -->|local-send| G
```

## 구조 B: 전부 서버 (Redroid + Iris)

```mermaid
flowchart LR
  G[단톡방] <--> R[리눅스 서버의 Redroid<br/>카카오톡 + Iris]
  R <-->|WebSocket·HTTP| B[같은 서버의 봇]
```

## 비교

| 항목 | A. 하이브리드 | B. 전부 서버 |
|---|---|---|
| 필요한 장비 | Mac mini (24시간) + 서버 | 리눅스 서버 하나 |
| 서버 요구사항 | 없음 | root, binder 커널 모듈, privileged 컨테이너 |
| 정지 위험 | 낮음 (실물 맥, 공식 앱) | 더 높음 (에뮬레이터 환경이 탐지 대상) |
| 참고 사례 | — | GPTers: VirtualBox+Ubuntu+ReDroid에서 Iris 동작(메모리 약 1GB), 24시간 운영은 결국 실물 폰으로 바꿈 |

## 결정
- 사용자가 B(Redroid + Iris)를 골랐어요. 먼저 연구실 공용 서버에 올릴 수 있는지 점검했어요(06).

## 근거
- [GPTers 운영환경 구축기](https://www.gpters.org/nocode/post/11th-street-seller-authentication-ZxGUIhHkOQIgzIz)
- [redroid 문서](https://github.com/remote-android/redroid-doc)
