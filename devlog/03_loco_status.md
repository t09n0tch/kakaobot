# 03. LOCO 현황 점검: 2026년에 막힘

**요약:** LOCO로 Mac mini에서 돌리려고 했는데, 쓸 수 있는 LOCO 라이브러리가 하나도 남아 있지 않았어요. 최신 카카오톡에서 로그인 경로가 막혔기 때문이에요.

## 라이브러리 상태 (2026-11 확인)

| 프로젝트 | 상태 | 확인 방법 |
|---|---|---|
| node-kakao (storycraft) | 유지보수 중단 ("Not Maintained") | GitHub README |
| kakao-nibs (node-kakao 포크) | 2026-06-13 보관 처리, "Currently, this wrapper is not working" | GitHub 페이지 |
| KakaoForge (npm, QR 로그인) | 2026-03-27 모든 버전 unpublish | npm 레지스트리 API를 직접 조회 |
| openkakao-cli의 LOCO 기능 | 로그인 깨짐, 수정 안 됨 | CHANGELOG |

## openkakao-cli CHANGELOG로 본 막힌 과정

| 버전 (날짜) | 내용 |
|---|---|
| 1.1.0 (2026-03-30) | 계정 정지를 막으려고 LOCO 쓰기 명령을 기본으로 꺼 둠 |
| 1.2.2 (2026-05-18) | 최신 맥 카카오톡이 캐시에 응답을 안 남겨서 자격 증명 추출이 깨짐 |
| 1.3.1 (2026-06-24) | 서버가 프로토콜 버전이 너무 오래됐다며 거부 (`status=-999`) |
| 1.3.2 (2026-06-27) | 쓰던 엔드포인트가 404를 돌려줌 |
| 1.3.3 (2026-06-29) | 프로젝트 지원 중단 선언. "미등록 기기에서 로그인을 반복하다 실제 사용자의 서브기기 로그인이 차단됐다"는 경고 |
| 1.4.0 (2026-07-02) | LOCO/REST 로그인은 "still broken … remains unfixed". 접근성(AX) 방식으로 전환 |

## 결론
- LOCO를 쓰려면 최신 버전에 맞춰 프로토콜을 직접 다시 분석해야 해요. 시간이 많이 들고 정지 위험도 커서 접었어요.
- 같은 이유로 "미등록 기기에서 로그인 반복"은 피해야 한다는 교훈을 얻었어요 (12번 위험 목록에 반영).

## 근거
- [openkakao-cli CHANGELOG](https://raw.githubusercontent.com/JungHoonGhae/openkakao-cli/main/CHANGELOG.md)
- [node-kakao](https://github.com/storycraft/node-kakao) · [kakao-nibs](https://github-users.yhajoa.workers.dev/antegral/kakao-nibs)
- [OpenKakao 소개글 댓글 (GeekNews)](https://news.hada.io/topic?id=27307)
