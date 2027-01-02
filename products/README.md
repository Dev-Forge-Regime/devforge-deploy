# FlowMat·영업 관리(CRM)·현장 작업(MES)·ERP를 한 주소로

복사해서 고쳐 쓰는 예시다. 이 파일을 병합해도 아무것도 배포되지 않는다. 한 제품만 둘 때는 그 제품 저장소의 `deploy/` 예시를 쓴다.

| 주소 | 가는 곳 |
|---|---|
| `/`, `/api` | FlowMat |
| `/crm/`, `/api/crm-*`, `/api/opportunities` | 영업 관리 |
| `/mes/`, `/mes-api` | 현장 작업 |
| `/erp/`, `/erp-api` | ERP |

로그인은 FlowMat 계정 하나로 넷이 함께 쓴다. 같은 주소여야 로그인 쿠키를 나눠 쓸 수 있다. 어느 한 곳에서 로그아웃하면 모두 로그아웃된다.

> [!CAUTION]
> **FlowMat 안에도 ERP가 그대로 있다.** `/erp/`를 열면 **빈 DB**에서 시작하고 FlowMat의 기록은 옮겨지지 않는다. 한쪽에서 쓴 것은 다른 쪽에 보이지 않으며, 같은 문서 번호가 양쪽에 생길 수 있다. 프로젝트마다 한쪽만 쓴다. **생산까지 쓰는 회사는 아직 이 ERP를 쓸 수 없고** FlowMat에 남아야 한다([ADR-001](https://github.com/Dev-Forge-Regime/flowmat-erp/blob/dev/docs/adr/ADR-001-standalone-service.md)). ERP의 경로(`/erp/`, `/erp-api`)는 FlowMat과 겹치지 않는다. `/api`의 일부 경로를 ERP로 보내지 말 것. FlowMat의 생산·검수·CRM이 쓰는 재고와 화면에 보이는 재고가 갈라진다.

## 시험해 보기

Docker와 Node가 필요하다. 세 제품 저장소에서 이미지를 만든 뒤 실행한다. 가짜 FlowMat과 빈 DB를 쓰고, 띄운 것은 끝날 때 모두 지운다.

```bash
docker build -t flowmat-crm:local <flowmat-crm 폴더>
docker build -t flowmat-mes:local <flowmat-mes 폴더>
docker build -t flowmat-erp:local <flowmat-erp 폴더>   # dev 브랜치
products/try.sh
```

로그인 공유, 세 화면과 세 API, 하나씩 멈췄다 켰을 때 나머지가 계속되는지 확인한다. 백업과 복원, 실제 FlowMat은 이 스크립트가 확인하지 않는다.

## 띄우기

1. `env.example`을 `.env`로 복사해 채운다. `.env`는 커밋하지 않는다. `FLOWMAT_ORIGIN`에는 컨테이너에서 닿는 FlowMat 주소를 적는다.
2. `docker compose -f products/compose.example.yaml --env-file products/.env up -d --wait`

> [!CAUTION]
> FlowMat 안의 영업 관리도 `/api/crm-*`와 `/api/opportunities`를 쓴다. 그래서 이 경로를 넣는 순간 FlowMat의 영업 관리 화면도 새 CRM의 DB를 본다. 이미 쓰던 기록은 FlowMat DB에 그대로 있지만 화면에는 보이지 않고, 새로 쓴 것은 새 DB에만 쌓인다. 쓰던 기록이 있으면 먼저 [이전 절차](https://github.com/Dev-Forge-Regime/flowmat-crm/blob/main/docs/migration.md)를 밟는다. MES와 ERP의 경로는 FlowMat과 겹치지 않는다.

FlowMat은 이 파일에 들어 있지 않다. 이미 Caddy로 FlowMat을 열어 두었다면 `proxy`를 빼고 [`routes.caddy`](routes.caddy)만 그 사이트 블록에 넣는다.

- `import routes.caddy`는 FlowMat의 `/api`로 보내는 블록보다 **앞에** 둔다.
- 그 Caddy가 `crm`, `mes`, `erp`와 같은 Docker 네트워크에 있어야 한다.

## 필요한 메모리

2027-01-02, CPU 4개·메모리 16GB 컨테이너 호스트에서 빈 DB와 가짜 FlowMat으로 `docker stats`를 쟀다. **FlowMat 자체는 빠진 값**이다.

| 컨테이너 | 시험 뒤 60초 쉰 상태 | 목록 요청 1,000회 뒤 |
|---|---:|---:|
| `crm` / `mes` / `erp` | 326 / 418 / 482 MiB | 349 / 433 / 599 MiB |
| DB 셋 | 각 36~37 MiB | 각 36~37 MiB |
| `proxy` | 12 MiB | 16 MiB |
| 합계 | 약 1.3 GiB | 약 1.5 GiB |

FlowMat 몫 말고 **2GB 이상** 남겨 둔다. 이 예시는 메모리 상한을 두지 않아서 Java가 호스트 메모리의 75%까지 힙을 늘릴 수 있다. `crm`, `mes`, `erp`에 `mem_limit: 512m`을 각각 걸고도 같은 시험을 통과했다(합계 약 1.2 GiB). 실제 자료와 동시 사용자가 있을 때는 재지 않았다.

## 운영할 때 알아둘 것

- FlowMat이 멈추면 세 화면은 열리지만 로그인과 작업은 할 수 없다. FlowMat이 돌아오면 다시 쓸 수 있다. 돌아온 직후 몇 초는 502가 날 수 있다.
- 백업과 복원은 각 제품의 `deploy/backup.sh`, `deploy/restore.sh`를 쓴다. 서비스 이름이 같으므로 `COMPOSE`만 지정한다. 백업은 켜 둔 채 만들고, 제품마다 따로 만든다. 파일에는 사람 이름과 근태, 고객·가격·계좌 은행 같은 정보가 들어 있다. 프로젝트와 계정은 FlowMat의 백업에 있으니 가까운 시점에 함께 받는다.

```bash
export COMPOSE="docker compose -f $PWD/products/compose.example.yaml --env-file $PWD/products/.env"
<flowmat-crm 폴더>/deploy/backup.sh crm.dump
<flowmat-mes 폴더>/deploy/backup.sh mes.dump
<flowmat-erp 폴더>/deploy/backup.sh erp.dump
```

- 복원은 그 제품 DB를 **모두 바꾼다.** 백업 뒤에 쓴 것은 사라지므로 DB가 응답하면 먼저 한 번 더 백업한다. 그 제품만 잠시 멈췄다 켜진다.

```bash
<flowmat-erp 폴더>/deploy/restore.sh erp.dump --replace-everything
```

  ERP는 복원 뒤 문서 번호가 다시 발급되고 빠진 입출고·결제를 맞춰야 한다. [ERP 설치 안내](https://github.com/Dev-Forge-Regime/flowmat-erp/blob/dev/docs/install.md#restore)를 먼저 읽는다.
- FlowMat이 만든 쿠키를 넷이 함께 쓰므로 같은 주소에 믿을 수 없는 다른 앱을 두지 않는다.
- 실제 주소로 열기 전에 [배포와 복구](../README.md#공유-환경과-운영-배포)를 따른다.
