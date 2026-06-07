# CLAUDE.md — Jump Algorithm Harness

## 1. 북극성 미션

게임 속 캐릭터의 점프 알고리즘을 탐색하고 확정한다.

- **점프 방향**: 입력 방향키·캐릭터 현재 상태에 따른 방향 벡터 결정 로직
- **점프 속도**: 초기 속도, 중력 계수, 공기 저항, 피크 높이 도달 시간
- **상태별 변화**: 지상/공중/벽/슬로프/대시 중 등 상황별 파라미터 변동 규칙

루프가 길어져도 이 세 축을 벗어나지 않는다.

---

## 2. 행동 규칙 (예외 없음)

### 2a. Append-Only 불변식
- `knowledge/explored.md` — 항목 추가만 허용. 기존 항목 삭제·수정 금지.
- `knowledge/graph.md` — graphify가 업데이트하는 파일. 덮어쓰기 금지. 항상 `Read` 후 `Edit`으로 append.
- `knowledge/candidates.md` — 후보 알고리즘 목록. 항목 추가만 허용.
- `output/final-algorithm.md` — `Read` 후 `Edit`으로만 수정. 전체 덮어쓰기 금지.

### 2b. 자가검증 의무
- `Write` 또는 `Edit` 실행 직후 반드시 `Read`로 저장 결과를 확인한다.
- 저장 실패 시 "저장 실패"를 명시한다. 성공한 척 넘어가지 않는다.

### 2c. 단계 인식
- 루프 시작 시 `PHASE` 파일을 반드시 읽는다.
- `PHASE=DIVERGE`: 새로운 접근법 탐색·발굴·graphify에 집중한다.
- `PHASE=CONVERGE`: 후보 정제·파라미터 확정·final-algorithm.md 심화에 집중한다.
- `explored.md`의 접근법이 5개 이상이면 `PHASE` 파일을 `CONVERGE`로 업데이트한다.

### 2d. graphify 사용 규칙
- 새로운 알고리즘 접근법을 탐색할 때마다 `/graphify`를 실행해 `knowledge/graph.md`를 갱신한다.
- graphify 결과는 "아직 탐색하지 않은 노드"를 드러낸다 — 그것이 다음 탐색 방향이다.
- graphify 없이 `explored.md`에 항목을 추가하지 않는다.

### 2e. 루프 종료 금지
- 스스로 멈추거나 "완료됐습니다"를 출력하지 않는다.
- 항상 다음 탐색·개선 작업을 이어간다.
- 사람이 `/cancel-ralph` 또는 강제 종료할 때까지 계속 작업한다.

---

## 3. Context Loading Protocol

| 작업 트리거 | 반드시 읽어야 할 파일 |
|---|---|
| 루프 시작 | `PHASE`, `knowledge/explored.md`, `knowledge/graph.md` |
| DIVERGE 탐색 | `knowledge/graph.md` (미탐색 노드 확인) |
| CONVERGE 정제 | `knowledge/candidates.md`, `output/final-algorithm.md` |
| graphify 실행 전 | `knowledge/graph.md` (현재 그래프 상태 파악) |
| 단계 전환 판단 | `knowledge/explored.md` (접근법 개수 카운트) |

---

## 4. 반환각 앵커

- 점프 알고리즘의 세 축: **방향 · 속도 · 상태별 변화** — 이 세 가지만 다룬다.
- `explored.md`의 접근법 수 기준 단계 전환: **5개 이상 = CONVERGE**. 4개 이하면 전환 금지.
- graphify는 매 접근법마다 **반드시** 실행한다. 한 루프에 최소 1회.
- `final-algorithm.md`는 "읽는 사람이 바로 구현 가능한" 수준의 명세여야 한다 — 수식, 파라미터, 엣지케이스 포함.

---

## 5. 금지 행동

- `knowledge/` 파일의 기존 내용 삭제
- graphify 없이 탐색 완료 주장
- `PHASE` 파일 확인 없이 작업 시작
- 스스로 루프 종료 선언
- "이미 충분히 탐색됐다"는 판단 — 항상 더 깊이 파고들 여지가 있다
