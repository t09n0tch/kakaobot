# 카카오톡 단톡방 봇 개발일지

남는 휴대폰 회선으로 카카오톡 부계정을 만들고, 그 계정이 일반 단톡방에서 사람들과 대화하는 봇을 만드는 기록이에요.

## 현재 상태 (2026-11-25)
- **동작 중:** GCP VM(서울) → Redroid → 카카오톡 26.10.1 + Iris(26.x 대응 패치본) → bot.py → GPT(gpt-6.1-terra). 1대1 채팅방에서 확인
- **기능:** `! <질문>`(최근 대화 맥락 포함), 방별 역할(witty / translator), 주인 전용 `!설정`
- **남은 일:** 단톡방 실전 테스트, 장시간 안정성, 무료 체험 종료 전 이전 계획
- **한눈에 보기:** `notion_개발일지.md` (Notion 가져오기용 정리본)

## 최종 구조

```mermaid
flowchart LR
  U[단톡방 사람들] <-->|카카오톡| K
  subgraph VM[GCP VM · 서울 · Ubuntu 24.04]
    subgraph R[Docker: Redroid Android 14]
      K[카카오톡 앱<br/>부계정] --> DB[(카카오톡 DB)]
      DB --> I[Iris :3000]
    end
    I <-->|WebSocket·HTTP| B[bot.py<br/>irispy-client]
  end
  L[로컬 PC<br/>scrcpy · 대시보드] -.->|SSH 터널| R
```

## 주제별 기록
1. 요구사항과 공식 기능의 한계
2. 자동화 방식 비교 (Iris · 메신저봇R · LOCO)
3. LOCO 현황 점검: 2026년에 막힘
4. Mac mini 대안: openkakao-cli
5. 배치 구조: 하이브리드 vs 전부 서버
6. 연구실 공용 서버 점검: 불가 판정
7. 클라우드 선택: GCP 무료 체험
8. GCP 커널의 binder 지원 확인
9. Iris 동작 구조 분석
10. 설치 스크립트와 서비스 설계
11. 봇 뼈대와 가짜 Iris 테스트
12. 남은 일과 위험

코드 위치: `~/Projects/kakaobot` (git `main`, 설치 안내는 `README.md`)
