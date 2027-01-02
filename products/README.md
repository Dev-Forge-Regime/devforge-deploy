# FlowMat·영업 관리(CRM)·현장 작업(MES)을 한 주소로

복사해서 고쳐 쓰는 예시다. 이 파일을 병합해도 아무것도 배포되지 않는다. 한 제품만 둘 때는 그 제품 저장소의 `deploy/` 예시를 쓴다.

| 주소 | 가는 곳 |
|---|---|
| `/`, `/api` | FlowMat |
| `/crm/`, `/api/crm-*`, `/api/opportunities` | 영업 관리 |
| `/mes/`, `/mes-api` | 현장 작업 |

로그인은 FlowMat 계정 하나로 셋이 함께 쓴다. 같은 주소여야 로그인 쿠키를 나눠 쓸 수 있다. 셋 중 한 곳에서 로그아웃하면 모두 로그아웃된다.

## 시험해 보기

Docker와 Node가 필요하다. 두 제품 저장소에서 이미지를 만든 뒤 실행한다. 가짜 FlowMat과 빈 DB를 쓰고, 띄운 것은 끝날 때 모두 지운다.

```bash
docker build -t flowmat-crm:local <flowmat-crm 폴더>
docker build -t flowmat-mes:local <flowmat-mes 폴더>
products/try.sh
```

로그인 공유, 두 화면과 두 API, 하나씩 멈췄다 켰을 때 나머지가 계속되는지 확인한다.

## 띄우기

1. `env.example`을 `.env`로 복사해 채운다. `.env`는 커밋하지 않는다. `FLOWMAT_ORIGIN`에는 컨테이너에서 닿는 FlowMat 주소를 적는다.
2. `docker compose -f products/compose.example.yaml --env-file products/.env up -d --wait`

> [!CAUTION]
> FlowMat 안의 영업 관리도 `/api/crm-*`와 `/api/opportunities`를 쓴다. 그래서 이 경로를 넣는 순간 FlowMat의 영업 관리 화면도 새 CRM의 DB를 본다. 이미 쓰던 기록은 FlowMat DB에 그대로 있지만 화면에는 보이지 않고, 새로 쓴 것은 새 DB에만 쌓인다. 쓰던 기록이 있으면 먼저 [이전 절차](https://github.com/Dev-Forge-Regime/flowmat-crm/blob/main/docs/migration.md)를 밟는다. MES의 경로는 FlowMat과 겹치지 않는다.

FlowMat은 이 파일에 들어 있지 않다. 이미 Caddy로 FlowMat을 열어 두었다면 `proxy`를 빼고 [`routes.caddy`](routes.caddy)만 그 사이트 블록에 넣는다.

- `import routes.caddy`는 FlowMat의 `/api`로 보내는 블록보다 **앞에** 둔다.
- 그 Caddy가 `crm`, `mes`와 같은 Docker 네트워크에 있어야 한다.

## 운영할 때 알아둘 것

- FlowMat이 멈추면 두 화면은 열리지만 로그인과 작업은 할 수 없다. FlowMat이 돌아오면 다시 쓸 수 있다.
- 백업과 복원은 각 제품의 `deploy/backup.sh`, `deploy/restore.sh`를 쓴다. 서비스 이름이 같으므로 `COMPOSE`만 지정한다. 백업 파일에는 사람 이름과 근태 같은 개인정보가 들어 있다.

```bash
export COMPOSE="docker compose -f $PWD/products/compose.example.yaml --env-file $PWD/products/.env"
<flowmat-mes 폴더>/deploy/backup.sh mes.dump
```

- FlowMat이 만든 쿠키를 셋이 함께 쓰므로 같은 주소에 믿을 수 없는 다른 앱을 두지 않는다.
- 실제 주소로 열기 전에 [배포와 복구](../README.md#공유-환경과-운영-배포)를 따른다.
