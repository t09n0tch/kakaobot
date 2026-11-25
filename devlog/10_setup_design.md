# 10. 설치 스크립트와 서비스 설계

**요약:** Iris 공식 `install_redroid` 설정을 기준으로, 보안과 재부팅 후 자동 복구를 보강한 설치 스크립트와 systemd 서비스 두 개를 만들었어요.

## VM 부팅 후 흐름

```mermaid
flowchart LR
  A[VM 부팅] --> B[binder_linux 자동 로드<br/>modules-load.d]
  B --> C[docker: redroid 컨테이너<br/>restart=always]
  C --> D[iris.service<br/>안드로이드 부팅 대기 → Iris 실행]
  D --> E[kakaobot.service<br/>bot.py 실행]
```

## 파일 구성

| 경로 | 실행 위치 | 역할 |
|---|---|---|
| `vm/setup_vm.sh` | VM | 7단계 설치 (아래 표) |
| `vm/iris_run.sh` | VM (iris.service) | 부팅 대기, 남은 Iris 정리, Iris 포그라운드 실행 |
| `vm/systemd/iris.service` | VM | 죽으면 10초 뒤 재시작 |
| `vm/systemd/kakaobot.service` | VM | 봇 설정(환경변수)과 실행, 죽으면 5초 뒤 재시작 |
| `local/connect.sh` | 로컬 PC | SSH 터널(15555→5555, 13000→3000) + scrcpy |

## setup_vm.sh 7단계
1. 환경 확인: 컨테이너형 VPS면 중단
2. 패키지: `docker.io`, `adb`, `python3-venv`
3. binder: `modprobe binder_linux devices="binder,hwbinder,vndbinder"`, 실패하면 modules-extra 설치 후 재시도, 재부팅 후에도 유지
4. Redroid 컨테이너 생성 (이미 있으면 건너뜀)
5. 안드로이드 부팅 대기 (최대 5분, `sys.boot_completed`)
6. Iris v0.34 내려받기, MD5 확인, `/data/local/tmp`로 push
7. 봇 venv, systemd 등록 (자동 시작만 켜고, 실제 시작은 카톡 로그인 뒤)

## 공식 설정과 다르게 한 부분

| 항목 | 공식 `install_redroid` | 우리 스크립트 | 이유 |
|---|---|---|---|
| 포트 공개 | `5555`, `3000`을 모든 인터페이스에 | `127.0.0.1`에만 | Iris·adb에 인증이 없음 |
| binder 자동 로드 | 직접 만든 systemd 서비스 | `modules-load.d` + `modprobe.d` | 표준 방식 |
| Iris 실행 | `adb shell ... &` (백그라운드) | systemd에서 포그라운드 + 자동 재시작 | 죽었을 때 살리기 위해 |
| 중복 실행 | 없음 | 시작 전 `pkill -f 'party[.]qwer[.]iris[.]Main'` | 두 개 뜨면 3000 포트 충돌. `[.]`는 pkill이 자기를 부른 셸을 잡지 않게 하려는 것 |
| 재실행 | — | 이미 된 단계는 건너뜀 | 여러 번 돌려도 안전 |

## 검증
- 세 스크립트 모두 `bash -n` 문법 검사 통과
- 실제 VM에서는 아직 돌려 보지 않았어요.
