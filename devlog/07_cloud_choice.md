# 07. 클라우드 선택: GCP 무료 체험

**요약:** 장기 무료는 Oracle Always Free뿐인데 조건이 까다로워요. 우선 동작 검증용으로 GCP $300 크레딧(90일)으로 서울 리전에 띄우기로 했어요.

## 서버 고를 때 조건
- KVM이나 실물 기계여야 해요. OpenVZ·LXC 같은 컨테이너형 VPS는 커널 모듈을 못 올려요.
- 커널에 binder가 있어야 해요 (`grep BINDER /boot/config-$(uname -r)`).
- 한국 IP가 있으면 카카오 쪽에서 덜 이상하게 보일 거라고 판단했어요 (추정).

## 1) 완전 무료: Oracle Always Free (공식 문서 기준)
- ARM(A1) 2 OCPU · 12GB까지 무료. 예전 글의 4 OCPU · 24GB는 지금 기준이 아니에요.
- 홈 리전에서만 생성 가능. 문서에 춘천은 A1 관련 예외로 적혀 있어요.
- 무료 자리가 자주 부족해요 ("out of host capacity").
- **회수 규칙:** 7일 동안 CPU(95퍼센타일)·네트워크·메모리(A1) 사용률이 모두 20% 미만이면 회수될 수 있어요.

## 2) 체험 크레딧

| 서비스 | 크레딧 | 기간 | 한국 리전 |
|---|---|---|---|
| **Google Cloud** | $300 | 90일 | 서울 |
| AWS | $100 (+최대 $100) | 6개월 | 서울 |
| Azure | $200 | 30일 | 한국 중부 |
| 네이버 클라우드 | 최대 30만 원 (공식 페이지끼리 금액이 엇갈림) | 확인 필요 | 국내 |

## 3) 유료 최저가 (4GB 이상, vpsfit 2026-11-12 기준)

| 플랜 | 사양 | 월 요금 | 비고 |
|---|---|---|---|
| Contabo Cloud VPS 4 | 4 vCPU · 8GB | €4.40 | 24개월 약정 |
| Hostinger KVM 1 | 1 vCPU · 4GB | $6.49 → 갱신 $11.99 | KVM 명시 |
| Hetzner CX23 / CAX11 | 2 vCPU · 4GB | €5.99 / €6.49 | 둘 다 품절 |
| Vultr / DigitalOcean 4GB | 2 vCPU · 4GB | $20 / $24 | |

## 결정
- **GCP 무료 체험, 서울(`asia-northeast3-a`), e2-medium(2 vCPU · 4GB), Ubuntu 24.04**
- 잘 되면 Oracle Always Free(ARM)나 저가 유료로 옮길 수 있어요. 옮길 때는 `~/redroid-data`를 백업해요.

## 근거
- [Oracle Always Free 공식 문서](https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm)
- [vpsfit 4GB 가격표](https://vpsfit.com/vps/4gb/) · [Hetzner Cloud](https://www.hetzner.com/cloud)
- [호스팅 무료 티어 비교](https://flaviocopes.com/hosting-free-tiers/) · [Cloud Free Tiers Compared](https://devshot.co/blog/cloud-free-tiers-compared)
- [네이버 클라우드 프로모션](https://micro.ncloud.com/promotion/)
