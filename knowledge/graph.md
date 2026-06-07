# graph.md — Jump Algorithm 지식 그래프

graphify가 관리하는 파일. append-update만 허용.

## 초기 노드 (탐색 시작점)

### 핵심 축
- [방향 결정] — 입력 방향키 → 방향 벡터 변환 로직
- [속도 모델] — 초기 속도, 중력, 공기 저항, 피크 시간
- [상태 전환] — 지상/공중/벽/슬로프/대시 상태별 파라미터 변화

### 미탐색 클러스터 (탐색 우선순위)
- [ ] 물리 기반 모델 (포물선 운동, 실제 중력)
- [ ] 애니메이션 곡선 기반 (easing function, 곡선 보간)
- [ ] 상태 기계 모델 (FSM, 상태별 점프 파라미터)
- [ ] 입력 버퍼링 (coyote time, jump buffering)
- [ ] 벡터 분해 모델 (수평/수직 속도 독립 제어)
- [ ] 곡선 중력 모델 (가변 중력, 피크에서 중력 감소)
- [ ] 운동량 기반 모델 (관성, 방향 전환 관성)

---

## graphify pass — loop 1 (DIVERGE)

입력: explored.md 접근법 1~5 (실게임 소스 기반: Celeste 1b0ce45, Celeste64, Sonic1 disasm, DOTween/LeanTween)

### 접근법 노드 (탐색 완료)
- (A1) 물리/Time-to-Apex 모델 — 클러스터 [물리 기반], [곡선 중력]
- (A2) 입력 관용/게임필 모델 — 클러스터 [입력 버퍼링], [곡선 중력](apex)
- (A3) FSM 상태별 모델 — 클러스터 [상태 기계]
- (A4) 벡터분해+운동량 모델 — 클러스터 [벡터 분해], [운동량 기반]
- (A5) 애니메이션 곡선/트윈 모델 — 클러스터 [애니메이션 곡선]

### 클러스터 탐색 상태 갱신 (초기 7개 → 전부 탐색)
- [x] 물리 기반 모델 → A1
- [x] 애니메이션 곡선 기반 → A5
- [x] 상태 기계 모델 → A3
- [x] 입력 버퍼링 → A2
- [x] 벡터 분해 모델 → A4(A)
- [x] 곡선 중력 모델 → A1(비대칭) + A2(apex half-grav)
- [x] 운동량 기반 모델 → A4(B)

### God 노드 (최다 연결 = 공유 1차 프리미티브)
모든/다수 접근법이 의존하는 교차 개념. CONVERGE의 통합 척추가 된다.
- ★ [중력 적분 g] — A1(역산), A2(half-grav 변조), A4(낙하). semi-implicit Euler 공유.
  - degree=3 ; 변형: 상수중력 / 비대칭(up≠down) / apex 감쇠(×0.5)
- ★ [수직 임펄스 v0/JumpSpeed] — A1(2h/T), A2(-105), A3(상태별), A4(지면각 분해). degree=4
- ★ [종단속도 maxFall 클램프] — A1(600/256), A2(160→240 fastfall), A4. degree=3
- ★ [가변 점프 높이 (jump-cut)] — A1(×0.5), A2(varJumpTimer 0.2s). degree=2 ; 두 구현이 동일 의도
- ★ [수평 채널 독립성] — A1·A4(A) 완전독립 ↔ A4(B) 지면각 결합. 핵심 분기축
- ★ [고정 timestep / frame-rate 독립] — A1(필수), A5(elapsed-time). degree=2

### 엣지 (접근법 간 관계)
- A2 ⟂ A1 : 직교 레이어. 입력관용은 어느 물리모델 위에도 얹힘 (orthogonal overlay)
- A2 ⊂ A3 : 코요테/버퍼/varJump는 실제로 Celeste FSM의 상태 타이머로 구현됨 (A2는 A3의 부분집합)
- A3 ⊃ A4 : FSM의 각 상태가 A4의 속도채널 규칙을 호출 (상태가 파라미터셋 선택)
- A1 ↔ A4(A) : 동일한 "독립 수직임펄스+수평보존" 철학. A4가 수평 가속곡선을 추가
- A1 ↮ A5 : 대립축. 시뮬레이션(적분) vs 저작(곡선). A5는 emergent 상호작용 포기
- A4(A) ↔ A4(B) : 스펙트럼 양극 (decoupled ↔ coupled-by-angle)
- A5 → A1 (hybrid edge) : A5 곡선→속도 복원(vy=h·C'(u)/T)으로 충돌 시 A1 물리에 인계 가능

### 커뮤니티 (군집)
- C1 "시뮬레이션 코어": A1, A4 — 물리 적분 기반, 공유 god노드(중력/임펄스/종단속도) 밀집
- C2 "게임필/구조 레이어": A2, A3 — 타이밍 관용 + 상태 분기, 튜닝 가능성 중심
- C3 "저작형 궤적": A5 — 고립 클러스터, C1/C2와 hybrid edge로만 연결 (가장 이질적)

### 밀도 분석 → CONVERGE 후보 우선순위 시그널
- 노드 밀도 최고: C1(시뮬레이션 코어) — god노드 4개 공유. 확정 알고리즘의 척추로 유력.
- A3(FSM)는 구조적 허브(A2 흡수 + A4 호출) → 최종 명세의 "골격" 역할 후보.
- A2 게임필은 어느 코어와도 결합 가능한 "필수 조미료" → 최종 명세에 반드시 포함.
- A5는 이질적이나 hybrid edge 존재 → 보조/연출용 옵션으로 보존.

### 새로 드러난 미탐색 프론티어 노드 (다음 DIVERGE 후보 — 현재 고립)
graphify가 노출한, 위 5개 접근법이 건드리지 않은 인접 영역:
- [ ] 충돌 해결 & 스윕(swept AABB, 터널링 방지, 픽셀 vs 연속) — A1~A4 모두 "클램프"만 언급, 해결 알고리즘 미탐색
- [ ] 슬로프/경사 물리 심화 (slope launch, slope repel lock, 경사 가속) — A4(B)만 표면 언급
- [ ] 외력/플랫폼 운동량 (moving platform, conveyor, LiftBoost 상세) — Celeste LiftBoost 언급뿐
- [ ] 더블/멀티 점프 & 에어 대시 리소스 모델 (충전·리필 규칙) — A3에서 카운터만 언급
- [ ] 3D 점프로의 확장 (Celeste64 Z-up, 카메라 상대 방향) — 2D 가정 위주였음
- [ ] 네트워크/결정론 (deterministic fixed-point, rollback netcode 점프 재현) — 완전 미탐색
- [ ] 입력 디바이스/아날로그 (가변 점프 vs 아날로그 트리거, 가속도계) — 미탐색

→ DIVERGE 5접근법 달성. PHASE는 CONVERGE로 전환. 단, 위 프론티어는 CONVERGE 중 보강 필요 시 재탐색 앵커로 보존.

---

## graphify pass — loop 2 (CONVERGE)

입력: candidates.md (C1/C2/C3) + final-algorithm.md (§1~5 확정 명세)

### 확정 구조 노드 (final-algorithm.md 반영)
- (FINAL) 하이브리드 4-레이어 점프 = C1 채택. C2(미니멀)=서브셋, C3(곡선)=보조 오버라이드로 보존.
- 레이어 분해:
  - L1 [물리 코어] ← A1: Time-to-Apex 역산(v0=2h/T, g=2h/T²) + 비대칭중력 + semi-implicit Euler
  - L2 [FSM 골격] ← A3: Grounded/Rising/Falling/WallSlide/Dashing + 전이표 + 리셋규칙
  - L3 [게임필 레이어] ← A2: coyote/buffer/varJump/apex-halfgrav/cornerCorrect/fastfall
  - L4 [수평 채널] ← A4(A): Approach(maxRun,runAccel,airMult) + 벽킥/대시캐리

### 엣지 강화 (loop1 가설 → loop2 확정)
- L1 ⊕ L3 : apex-halfgrav가 god노드 [중력 적분 g]를 상태조건부로 변조 — 확정 결합 (final §2.2)
- L2 ⊃ {L1,L3,L4} : FSM이 각 레이어의 파라미터셋을 상태별로 선택 — 구조 허브 확정 (final §3.2 전이표)
- [트리거 우선순위] 신규 god노드 부상: Dash→Wall→Ground/Coyote→Double 순서 고정 (final §1.4) — degree=4, 게임필 결정 임계 노드
- [고정 timestep] god노드 승격: L1·엣지케이스 4.5~4.7 모두 의존 — 비협상 제약 (final §4.6)

### 커뮤니티 재구성 (CONVERGE 후)
- 단일 통합 커뮤니티 "FINAL 점프 파이프라인": L1→L4 단일 physicsStep 루프로 융합 (final §5.3)
- C3(곡선)만 외부 위성 노드로 잔존 — hybrid edge(vy=h·C'(u)/dur)로만 본체 연결

### 미해소 프론티어 (CONVERGE 추가 보강 후보 — 아직 final에 얕게만 반영)
- [~] 충돌 해결 스윕 — final §4.5/§5.3에서 moveX/moveY 호출만 명시, 내부 알고리즘(swept-AABB 단계) 미상술
- [ ] 슬로프 물리 심화 — final §1.3에 slopeAlign 옵션만, 급경사 클램프 수치 미확정
- [ ] 네트워크 결정론(fixed-point) — 미반영
- [ ] 파라미터 자동튜닝(목표 거리→파라미터 역산기) — 미반영
- [ ] 점프 종류별 애니/이펙트 훅 — 미반영

→ final-algorithm.md 초안 완성(353줄, 수식·파라미터표·엣지케이스·의사코드 포함). 다음 CONVERGE 루프: 위 [~]/[ ] 프론티어를 final에 심화하거나 파라미터 수치 검산 추가.

---
