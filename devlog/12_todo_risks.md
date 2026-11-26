# 12. 남은 일과 위험

**요약:** 코드 준비는 끝났고, 이제 실제 GCP VM에서 돌려 볼 차례예요. 가장 큰 미지수는 Redroid에서 카카오톡 로그인이 잘 되는지예요.

## 다음 할 일

```mermaid
flowchart LR
  A[GCP 가입<br/>$300 크레딧] --> B[VM 생성<br/>서울 e2-medium]
  B --> C[setup_vm.sh 실행]
  C --> D[카카오톡 APK 설치<br/>부계정 로그인]
  D --> E[단톡방 초대<br/>!핑 테스트]
  E --> F[LLM 연결<br/>generate_reply]
```

- [x] GCP 가입, 프로젝트 만들기, Compute API 켜기 (2026-11-25, `project-342ecfb0-a954-47a5-af9`)
- [x] VM 생성 (`README.md` 2단계 명령) — `kakaobot`, asia-northeast3-a, e2-medium
- [x] `setup_vm.sh` 실행, 결과 기록 — 한 번에 통과. 커널 7.0.0-1017-gcp에서 binder_linux 기본 로드, Android 14 부팅, Iris v0.34 MD5 확인, 재시작 0회. ABI에 arm64-v8a·armeabi-v7a 있음(ARM 번역 포함)
- [x] 카카오톡 APK 구하기 (공식 서명 확인), 설치 — APKMirror 26.10.1(29261010) arm64. 28개 APK 모두 같은 인증서(O=kakao, OU=kakaoteam, 2010-08-22 발급, SHA-256 `2b06cc3d…d2ce`). base+arm64+ko+en+xxhdpi+xxxhdpi를 install-multiple로 설치, ndk_translation(aarch64)으로 로그인 화면까지 실행 확인 (2026-11-25)
- [x] 남는 회선 계정으로 로그인 (한 번에 신중하게) — 메인 기기로 로그인 성공 (2026-11-25)
- [x] 봇 계정을 단톡방에 초대, 테스트 — 1대1·단톡방 모두 동작 (2026-11-26). 이후 기능은 13번 참고
- [x] 실제 Iris 메시지 형식 확인 — 입장 메시지는 sender=초대한 사람·members에 들어온 사람, 답장은 type 26, 사진은 type 2/27, 멘션은 attachment.mentions[].user_id. 가짜 서버 시나리오도 맞춰 고침
- [x] 대화 기능: 어떤 LLM을 쓸지 정하고 `generate_reply()` 구현 — OpenAI `gpt-6.1-terra`. 이후 Responses API(웹 검색)·최근 대화 맥락·사진으로 확장, 번역은 `gpt-6-luna` (13번). 키·모델은 VM `/etc/kakaobot.env`(root 600)

## 발견한 문제와 해결 (2026-11-25)
- **scrcpy가 바로 죽음:** Redroid에 opus 오디오 인코더가 없음 → `local/connect.sh`에 `--no-audio` 추가.
- **Iris `SQLITE_CANTOPEN`:** 카카오톡 26.x는 DB를 `databases/<계정별 해시>/`(예: `9ca5d6030284626a/`) 아래에 둠. Iris v0.34(=main)는 `databases/` 바로 아래만 봄 → `vm/iris_run.sh`가 시작할 때마다 해시 폴더의 DB 파일(-wal·-shm 포함)을 `databases/`에 심볼릭 링크로 걸도록 함. Iris가 쓰는 파일: KakaoTalk.db, KakaoTalk2.db, multi_profile_database.db, crypto_database, crypto_user_database.
- **봇 답장이 안 감 (Iris는 "text reply sent"라고 함):** 카카오톡 26.10.1의 `NotificationActionService`가 (1) `noti_referer`를 DataStore(`files/datastore/Hardware.preferences_pb`)의 값과 비교하고, (2) `recipient_id`(받는 계정 user_id) extra가 없으면 조용히 버림. Iris v0.34는 referer를 옛 `shared_prefs/KakaoTalk.hw.perferences.xml`에서만 찾고(없으면 "Iris"), `recipient_id`를 안 보냄 → Iris 소스 2곳 패치해 직접 빌드 (`vm/iris-patch/kakaotalk-26.patch`, `Iris-patched.apk`). `setup_vm.sh`는 패치본이 있으면 그걸 넣음. 빌드: JDK 17 + Android SDK 35, `./gradlew :app:assembleDebug`. 공식 Iris가 대응하면 패치본을 지우고 원본으로 돌아갈 것.
- **사용자 이름을 못 읽음 (`사용자1603`처럼 나옴):** 26.x는 friends 테이블이 없어지고 이름이 암호화된 `crypto_user_database`로 감. Iris는 그 키 재료(`userDbPassPhraseSalt`)를 `files/datastore/Feature_DataStore.pref.preferences_pb`에서 찾는데, 26.x는 `files/datastore/<계정 해시>/Features.preferences_pb`로 옮김 → Iris `UserDbSaltStore`에 계정별 폴더 후보 추가(같은 패치 파일). 이후 `/user/name`, 메시지 API의 `sender`, 방 이름 모두 나옴.
- **직접 SSH가 갑자기 막힘:** 이 Mac(141.223.x.x)에서 VM 22번 포트·ping 모두 타임아웃, VM과 방화벽은 정상. 짧은 시간에 SSH를 많이 열어서 학교/회사 네트워크가 막은 것으로 추정(확인 안 됨). `--tunnel-through-iap`로는 접속됨 → `IAP=1 bash local/connect.sh`.
- **카카오톡이 뒤로 가면 메시지를 못 받음:** Redroid에는 구글 플레이 서비스(FCM 푸시)가 없어서, 다른 앱(브라우저 등)이 앞에 오면 카카오톡이 새 메시지를 받지 않음. 앞으로 띄우자 밀린 메시지 4개가 한꺼번에 들어옴 → `vm/kakao_keepfront.sh` + `kakao-front.service`: 1분마다 맨 앞 앱을 보고, 카카오톡이 아닌 상태가 2분 넘으면 카카오톡을 앞으로 띄움(꺼져 있으면 실행). `svc power stayon true`로 화면도 안 꺼지게.
- 안드로이드 언어 ko-KR, 시간대 Asia/Seoul로 설정 (`persist.sys.*`).

## 이어서 할 일 (2026-11-26)
- [ ] 친구 아닌 단톡방 멤버 이름이 방을 열지 않아도 들어오는지 (새 방에서 시험). 안 되면 `kakao_ui.open_room()`으로 잠깐 열었다 닫기
- [ ] 이름 직접 알려 주기(`! 내 이름은 …`)와 맥락으로 이름 추측(보조) 넣을지 결정
- [ ] GitHub 비공개 저장소 백업
- [ ] OpenAI 월 사용 한도 설정, 웹 검색 단가 확인

## 아직 확인 못 한 것
- ~~GCP 7.0 커널 + Redroid 14 조합이 문제없이 도는지~~ → 설치·부팅 확인 (2026-11-25). 장시간 안정성은 아직
- ~~Redroid의 ARM 번역 레이어로 카카오톡이 잘 도는지~~ → 로그인 화면까지 실행 확인 (2026-11-25). 로그인 후 동작은 아직
- 기기 정보가 갤럭시 탭이라 카카오톡이 태블릿(서브기기) 로그인으로 처리하는지 (추정)
- e2-medium(공유 코어)으로 충분히 빠른지

## 위험

| 위험 | 대응 |
|---|---|
| 카카오가 비공식 자동화·에뮬레이터를 탐지해 계정 정지 | 부계정만 사용, 본계정 금지 |
| 로그인 반복으로 서브기기 로그인 차단 (openkakao 경고) | 로그인은 한 번에 신중하게, 실패해도 연달아 재시도하지 않기 |
| Iris API에 인증 없음 | 포트를 127.0.0.1에만 열고, 접속은 SSH 터널로만 |
| 무료 체험 종료(90일 또는 $300 소진) 시 VM 삭제 | 종료 전에 `~/redroid-data` 백업, 옮길 곳(Oracle·유료) 미리 결정 |
| 카카오톡·Iris 업데이트로 동작이 깨짐 | Iris 버전 고정(v0.34), 업데이트는 확인 후 |
