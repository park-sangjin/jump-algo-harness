# PROMPT.md — Jump Algorithm Harness

## 미션

게임 캐릭터의 점프 알고리즘을 탐색하고 확정한다.

탐색 대상:
1. **점프 방향**: 입력 방향키·캐릭터 현재 상태에 따른 방향 벡터 결정 로직
2. **점프 속도**: 초기 속도, 중력 계수, 공기 저항, 피크 높이 도달 시간
3. **상태별 변화**: 지상/공중/벽/슬로프/대시 중 등 상황에 따른 파라미터 변동 규칙

## 매 루프 수행 순서

1. `PHASE` 파일을 읽어 현재 단계를 확인한다.
2. `knowledge/explored.md`를 읽어 탐색된 접근법 목록을 확인한다.
3. `knowledge/graph.md`를 읽어 현재 지식 그래프 상태를 파악한다.

### DIVERGE 단계라면:
4. graph.md에서 **고립된 노드·미탐색 영역**을 찾아 새 접근법을 탐색한다.
5. 탐색한 접근법을 `/graphify`로 처리해 `knowledge/graph.md`를 갱신한다.
6. `knowledge/explored.md`에 새 접근법을 append한다.
7. explored.md 항목이 5개 이상이면 `PHASE` 파일을 `CONVERGE`로 업데이트한다.

### CONVERGE 단계라면:
4. `knowledge/candidates.md`를 읽어 후보 알고리즘을 확인한다.
5. `output/final-algorithm.md`를 읽어 현재 명세 상태를 파악한다.
6. 후보 중 가장 완성도 높은 접근법을 정제해 `candidates.md`에 append한다.
7. `output/final-algorithm.md`를 심화·보완한다 (수식, 파라미터, 엣지케이스 추가).
8. `/graphify`로 확정된 알고리즘 구조를 지식 그래프에 반영한다.

## 규칙

- `knowledge/` 파일의 기존 내용을 삭제하지 않는다.
- Write 또는 Edit 후 반드시 Read로 저장을 확인한다.
- 스스로 루프를 종료하지 않는다. 항상 다음 작업을 이어간다.
- graphify 없이 탐색 완료를 주장하지 않는다.
