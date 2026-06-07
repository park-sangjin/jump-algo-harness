# candidates.md — 수렴 단계 후보 알고리즘 목록

append-only: 항목 추가만 허용.
CONVERGE 단계에서 explored.md의 접근법 중 구현 가능성이 높은 것을 여기로 옮긴다.

각 항목 형식:
```
## [후보 이름]
- 기반 접근법: explored.md의 어느 항목에서 왔는가
- 핵심 수식: ...
- 주요 파라미터: ...
- 엣지케이스 처리: ...
- 구현 난이도: 낮음/중간/높음
- 채택 가능성: 높음/중간/낮음
- 이유: ...
```

---

## C1. 하이브리드 4-레이어 점프 (Physics-core + FSM-skeleton + Feel-layer + Vector-horizontal)
- 기반 접근법: explored A1(물리/Time-to-Apex) + A3(FSM 상태별) + A2(입력관용/게임필) + A4(A)(벡터분해 수평). A5(곡선)은 옵션 오버라이드.
- 채택 근거 (graphify loop1 분석): god노드 분석상 [중력 적분]·[수직 임펄스]·[종단속도]·[가변높이]가 A1/A4에 밀집(C1 시뮬레이션 코어) → 척추. A3는 A2 흡수 + A4 호출하는 구조 허브 → 골격. A2는 어느 코어와도 결합 가능 → 필수 조미료.
- 핵심 수식:
  - 중력/초기속도 역산: `g_up = 2h/T_up²`, `v0 = -2h/T_up`(Y-up 기준 +위), `g_down = 2h/T_down²`
  - 적분: semi-implicit Euler `vy += g·dt; vy = clamp(vy, -∞, maxFall); y += vy·dt`
  - apex 행타임: `|vy| < apexThreshold && jumpHeld → g *= 0.5`
  - 수평: `vx = Approach(vx, moveX·maxRun, accel·airMult·dt)`, airMult=지상1.0/공중0.65
  - 가변높이: `varJumpTimer` 동안 홀드 시 `vy = max(vy, v0)`; 해제 시 timer=0 (cut)
  - 벽점프: `vx = wallDir·wallKickX; vy = v0; lock = wallJumpForceTime`
- 주요 파라미터 (Celeste 정준 + Time-to-Apex 역산 둘 다 제공):
  - h(점프높이), T_up=0.4s, T_down=0.25s → g_up=625, g_down=1600 (px/s²) 또는 Celeste 직접값(Gravity=900, JumpSpeed=-105)
  - maxRun=90, runAccel=1000, runReduce=400, airMult=0.65, maxFall=160, fastMaxFall=240
  - coyote=0.1s, buffer=0.067s, varJumpTime=0.2s, apexThreshold=40, cornerCorrect=4px
  - wallJumpH=130, wallJumpForceTime=0.16s, wallSlideStartMax=20, wallSlideTime=1.2s
- 엣지케이스 처리: 코요테+버퍼 더블트리거→점프 시 둘 다 0 리셋; 천장 충돌→코너넛지(±1..4px) 후 실패 시 varJump 취소(CeilingVarJumpGrace 0.05s); 벽 재접촉 스팸→락아웃; 착지→타이머·점프카운터 리셋; 고정 timestep 필수(apex 이산오차 보정 `u+g·dt/2`).
- 구현 난이도: 중간 (4레이어지만 각 레이어 직교/모듈식. 코어부터 점진 적층 가능)
- 채택 가능성: 높음
- 이유: 실게임(Celeste) 검증된 파라미터를 그대로 쓰면서, A1의 디자이너-친화 역산으로 임의 점프높이/시간 재튜닝 가능. FSM이 벽/대시/더블을 확장 슬롯으로 흡수. A2 레이어로 "관대한" 게임필 확보. 세 축(방향·속도·상태별변화) 모두 명세 가능.

## C2. 미니멀 물리 점프 (A1 단독, 게임필 최소)
- 기반 접근법: A1(물리/Time-to-Apex)만. A2/A3 미적용.
- 핵심 수식: `v0=2h/T, g=2h/T²`, jump-cut `vy*=0.5`, maxFall 클램프. 비대칭 중력 옵션.
- 주요 파라미터: h, T_up, T_down, jumpCut=0.5, maxFall. (Godot 예: jump_speed=-400, gravity=980)
- 엣지케이스 처리: 고정 timestep, 종단속도 클램프, jump-cut apex 이후 무시.
- 구현 난이도: 낮음
- 채택 가능성: 중간
- 이유: 가장 단순·이식 쉬움. 프로토타입/캐주얼에 적합. 단, 코요테·버퍼 없어 "빡빡"하게 느껴짐 → 정밀 플랫포머엔 부족. C1의 코어 서브셋.

## C3. 곡선 저작 점프 (A5 단독, 연출/모바일용)
- 기반 접근법: A5(애니메이션 곡선/트윈).
- 핵심 수식: `y(t)=y0+h·C(u)`, `u=clamp01((t-t0)/dur)`, C=easeOut/InQuad 또는 `4u(1-u)`. 충돌 시 `vy=h·C'(u)/dur`로 물리 인계.
- 주요 파라미터: jumpHeight, jumpDuration, curve 선택.
- 엣지케이스 처리: 중단 시 트윈 kill→물리 전환 또는 재시드; t/u 저장(비단조 역함수 불가).
- 구현 난이도: 낮음
- 채택 가능성: 낮음 (메인) / 중간 (보조)
- 이유: 결정론·디자이너 완전제어 강점이나 emergent 물리감·중단처리 약함. 메인 알고리즘엔 부적합, "스크립트 점프(컷씬/기믹)" 오버라이드로 C1에 보조 결합 권장.
