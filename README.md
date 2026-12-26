# devforge-deploy

Dev-Forge-Regime에서 새 기술을 시험하고 제품에 적용할 때 쓰는 안내다. 이 저장소를 변경해도 환경이 생성되거나 제품이 배포되지 않는다.

| 하려는 일 | 시작하는 방법 | 마칠 때 |
|---|---|---|
| 새 기술 탐색 | 로컬 작업 폴더에서 합성 입력으로 가장 작은 예시를 실행한다. | 동작 시연이나 막힌 조건을 확인하고 임시 자원을 정리한다. |
| 기존 기술 교체 | 기준 버전과 후보를 분리하고 같은 작업을 실행한다. | 효과와 추가 비용을 비교해 채택, 보류, 중단을 정한다. |
| 사용자에게 제공 | 담당자가 승인한 대상과 버전으로 범위를 한정한다. | 실제 동작과 오류를 확인하고 이상이 있으면 확장을 멈춘다. |

## 로컬에서 두 버전 비교하기

성능을 비교하거나 새 런타임을 시험할 때만 쓴다. 기존에 더 간단한 실행 방법이 있다면 그대로 써도 된다. ADR, 원격 브랜치, 클라우드 계정이 필요 없다.

비교할 **제품 저장소**에서 Bash로 실행한다. 아래는 직전 커밋과 현재 커밋을 쓴다. 다른 비교라면 첫 두 줄의 기준을 바꾼다. 커밋하지 않은 변경은 포함되지 않는다.

```bash
baseline=HEAD^
candidate=HEAD
before=$(git rev-parse --verify "$baseline^{commit}") &&
after=$(git rev-parse --verify "$candidate^{commit}") &&
trial=$(mktemp -d) &&
printf 'Trial directory: %s\n' "$trial" &&
git worktree add --detach "$trial/before" "$before" &&
git worktree add --detach "$trial/after" "$after" &&
git -C "$trial/before" log -1 --oneline &&
git -C "$trial/after" log -1 --oneline
```

Git 작업 폴더는 파일만 분리한다. 프로세스, 환경 변수, 포트, DB, 외부 통신은 공유할 수 있다. 신뢰하는 코드만 실행하고 실제 키, 고객 자료, 운영·공유 개발 DB를 연결하지 않는다. 필요한 경우 일회용 DB와 가짜 외부 서비스를 쓴다. 설치나 시작 시 자동 마이그레이션과 외부 호출이 있는지도 확인한다.

1. 두 폴더에서 각각 제품의 기존 검사나 시연을 실행한다. 동일한 입력에서 기대한 결과가 나오는지 먼저 확인한다. 새 기능이라면 이전에 못 하던 작업을 끝까지 보여준다.
2. 최적화라면 같은 기기, 입력, 빌드 조건에서 실행 순서를 번갈아 반복한다. 초기 구동과 반복 실행을 구분하고 횟수, 단위, 중앙값과 편차를 본다. 차이가 흔들림보다 작으면 결론을 보류한다.
3. 실제 작업 전체의 시간이나 품질도 비교한다. 빌드 시간, 메모리, 의존성, 유지 부담이 얼마나 늘어나는지 함께 본다. 한 제품에서 얻은 결과를 다른 제품의 표준으로 정하지 않는다.

**공유 예시** · 가상 수치로 작성한 한 줄이다.

> 같은 도면 10회 로드에서 중앙값 820 → 810 ms, 실행 간 변동 약 40 ms. 효과가 불분명해 교체 보류. 더 큰 도면이 생기면 다시 측정.

### 정리

직접 띄운 프로세스를 멈추고 이번 실험에서 만든 임시 자원만 정리한다. 위 작업을 한 셸에서 아래 명령으로 파일을 확인한다. 실패로 폴더가 하나만 만들어졌다면 `git worktree list`에서 경로를 확인하고 해당 폴더만 다룬다.

```bash
git -C "${trial:?}/before" status --short --ignored
git -C "${trial:?}/after" status --short --ignored
```

보관할 파일이 없고 두 폴더가 모두 깨끗할 때만 실행한다. 변경이 있으면 강제로 지우지 않는다.

```bash
before_status=$(git -C "${trial:?}/before" status --porcelain --ignored) &&
after_status=$(git -C "${trial:?}/after" status --porcelain --ignored) &&
test -z "$before_status$after_status" &&
git worktree remove "$trial/before" &&
git worktree remove "$trial/after" &&
rmdir "$trial"
```

## 공유 환경과 운영 배포

로컬 실험에서 멈추면 이 절은 생략한다. PR 병합과 실제 배포는 따로 결정한다.

- **공유 환경**을 만들기 전에 대상, 담당자, 접근 범위, 비용 한도와 종료 시점을 정하고 승인을 받는다. 끝나면 실험용 자원과 접근 권한을 회수하고 과금이 남았는지 확인한다.
- **운영 반영 전** 제품의 필수 검사와 배포 승인을 확인한다. 대상 버전, 정상 동작을 확인할 사용자 작업, 중단 기준, 직전 정상 버전과 복구 방법을 기존 배포 기록에 남긴다. 스키마나 데이터가 바뀌면 이전 버전과의 호환성과 데이터 복구 가능성을 먼저 검증한다.
- **반영 후** 실제 버전, 오류, 지연, 핵심 작업을 확인한다. 중단 기준을 넘으면 확대를 멈추고 승인된 복구 절차를 따른다. 데이터 손상 가능성이 있으면 추가 쓰기를 차단할 담당자에게 즉시 알린다. 복구 뒤 같은 작업으로 정상 여부를 다시 확인한다.

[조직 기여 안내](https://github.com/Dev-Forge-Regime/.github/blob/main/CONTRIBUTING.md) · [참고한 개발 사례](https://github.com/Dev-Forge-Regime/.github#개발-방식을-정할-때-참고한-사례)
