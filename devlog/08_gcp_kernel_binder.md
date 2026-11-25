# 08. GCP 커널의 binder 지원 확인

**요약:** GCP용 Ubuntu 24.04 커널 패키지를 직접 받아서 열어 봤어요. 현재 기본인 7.0 커널과 예전 6.8 커널 모두 binder를 모듈로 지원해요. 다만 모듈이 들어 있는 패키지가 달라요.

## 확인 방법
1. Ubuntu 저장소(`noble-updates`)의 패키지 목록에서 GCP 커널 패키지를 찾았어요.
2. `linux-modules-*-gcp` 패키지를 내려받아 압축만 풀어서(실행 없음) 커널 설정과 모듈 파일을 확인했어요.

## 결과

| 커널 | binder 설정 | `binder_linux.ko` 위치 |
|---|---|---|
| **7.0.0-1018-gcp** (현재 `linux-image-gcp` 기본) | `BINDER_IPC=m`, `BINDERFS=m` | 기본 `linux-modules` 패키지 |
| 6.8.0-1074-gcp | `BINDER_IPC=m`, `BINDERFS=m` | `linux-modules-extra` 패키지 (따로 설치 필요) |

그래서 설치 스크립트는 `modprobe`가 실패하면 `linux-modules-extra-$(uname -r)`을 설치하고 다시 시도하게 했어요.

## binderfs 관련 걱정 정리
- Redroid 이슈 #859는 "binderfs를 쓰는 최신 커널에서 Redroid가 안 뜬다"는 내용이에요.
- 읽어 보니 binderfs를 내장(`=y`)한 라즈베리파이 커스텀 커널에서 binderfs 디렉터리를 `/dev/binder`로 직접 매핑한 경우였어요. 메인테이너 답은 "최신 redroid 이미지를 쓰라"였어요.
- Ubuntu처럼 `binder_linux`를 모듈로 올리는 일반적인 방식과는 상황이 달라요.

## 아직 모르는 것
- 7.0 커널과 Redroid 14의 조합은 직접 돌려 보지 못했어요. 문제가 생기면 6.8 계열(`linux-image-gcp-6.8`)로 고정하는 방법이 있어요.

## 근거
- [Ubuntu noble-updates 저장소](http://archive.ubuntu.com/ubuntu/dists/noble-updates/)
- [Redroid 이슈 #859](https://github.com/remote-android/redroid-doc/issues/859)
