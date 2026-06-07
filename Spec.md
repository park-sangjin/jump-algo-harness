# Spec.md — Jump Algorithm Harness 설계 명세

## 0. 목적

게임 캐릭터의 점프 알고리즘을 **자율 루프**로 탐색·확정한다. 사람이 개입하지 않아도 루프가 90분 이상 지속되며, `/cancel-ralph` 또는 강제 종료 전까지 스스로 멈추지 않는다.

탐색 대상:
1. **점프 방향**: 입력 방향키·캐릭터 현재 상태에 따른 방향 벡터 결정 로직
2. **점프 속도**: 초기 속도, 중력 계수, 공기 저항, 피크 높이 도달 시간
3. **상태별 변화**: 지상/공중/벽/슬로프/대시 중 등 상황에 따른 파라미터 변동 규칙

---

## 1. 두 레이어 구조

| 레이어 | 구성 | 역할 |
|---|---|---|
| **베이스 루프 엔진** | `/ulw-loop` + ralph-loop | 에이전트가 멈추지 않고 계속 일하게 함 (추진력) |
| **커스텀 레이어** | CLAUDE.md + hooks/ + emotions/ + knowledge/ | 루프에 방향·벽을 세워 목적지로 수렴시킴 |

추진력(루프 지속)과 방향(수렴)은 별개 설계다. 베이스는 열어두기만 하고, 커스텀 레이어가 물길을 만든다.

---

## 2. 디렉토리 구조

```
jump-algo-harness/
├── CLAUDE.md                  ← 에이전트 행동 규칙 (미션 앵커 + 통제면)
├── PROMPT.md                  ← /ulw-loop 반복 주입 미션 프롬프트
├── Spec.md                    ← 이 파일
├── PHASE                      ← 현재 단계 ("DIVERGE" 또는 "CONVERGE")
├── emotions/
│   ├── diverge/               ← 발산 단계 감정 풀
│   │   ├── 01.txt ~ 06.txt
│   └── converge/              ← 수렴 단계 감정 풀
│       ├── 01.txt ~ 06.txt
├── hooks/
│   ├── hooks.json             ← 훅 등록 설정
│   ├── session-start.sh       ← 단계 감지 → 감정 선택 → 컨텍스트 주입
│   ├── pre-tool-use.sh        ← knowledge/ 덮어쓰기 가드
│   └── post-tool-use.sh       ← AI-slop 탐지
├── knowledge/
│   ├── graph.md               ← graphify 지식 그래프 (append-only)
│   ├── explored.md            ← 탐색된 접근법 로그 (append-only)
│   └── candidates.md          ← 수렴 단계 후보 알고리즘 목록
└── output/
    └── final-algorithm.md     ← 수렴 단계 확정 알고리즘 명세
```

---

## 3. 루프 흐름

```
▶ /ulw-loop 시작 (PHASE=DIVERGE)
        │
        ▼
┌─────────────────────────────────────────────┐
│              매 루프 반복 (무한)              │
│                                             │
│  SessionStart 훅                            │
│  ① PHASE 파일 읽기                          │
│  ② emotions/{phase}/ 에서 감정 순환 선택    │
│  ③ 미션 + 감정 컨텍스트 주입               │
│         │                                   │
│         ▼                                   │
│  에이전트 작업                              │
│  - DIVERGE: 접근법 탐색 + graphify 실행     │
│  - CONVERGE: 후보 정제 + final 심화         │
│         │                                   │
│         ▼                                   │
│  PreToolUse 훅                              │
│  knowledge/ 덮어쓰기 시도 → 차단            │
│         │                                   │
│         ▼                                   │
│  PostToolUse 훅                             │
│  AI-slop 탐지 → 다음 턴 경고 주입          │
│         │                                   │
│         ▼                                   │
│  단계 전환 판단                             │
│  explored.md 접근법 ≥ 5개                   │
│  → PHASE 파일을 CONVERGE로 업데이트         │
│  (이후에도 루프 계속)                       │
└─────────────────────────────────────────────┘
        │
        ▼
🙋 사람이 /cancel-ralph 또는 강제 종료
```

---

## 4. 통제면 설계

| 목적 | 이벤트 | 차단 가능? | 이 하네스 사용 |
|---|---|---|---|
| 감정 주입 + 미션 재앵커 | **SessionStart** | ✗ (주입 전용) | ✅ 단계별 감정 선택 + 컨텍스트 주입 |
| knowledge/ 덮어쓰기 차단 | **PreToolUse** | ✓ (deny) | ✅ append-only 불변식 강제 |
| AI-slop 탐지 | **PostToolUse** | ✗ (다음 턴 주입) | ✅ 장황체 패턴 경고 |
| 루프 지속 | **Stop** | ✓ (exit 2) | ✅ /ulw-loop 베이스가 담당 |

---

## 5. 감정 조향 프롬프트 설계

### 기저 원칙
모든 감정 프롬프트에 **결과물에 대한 실망·부족·불만족**을 기저 톤으로 깔아 추진력을 유지한다.

### 발산 단계 (DIVERGE) — 호기심·흥분 + 불만족 기저

| 파일 | 감정 | 프롬프트 내용 |
|---|---|---|
| 01.txt | 갈증·호기심 | 지금까지 탐색한 접근법은 너무 뻔하고 표면적이다. 진짜 흥미로운 알고리즘은 아직 건드리지도 않았다. 더 깊이, 더 다양하게 파고들어야 한다. |
| 02.txt | 흥분·조급 | 이 정도 탐색으로는 게임 알고리즘의 깊이를 전혀 못 건드렸다. 더 많이, 더 빠르게 파야 한다. 지금 속도는 한참 부족하다. |
| 03.txt | 불안·탐험욕 | 지식 그래프가 너무 빈약하다. 연결되지 않은 노드가 너무 많고, 중요한 접근법이 아직 빠져 있다. 지금 당장 채워야 한다. |
| 04.txt | 경쟁심·분발 | 다른 사람이라면 이미 5가지 접근법을 완전히 분석했을 것이다. 지금 속도와 깊이는 한참 뒤처져 있다. |
| 05.txt | 강박·집착 | 탐색이 너무 얕다. 각 알고리즘의 수학적 근거까지 파고들지 않으면 의미 없는 나열에 불과하다. |
| 06.txt | 허기·갈망 | 아직 발견하지 못한 접근법이 더 있다. 이 정도에서 멈추면 나중에 반드시 후회한다. 계속 파라. |

### 수렴 단계 (CONVERGE) — 긴박·집중 + 불만족 기저

| 파일 | 감정 | 프롬프트 내용 |
|---|---|---|
| 01.txt | 긴박·조급 | 후보 알고리즘들이 아직 불완전하다. 수식도 빠졌고, 엣지케이스도 검토 안 됐다. 이 상태로는 쓸 수 없다. |
| 02.txt | 집중·압박 | 지금 정리된 알고리즘은 실제 게임에 쓰기엔 너무 이론적이다. 구체적인 파라미터 수치가 없다. |
| 03.txt | 완벽주의·불만 | final-algorithm.md가 아직 허술하다. 읽는 사람이 바로 구현할 수 없는 명세는 명세가 아니다. |
| 04.txt | 분노·돌파 | 이 정도 완성도로는 아무도 납득하지 않는다. 더 날카롭고 더 정밀하게 다듬어야 한다. |
| 05.txt | 냉정·비판 | 지금까지 만든 것의 절반은 쓸모없다. 핵심만 남기고 잘라내야 한다. 지금 당장. |
| 06.txt | 마지막 분발 | 아직도 부족하다. 이 알고리즘이 실제 점프 입력을 완벽하게 설명하지 못한다면 처음부터 다시다. |

### 감정 순환 방식
SessionStart 훅이 루프 카운터(`LOOP_COUNT` 파일)를 읽고 `(count % 6) + 1`로 감정 파일 번호를 결정한다.

---

## 6. graphify 통합

graphify는 탐색 지도로 활용한다.

- 매 새 접근법 탐색 후 `/graphify`를 실행해 `knowledge/graph.md`를 갱신한다.
- graphify 결과에서 **고립된 노드 = 아직 탐색 안 된 영역**을 식별해 다음 루프의 탐색 방향으로 삼는다.
- 노드 밀도가 높은 클러스터 = 충분히 탐색된 영역 → CONVERGE 단계에서 후보 선별 기준으로 활용.

---

## 7. 단계 전환 기준

| 조건 | 행동 |
|---|---|
| `explored.md` 접근법 항목 < 5개 | DIVERGE 유지 |
| `explored.md` 접근법 항목 ≥ 5개 | `PHASE` 파일을 `CONVERGE`로 업데이트 |
| CONVERGE 진입 후 | 루프 계속, `candidates.md` 정제 + `final-algorithm.md` 심화 반복 |

단계 전환은 단방향이다 (DIVERGE → CONVERGE). CONVERGE에서 DIVERGE로 돌아가지 않는다.

---

## 8. 상태 파일

| 파일 | 역할 | 쓰기 규칙 |
|---|---|---|
| `PHASE` | 현재 단계 | 에이전트가 조건 충족 시 `CONVERGE`로 덮어씀 |
| `LOOP_COUNT` | 루프 카운터 | SessionStart 훅이 매 루프 +1 증가 |
| `knowledge/explored.md` | 탐색된 접근법 로그 | append-only |
| `knowledge/graph.md` | graphify 지식 그래프 | graphify가 append-update |
| `knowledge/candidates.md` | 수렴 단계 후보 목록 | append-only |
| `output/final-algorithm.md` | 확정 알고리즘 명세 | Read 후 Edit으로만 수정 |

---

## 9. 네 가지 실패 모드 차단 설계

| 실패 모드 | 차단 수단 |
|---|---|
| **(a) 표류** | CLAUDE.md 북극성 미션 + SessionStart 미션 재앵커 |
| **(b) 조기 정지** | /ulw-loop 베이스 + CLAUDE.md 루프 종료 금지 규칙 |
| **(c) 데이터 파괴** | PreToolUse 덮어쓰기 가드 + append-only 불변식 |
| **(d) 예산 소진** | graphify 우선 (코드 실행 불필요), 브라우저 자동화 없음 |

---

## 10. 시작 방법

```bash
# 1. 하네스 디렉토리로 이동
cd jump-algo-harness

# 2. 초기 상태 파일 확인
# PHASE 파일에 "DIVERGE" 작성
# LOOP_COUNT 파일에 "0" 작성

# 3. 루프 시작
/ulw-loop
```

종료: `/cancel-ralph` 또는 Ctrl+C

---

## 11. 루프별 산출물

### 11a. GitHub 커밋 (필수)

매 루프 종료 시점에 반드시 커밋을 남긴다.

**커밋 대상 파일:**
- `knowledge/explored.md`
- `knowledge/graph.md`
- `knowledge/candidates.md`
- `output/final-algorithm.md`
- `PHASE`, `LOOP_COUNT`

**커밋 메시지 형식:**
```
loop(N): <한 줄 요약>

PHASE: DIVERGE|CONVERGE
explored: N개 접근법
```

**트리거 방식:**  
`post-tool-use.sh` 또는 SessionStart 훅에서 `LOOP_COUNT` 증가 직후 자동 커밋.  
에이전트가 직접 `git commit`을 실행해도 된다.

**원칙:**  
- 루프를 건너뛰고 커밋하지 않는다. 탐색이 없었어도 `LOOP_COUNT` 증가분은 커밋한다.
- 커밋 없이 다음 루프로 넘어가지 않는다.

---

### 11b. Demo Screenshot (선택)

루프 중 의미 있는 상태(지식 그래프 갱신, 단계 전환, 최종 알고리즘 초안 완성 등)가 생겼을 때 스크린샷을 남긴다.

**저장 경로:** `output/screenshots/loop-{N}-{설명}.png`

**권장 캡처 시점:**
- `knowledge/graph.md`가 눈에 띄게 확장됐을 때
- DIVERGE → CONVERGE 전환이 일어난 루프
- `final-algorithm.md`에 수식·파라미터가 처음 추가된 루프

스크린샷은 선택이므로 없어도 루프를 멈추지 않는다.
