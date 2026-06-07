# explored.md — 탐색된 접근법 로그

append-only: 항목 추가만 허용. 기존 항목 삭제·수정 금지.

각 항목 형식:
```
## [접근법 이름]
- 핵심 아이디어: ...
- 방향 결정 방식: ...
- 속도/중력 모델: ...
- 상태별 변화: ...
- 강점: ...
- 약점: ...
- graphify 반영: [예/아니오]
```

---

## 1. 물리 기반 포물선 + 가변 중력 모델 (Physics / Time-to-Apex)
- 핵심 아이디어: 점프를 디자이너 친화 파라미터(jumpHeight h, timeToApex T)로 정의하고 거기서 중력·초기속도를 역산한다. 반중력장 적분(semi-implicit Euler)으로 실시간 시뮬레이션.
- 방향 결정 방식: 수직 임펄스만 점프가 결정. 수평은 별도 입력 채널(독립). Y-down 좌표계면 부호만 반전.
- 속도/중력 모델 (확정 수식):
  - `v0 = 2h / T`,  `g = 2h / T²`  (apex에서 v=0 조건에서 유도)
  - Y-down 구현: `jumpVelocity = -2h/T`, `gravity = +2h/T²`
  - 비대칭 중력(상승<하강): `g_up = 2h/T_up²`, `g_down = 2h/T_down²`, `fallMultiplier = (T_up/T_down)²`
  - 반암시적 오일러: `vy += g*dt; vy = min(vy, maxFall); pos.y += vy*dt`
  - 이산 스텝 보정(Pteragony): `u_discrete ≈ 2h/T + h*dt/T²` (= `u + g*dt/2`)
- 상태별 변화: jump-cut(버튼 조기 해제 시 `vy *= 0.5` 또는 `vy = max(vy, -cutVel)`); 하강 시 fallMultiplier 적용; maxFall로 종단속도 클램프.
- 실측 파라미터 (출처):
  - 정준 예: h=4u, T=0.4s → g=-50, v0=20 (Sebastian Lague)
  - GDQuest: h=50px, T_up=0.4s, T_down=0.25s → g_up=625, g_down=1600 px/s² (하강 2.56×)
  - Godot 공식: jump_speed=-400, default_gravity=980 px/s² (≈ apex 81.6px / 0.408s)
  - jumpCut: 0.5 (Unity/Godot 템플릿 다수); maxFall: 600 px/s (Unity), 256 (Godot)
  - Mario(상태별 중력): regular 67.82 / high 34.79 / ledge-fall 55.88 m/s²
- 강점: 디자이너가 "높이·시간"으로 직관적 튜닝; 물리적 일관성; emergent 상호작용(경사·바람) 자연스러움.
- 약점: 이산 스텝에서 apex 미세 오차(보정 필요); jump-cut/충돌 처리를 별도 로직으로 얹어야 함; frame-rate 민감(고정 timestep 필수).
- 매핑 클러스터: [물리 기반 모델], [곡선 중력 모델]
- 출처: GDQuest kinematic_jump_formulas, error454, Godot docs, Pteragony, Box2D/Gaffer(semi-implicit Euler), SMBpedia
- graphify 반영: 예 (loop 1)

## 2. 입력 관용 / 게임필 모델 (Input-Forgiveness, Celeste)
- 핵심 아이디어: 물리 위에 "타이밍 관용 레이어"를 얹어 입력 실수를 흡수. 물리 모델과 직교(orthogonal)하게 결합.
- 방향 결정 방식: 점프 트리거를 `Input.Jump.Pressed && jumpGraceTimer > 0`로 게이트. 수평은 기존 모델 유지.
- 속도/중력 모델 (Celeste 실측, JumpSpeed=-105, Gravity=900):
  - 코요테 타임: `JumpGraceTime = 0.1s = 6f@60`. 지상=리필, 공중=감소. 점프 성공 시 0으로 리셋(재발동 방지).
  - 점프 버퍼: Celeste Classic `jbuffer = 4f = 0.0667s`. 누름=세팅, 매프레임 감소, 성공 시 클리어.
  - 가변 높이: `VarJumpTime = 0.2s = 12f`. 홀드 중 `vy = min(vy, varJumpSpeed)`; 해제 시 타이머=0.
  - apex 행타임: `HalfGravThreshold = 40`. `|vy|<40 && jumpHeld → gravity *= 0.5`. (수평 부스트 없음 — 중력만)
  - 패스트폴: `down 홀드 && vy≥160(MaxFall) → maxFall 240(FastMaxFall), accel 300`.
  - 코너 보정: `UpwardCornerCorrection = 4`. 천장 충돌 시 ±1..4px 넛지(좌 우선). 0.05s 이후면 varJump 취소.
- 상태별 변화: 천장-cut grace `CeilingVarJumpGrace = 0.05s = 3f`; 패스트폴은 입력·상태 게이트(타이머 아님).
- 강점: 픽셀/프레임 단위로 "관대하게" 느껴짐; 각 메커니즘이 독립 타이머라 튜닝 쉬움; 정수 AABB 픽셀 이동과 궁합 좋음.
- 약점: 코요테+버퍼 상호작용으로 더블 트리거 가능 → 명시적 리셋 필요; 메커니즘 누적 시 디버깅 복잡.
- 매핑 클러스터: [입력 버퍼링], [곡선 중력 모델](apex half-grav)
- 출처: Celeste Player.cs @1b0ce45 (L23-61, 1660-1673, 2952-2957, 2585-2615), Classic.cs(L223-243), Maddy Thorson "Celeste and Forgiveness", GDC "Building a Better Jump"
- graphify 반영: 예 (loop 1)

## 3. 유한 상태 기계(FSM) 상태별 모델 (Celeste / Celeste64 / Hollow Knight)
- 핵심 아이디어: 캐릭터 상태(Grounded/Airborne/WallSlide/Climbing/Dashing)마다 점프 파라미터·트리거를 분기. 전이 순서가 게임필을 결정.
- 방향 결정 방식: 상태별 점프 벡터. 지상=수직+수평부스트; 벽=벽노멀 방향 강제 킥오프+락아웃; 대시=운동량 캐리.
- 속도/중력 모델 (상태별 실측):
  - Celeste 지상: `Speed.Y=JumpSpeed(-105)`, `Speed.X += JumpHBoost(40)*moveX`, `varJumpTimer=0.2`
  - Celeste 벽점프: `WallJumpHSpeed=130*dir`, `JumpSpeed`, `WallJumpForceTime=0.16s`(입력 락아웃)
  - Celeste 벽슬라이드: `max = Lerp(MaxFall 160, WallSlideStartMax 20, t/WallSlideTime 1.2)`
  - Celeste64 대시점프: `DashJumpSpeed=40`, `DashJumpHoldTime=0.3`, `DashJumpXYBoost=16`, 대시쿨 0.1s
  - 더블점프(FPSSample 패턴): `jumpCount++` 공중, 착지 시 0 리셋, cap=2
- 상태별 변화 (전이표):
  - Grounded/Run --(jump+coyote)--> Rise --(timer만료/해제)--> Fall
  - Airborne+wallContact --(jump)--> WallJump (락아웃 후 Airborne)
  - Airborne+wallHold --> WallSlide; Dashing --(jump,window)--> DashJump
  - Airborne/Climbing --(jumpCount<max)--> DoubleJump; *--(floor)--> Grounded(타이머·카운터 리셋)
- 강점: 상태별 타이머로 명확한 튜닝; 복잡한 이동(벽/대시/더블) 자연 표현; 확장 용이.
- 약점: 전이 순서 의존성(Celeste64는 dash→jump→wallJump→gravity 순); state-leak 버그; 카운터 리셋 누락 시 더블점프 손실/중복; 벽점프 스팸(락아웃 필수).
- 매핑 클러스터: [상태 기계 모델]
- 출처: Celeste Player.cs(L1731-1781 wallJump, L2932-2957 wallSlide), Celeste64 Player.cs(L725-814, L1152-1183, L1431-1621), FPSSample Ability_Movement.cs(L106-147), Hollow Knight FSMView/InputsRecheck(PlayMaker FSM, edge-trigger 경고)
- graphify 반영: 예 (loop 1)

## 4. 벡터 분해 + 운동량/관성 모델 (Celeste 독립채널 vs Classic Sonic 결합)
- 핵심 아이디어: 두 스펙트럼. (A) X/Y 완전 독립 제어(Celeste/TowerFall). (B) 관성(inertia)을 지면각에 투영해 X/Y로 분해(Sonic).
- 방향 결정 방식:
  - (A): 점프=수직 임펄스 독립, 수평 속도는 보존+부스트.
  - (B): 점프 임펄스를 지면각 90° 회전해 X/Y 분해; 지면 이동은 `X/Y = inertia * cos/sin(angle)`.
- 속도/중력 모델 (실측):
  - Celeste(A): `MaxRun=90, RunAccel=1000, RunReduce=400, AirMult=0.65`. 단일식 `Speed.X = Approach(Speed.X, moveX*max, rate*mult)`, mult=지상1.0/공중0.65. 점프 시 `Speed.X += 40*moveX`(보존+부스트).
  - Sonic(B): `topSpeed=6px/f($600), accel=12spx($C), decel=128spx($80)`, 공중 accel=24spx(2× 지상), jumpForce=6.5px/f($680, 수중 $380).
  - Sonic 공기저항: `obVelY >= -$400`일 때 `obVelX -= sign(obVelX)*(|obVelX|>>5)` (프레임당 1/32 감쇠).
  - Sonic 롤링: maxSpeed 2×, accel 1/2, decel 1/4.
- 상태별 변화: Sonic 착지 시 공중 수평속도 → obInertia 변환(경사면은 부호보정); Celeste launch 회복 `Approach(Speed.X,0,RunAccel*0.2)`.
- 강점: (A) 저지연·예측가능·튜닝 단순; (B) 높은 숙련도 천장, 경사/루프 emergent, 운동량 보존으로 러닝점프 거리감.
- 약점: (A) "너무 깔끔"해 무게감 부족(추가 상태 훅 필요); (B) 엣지케이스 多(벽 클립, skid 락, slope repel), 구현·튜닝 난이도 높음.
- 매핑 클러스터: [벡터 분해 모델], [운동량 기반 모델]
- 출처: Celeste Player.cs(L23-33, L2868-2894, L1660-1673, L4058-4073), Sonic1 disasm 01 Sonic.asm(L38-40, L494-502, L916-947, L1129-1157, L1508-1541), Sonic Retro SPG:Forces. (SMB/N++는 운동량형 디자인 예시 — 공개 정준 상수 없음)
- graphify 반영: 예 (loop 1)

## 5. 애니메이션 곡선 / 트윈(Easing) 모델 (DOTween / LeanTween)
- 핵심 아이디어: 점프 궤적을 물리 적분이 아니라 시간 기반 곡선으로 저작. y(t)를 easing/AnimationCurve로 직접 정의. 모바일/하이퍼캐주얼·연출형에 흔함.
- 방향 결정 방식: 수직=곡선, 수평=선형 lerp(또는 별도 곡선). 입력 방향은 점프 시작 시점 1회 결정(궤적 고정).
- 속도/중력 모델 (확정 수식):
  - 정규화: `u = clamp01((t - t0)/jumpDuration)`
  - 수직: `y(t) = y0 + jumpHeight * C(u)`; 수평: `x(t) = x0 + (x1-x0)*u`
  - 단일 대칭 포물선: `C(u) = 4u(1-u)` (u=0.5에서 peak 1)
  - Easing: `easeInQuad=u²`, `easeOutQuad=2u-u²`, `easeOutCubic=3u-3u²+u³`, `smoothstep=3u²-2u³`
  - 곡선→속도 복원: `vy(t) = jumpHeight * C'(u) / jumpDuration`
- 상태별 변화: 중단 처리가 핵심. 충돌/jump-cut 시 ① 트윈 kill 후 물리 인계(`vy=max(0,vy)` 천장 / `min(0,vy)` 착지) 또는 ② 충돌점에서 잔여시간 새 곡선 재시드. 비단조 곡선은 역함수 없음 → y 아닌 t/u 저장.
- 실측 패턴: DOTween `DOJump`=X/Z 선형 + Y는 OutQuad+Yoyo Sequence; LeanTween `setEase(AnimationCurve)`는 매틱 곡선 평가.
- 강점: 궤적 형태 완전 디자이너 제어; 결정론적; elapsed-time 구동 시 frame-rate 독립; 튜닝 즉각.
- 약점: 공중 중단/충돌 처리 취약; emergent 운동량/물리감 부족; 가변 높이가 어색(곡선 재계산 필요).
- 매핑 클러스터: [애니메이션 곡선 기반]
- 출처: DOTween ShortcutExtensions.cs(L868-896)/EaseManager.cs(L90-103), LeanTween LTDescr.cs(L1393-1400,L1689-1701), easings.net easingsFunctions.ts(L33-51), Unity AnimationClip.bindings. (주의: Celeste는 곡선-트윈 아님 — 정수 픽셀 kinematic 모델)
- graphify 반영: 예 (loop 1)
