# final-algorithm.md — 확정 점프 알고리즘 명세

CONVERGE 단계에서 에이전트가 심화·보완하는 파일.
Read 후 Edit으로만 수정. 전체 덮어쓰기 금지.

목표: 읽는 사람이 바로 구현 가능한 수준의 명세.
필수 포함 항목: 수식, 파라미터 수치, 엣지케이스 처리.

---

## 1. 점프 방향 결정 로직

> 확정 모델: 후보 **C1 하이브리드 4-레이어** (candidates.md). 좌표계는 **Y-up**(위가 +). Y-down 엔진은 vy/g 부호만 반전.
> 점프 방향 = `(수평 성분 vx 변화) + (수직 임펄스 v0)`. 수평·수직은 기본 독립 채널이며, 상태(state)가 두 성분의 결정 규칙을 선택한다.

### 1.1 수직 성분 (모든 점프 공통)
- 점프 발동 시 `vy = v0` (v0 = §2의 역산값, 항상 +위). 기존 vy 덮어씀.
- 단, 대시점프/외력 점프는 v0를 가산(`vy += boost`)할 수 있음(§3).

### 1.2 수평 성분 — 상태별 방향 규칙
| 상태 | 수평 방향 결정 | 수식 |
|---|---|---|
| Grounded(평지) | 현재 vx 보존 + 입력 부스트 | `vx += jumpHBoost * inputX` (inputX∈{-1,0,+1}) |
| Grounded(경사) | 점프를 **지면 노멀**에 정렬(옵션) | `dir = lerp(up, groundNormal, slopeAlign)`, `v = dir * |v0|`; 기본 slopeAlign=0(수직 점프), Sonic류=1 |
| WallSlide/Climb | 벽 **바깥 방향**으로 강제 킥오프 | `vx = wallDir * wallJumpHSpeed` (wallDir = 벽 반대부호), `vy = v0`; 입력 락아웃 `wallJumpForceTime` |
| Dashing(지상,window) | 대시 방향 운동량 캐리 + 입력 | `vx += dashJumpXYBoost * inputX`, `vy = dashJumpSpeed` |
| Air(더블점프) | 평지와 동일, 카운터 차감 | `vy = v0`; `vx += jumpHBoost * inputX`; `jumpCount++` |

- **inputX 결정**: 디지털 = `sign(leftRight)`. 아날로그 = `clamp(axisX, -1, 1)`(수평 가속에만 반영, 점프 부스트는 sign 사용 권장).
- **wallDir**: 캐릭터 우측에 벽이면 `wallDir=-1`(왼쪽으로 킥), 좌측 벽이면 `+1`. `wallDir = -sign(wallNormalX)`.

### 1.3 경사면 노멀 투영 (slopeAlign > 0 일 때)
- 지면각 θ에서 노멀 `n = (-sinθ_signed, cosθ)`. Sonic식 완전정렬: `v = inertia·(cosθ, sinθ)` 회전 후 점프임펄스를 `n`에 가산.
- 2D 표준 플랫포머(Celeste류)는 `slopeAlign=0`: 경사와 무관하게 항상 수직 점프(예측가능성 우선).

### 1.4 방향 우선순위(트리거 충돌 해소) — 평가 순서 고정
`Dash-jump → Wall-jump → Ground/Coyote-jump → Double-jump`
(Celeste64 순서 준용. 순서 변경 시 게임필 변함 — 고정한다.)

## 2. 점프 속도 모델

> 코어: 물리 적분(A1) + apex 행타임(A2) + 수평 채널(A4-A). 단위: 거리 px, 시간 s, 속도 px/s, 가속 px/s². (Celeste 정준값은 60fps 기준 px/s로 환산.)

### 2.1 수직: Time-to-Apex 역산 (디자이너 입력 = 높이·시간)
디자이너가 정하는 1차 파라미터: `jumpHeight h`, `timeToApex T_up`, `timeToDescent T_down`.
```
v0     = 2*h / T_up            # 초기 상승 속도 (Y-up, +위)
g_up   = 2*h / T_up^2          # 상승 중력
g_down = 2*h / T_down^2        # 하강 중력 (T_down < T_up 이면 더 빠른 낙하)
fallMultiplier = g_down/g_up = (T_up/T_down)^2
```
- 검산 예 1 (Celeste 정준 역산): Gravity=900, JumpSpeed=105 → h = v0²/(2g) = 105²/1800 ≈ **6.13px**, T_up = v0/g = 105/900 ≈ **0.117s**.
- 검산 예 2 (디자이너 직관): h=50px, T_up=0.4s, T_down=0.25s → v0=250, g_up=625, g_down=1600 px/s² (하강 2.56×).

### 2.2 적분기 — semi-implicit(symplectic) Euler, 고정 timestep 필수
```
# dt = 고정 물리 스텝 (예: 1/60). 가변 프레임이면 누산기로 고정스텝 분할 호출.
g = (vy > 0) ? g_up : g_down          # 상승/하강 비대칭
if (|vy| < apexThreshold && jumpHeld)  # apex 행타임
    g *= apexGravMult                  # 0.5
vy -= g * dt                            # Y-up: 중력은 -방향
vy = max(vy, -maxFallEff)               # 종단속도 클램프(아래 2.5)
y  += vy * dt
```
- **이산오차 보정(옵션, 정밀 apex)**: 발사 속도 `v0' = v0 + g_up*dt/2` 로 보정하면 이산 스텝에서도 목표 h 도달(Pteragony).

### 2.3 가변 점프 높이 (jump-cut / hold)
```
on jump:   varJumpTimer = varJumpTime      # 0.2s
update:
  if varJumpTimer > 0:
      if jumpHeld:  vy = max(vy, v0)        # 상승 유지 (Y-up: 최소 v0 보장)
      else:         varJumpTimer = 0        # 조기 해제 → cut
      varJumpTimer -= dt
```
- 대안(임펄스 스케일): 해제 순간 `if vy>0: vy *= jumpCutMult(0.5)`. 둘 중 하나만 사용.
- apex 이후(`vy<=0`) 해제는 무시(끈적임 방지).

### 2.4 수평 채널 (독립, Approach 곡선)
```
mult   = grounded ? 1.0 : airMult          # 0.65
target = inputX * maxRun                    # 90
# 과속(같은 방향, |vx|>maxRun) 시 약한 감속, 그 외 가속
rate   = (sign(vx)==sign(target) && |vx|>maxRun) ? runReduce : runAccel
vx     = Approach(vx, target, rate * mult * dt)
# Approach(a,b,amount) = (a<b) ? min(a+amount,b) : max(a-amount,b)
```
- 입력 없으면 target=0 → 마찰처럼 감속(별도 friction 불필요).
- 벽점프 락아웃 중에는 수평 입력 무시(`wallJumpForceTime` 동안 vx 고정).

### 2.5 종단속도 + 패스트폴
```
maxFallEff = maxFall                         # 160
if downHeld && vy <= -maxFall:               # 이미 낙하 중 down 홀드
    maxFallEff = Approach(maxFallEff, fastMaxFall, fastMaxAccel*dt)  # →240, accel 300
```

### 2.6 외력/플랫폼 운동량 (LiftBoost)
- 이동 플랫폼 위에서 점프 시 플랫폼 속도 가산: `v += clamp(platformVel, liftMax)`. liftMax≈(250,130) px/s. 1~수프레임 유지 후 소멸.

## 3. 상태별 파라미터 변화

> 골격: FSM(A3). 각 상태가 §1 방향 규칙 + §2 파라미터셋을 선택한다. 한 번에 하나의 상태만 active.

### 3.1 상태 집합
`Grounded`, `Rising`, `Falling`, `WallSlide`, `Climbing`(옵션), `Dashing`(옵션), `DoubleJumpReady`(카운터 기반 의사상태)

### 3.2 전이표 (From → Trigger → To → 점프 시 동작)
| From | Trigger | To | 점프 발동 시 동작 |
|---|---|---|---|
| Grounded/Rising/Falling | jumpPressed & (grounded \|\| coyoteTimer>0) | Rising | `vy=v0; vx+=jumpHBoost*inputX; varJumpTimer=varJumpTime; coyote=0; buffer=0` |
| Rising | `vy<=0` 또는 varJumpTimer 만료 | Falling | — (apex 통과) |
| Falling/Rising | wallContact & 입력이 벽 방향 | WallSlide | maxFallEff를 wallSlideStartMax→maxFall로 lerp |
| WallSlide/Climbing | jumpPressed | Rising | `vx=wallDir*wallJumpHSpeed; vy=v0; inputLock=wallJumpForceTime` |
| Dashing(지상) & dashJumpWindow>0 | jumpPressed | Rising | `vy=dashJumpSpeed; vx+=dashJumpXYBoost*inputX; dashCount=max-1` |
| Falling/WallSlide & jumpCount<maxJumps | jumpPressed | Rising | `vy=v0; vx+=jumpHBoost*inputX; jumpCount++` |
| any | groundContact & vy<=0 | Grounded | `coyote=coyoteTime; jumpCount=0; varJumpTimer=0; (buffer>0 → 즉시 재점프)` |

### 3.3 상태별 파라미터셋 (확정 수치 — Celeste 정준 px/s 기준; 괄호는 역산 대안)
| 파라미터 | 값 | 적용 상태 |
|---|---|---|
| v0 (JumpSpeed) | 105 (또는 2h/T_up) | Grounded/Air jump |
| g_up / g_down | 900 / 900 (또는 비대칭 625/1600) | Rising / Falling |
| apexThreshold / apexGravMult | 40 / 0.5 | Rising·Falling (jumpHeld) |
| maxRun / runAccel / runReduce | 90 / 1000 / 400 | 수평 전역 |
| airMult | 0.65 | 비-Grounded |
| maxFall / fastMaxFall / fastMaxAccel | 160 / 240 / 300 | Falling |
| coyoteTime | 0.10s (6f) | Grounded→공중 직후 |
| jumpBufferTime | 0.067s (4f) | 착지 직전 입력 |
| varJumpTime | 0.20s (12f) | Rising |
| jumpHBoost | 40 | Grounded/Air jump |
| wallJumpHSpeed | 130 | WallSlide jump |
| wallJumpForceTime (inputLock) | 0.16s | WallSlide jump 직후 |
| wallSlideStartMax / wallSlideTime | 20 / 1.2s | WallSlide |
| dashJumpSpeed / dashJumpXYBoost / dashWindow | 40 / 16 / 0.1s | Dashing jump |
| maxJumps (더블점프) | 2 | 전역 |
| cornerCorrect | 4px | Rising 천장충돌 |
| ceilingVarJumpGrace | 0.05s (3f) | Rising 천장충돌 |

### 3.4 리셋 규칙 (상태 진입 시)
- → Grounded: `jumpCount=0`, `coyoteTimer=coyoteTime`(매프레임 리필), `varJumpTimer=0`, `dashCount=maxDash`.
- → WallSlide: `wallSlideTimer=wallSlideTime` 시작, `jumpCount` 리셋(벽=재점프 허용, 게임 선택).
- 점프 성공: `coyoteTimer=0`, `jumpBuffer=0` (더블 트리거 방지 — §4.1).

## 4. 엣지케이스 처리

### 4.1 코요테 + 버퍼 더블 트리거
- 증상: 코요테 윈도우 안에서 버퍼된 입력이 한 점프를 두 번 소모.
- 처리: 점프 성공 즉시 `coyoteTimer=0; jumpBuffer=0`. 두 타이머는 점프 1회에 함께 소진.

### 4.2 버퍼 점프와 착지 동시
- 착지 프레임에 `jumpBuffer>0`이면 같은 프레임에 즉시 재점프(`Grounded` 진입 → 버퍼 검사 → Rising). 입력 1프레임 누락 방지.

### 4.3 천장 박치기 (corner correction)
- `vy>0`(상승) 중 천장 충돌 시: x를 `±1..cornerCorrect(4)px` 넛지(좌 우선, 막히면 우)하여 통과 시도.
- 넛지 실패 & 점프 후 `> ceilingVarJumpGrace(0.05s)` 경과 → `varJumpTimer=0`(상승 강제 종료, 끈적임 방지). 그 안이면 vy 유지(살짝 스침 허용).

### 4.4 벽점프 스팸 / 재흡착
- 벽점프 직후 `wallJumpForceTime(0.16s)` 동안 수평 입력 무시 → 즉시 벽 재흡착 불가.
- 같은 벽 연속 점프 높이 감소(옵션): 각 벽점프마다 `v0 *= 0.9` 누적, 착지/반대벽 시 리셋.

### 4.5 종단속도 터널링
- 고속 낙하 시 한 스텝 이동량이 타일보다 크면 충돌 누락. 처리: `maxFall`을 (타일크기/dt) 이하로 제한, 또는 swept-AABB/하위스텝(raycast) 이동. 고정 dt와 결합 필수.

### 4.6 가변 프레임레이트
- 렌더 dt로 적분하면 점프 높이가 fps마다 달라짐. 반드시 **고정 dt 누산기**: `acc += frameDt; while(acc>=fixedDt){ step(fixedDt); acc-=fixedDt }`.
- 곡선(A5) 보조 점프는 elapsed-time 기반이라 fps 독립(예외).

### 4.7 apex 이산 오차
- semi-implicit Euler는 목표 h를 미세 초과/미달. 정밀 요구 시 §2.2 발사보정 `v0' = v0 + g_up*dt/2`.

### 4.8 경사면에서의 점프
- slopeAlign=0(권장): 경사 무관 수직 점프 → 예측가능. slopeAlign>0(Sonic류): 급경사에서 점프가 옆으로 쏠려 의도치 않은 낙하 → `groundNormal`을 최대 각도로 클램프.

### 4.9 더블점프 카운터 누수
- 착지 시 `jumpCount=0` 미리셋하면 무한 점프. 코요테로 떨어진 첫 점프는 `jumpCount`를 소모하지 않도록 ground-jump와 air-jump 분기.

### 4.10 외력 점프 후 즉시 입력
- LiftBoost/대시점프 직후 수평 입력이 부스트를 상쇄하지 않도록 짧은 `inputLock` 또는 launch 회복식 `vx=Approach(vx,0,runAccel*0.2*dt)` 적용.

## 5. 구현 의사코드

> Y-up. 고정 timestep `FIXED_DT`(예: 1/60). 모든 점프 로직은 fixedUpdate에서.

### 5.1 파라미터 (디자이너 노출)
```
# 1차(직관) 입력
h, T_up, T_down            # 점프높이/상승시간/하강시간
# 역산(자동)
v0     = 2*h / T_up
g_up   = 2*h / T_up^2
g_down = 2*h / T_down^2
# 게임필
coyoteTime=0.10; jumpBufferTime=0.067; varJumpTime=0.20
apexThreshold=40; apexGravMult=0.5
# 수평
maxRun=90; runAccel=1000; runReduce=400; airMult=0.65
maxFall=160; fastMaxFall=240; fastMaxAccel=300
# 점프 부스트/벽/대시/더블
jumpHBoost=40
wallJumpHSpeed=130; wallJumpForceTime=0.16; wallSlideStartMax=20; wallSlideTime=1.2
dashJumpSpeed=40; dashJumpXYBoost=16; dashWindow=0.10
maxJumps=2; cornerCorrect=4; ceilingVarJumpGrace=0.05
```

### 5.2 상태 변수
```
vx, vy = 0, 0
state = Grounded
coyoteTimer=0; jumpBuffer=0; varJumpTimer=0; inputLock=0
jumpCount=0; timeSinceJump=0; wallSlideTimer=0
```

### 5.3 메인 루프 (고정 스텝)
```
function physicsStep(FIXED_DT, input):
    dt = FIXED_DT
    timeSinceJump += dt

    # --- 타이머 감소 ---
    if jumpBuffer  > 0: jumpBuffer  -= dt
    if inputLock   > 0: inputLock   -= dt
    if !grounded() && coyoteTimer > 0: coyoteTimer -= dt

    # --- 입력 엣지 캡처 ---
    if input.jumpPressedEdge: jumpBuffer = jumpBufferTime

    # --- 접지/상태 갱신 ---
    if grounded():
        if vy <= 0:
            state = Grounded
            coyoteTimer = coyoteTime
            jumpCount = 0
            wallSlideTimer = wallSlideTime
    else if touchingWall() && sign(input.x) == -sign(wallNormalX()):
        state = WallSlide
    else:
        state = (vy > 0) ? Rising : Falling

    # --- 점프 트리거 (우선순위 고정) ---
    if jumpBuffer > 0:
        if state == Dashing && timeSinceDash < dashWindow && groundedDash:
            doDashJump(input)
        else if state == WallSlide:
            doWallJump()
        else if grounded() || coyoteTimer > 0:
            doGroundJump(input)
        else if jumpCount < maxJumps:
            doAirJump(input)

    # --- 가변 높이 (hold/cut) ---
    if varJumpTimer > 0:
        if input.jumpHeld: vy = max(vy, v0)
        else:              varJumpTimer = 0
        varJumpTimer -= dt

    # --- 수평 적분 (락아웃 중 스킵) ---
    if inputLock <= 0:
        mult   = grounded() ? 1.0 : airMult
        target = input.x * maxRun
        rate   = (sign(vx)==sign(target) && abs(vx)>maxRun) ? runReduce : runAccel
        vx     = approach(vx, target, rate * mult * dt)

    # --- 중력 적분 (apex 행타임 + 비대칭) ---
    g = (vy > 0) ? g_up : g_down
    if abs(vy) < apexThreshold && input.jumpHeld: g *= apexGravMult
    vy -= g * dt

    # --- 종단속도 + 패스트폴 ---
    maxFallEff = maxFall
    if input.y < 0 && vy <= -maxFall:                 # down 홀드
        maxFallEff = approach(maxFall, fastMaxFall, fastMaxAccel*dt)
    vy = max(vy, -maxFallEff)

    # --- 벽슬라이드 감속 ---
    if state == WallSlide:
        wallSlideTimer -= dt
        slideCap = lerp(wallSlideStartMax, maxFall, 1 - wallSlideTimer/wallSlideTime)
        vy = max(vy, -slideCap)

    # --- 이동 + 충돌(스윕) ---
    moveX(vx * dt)                    # 벽 충돌 시 vx=0
    moveY(vy * dt, onCeiling, onFloor)
    if onCeiling && vy > 0: handleCeiling()   # 5.5
    if onFloor && vy < 0: vy = 0
    if onCeiling && vy > 0: vy = 0

# --- 점프 헬퍼 ---
function doGroundJump(input):
    vy = v0; vx += jumpHBoost * sign(input.x)
    vy += clamp(liftBoostY, -liftMax, liftMax)   # 플랫폼 운동량
    varJumpTimer = varJumpTime
    coyoteTimer = 0; jumpBuffer = 0; timeSinceJump = 0
    state = Rising

function doAirJump(input):
    vy = v0; vx += jumpHBoost * sign(input.x)
    jumpCount += 1; varJumpTimer = varJumpTime
    jumpBuffer = 0; timeSinceJump = 0; state = Rising

function doWallJump():
    wallDir = -sign(wallNormalX())
    vx = wallDir * wallJumpHSpeed; vy = v0
    inputLock = wallJumpForceTime; varJumpTimer = varJumpTime
    jumpBuffer = 0; timeSinceJump = 0; state = Rising

function doDashJump(input):
    vy = dashJumpSpeed; vx += dashJumpXYBoost * sign(input.x)
    jumpBuffer = 0; timeSinceJump = 0; state = Rising
```

### 5.4 approach 유틸
```
function approach(a, b, amount):
    return (a < b) ? min(a + amount, b) : max(a - amount, b)
```

### 5.5 천장 코너 보정
```
function handleCeiling():
    for i in 1..cornerCorrect:           # 좌 우선
        if isFree(pos + (-i, +1)): pos.x -= i; return
    for i in 1..cornerCorrect:           # 우
        if isFree(pos + (+i, +1)): pos.x += i; return
    if timeSinceJump > ceilingVarJumpGrace:
        varJumpTimer = 0                  # 상승 종료
    vy = 0
```

### 5.6 가변 프레임레이트 래퍼
```
acc = 0
function update(frameDt, input):
    acc += frameDt
    while acc >= FIXED_DT:
        physicsStep(FIXED_DT, input)
        acc -= FIXED_DT
    # 렌더 보간: renderPos = lerp(prevPos, pos, acc/FIXED_DT)
```

---

## 부록 A. 세 축 요약 (Spec 북극성 미션 대응)
- **방향**(§1): 수직 임펄스 v0 + 상태별 수평 규칙(보존+부스트 / 벽킥 / 대시캐리 / 경사노멀). 트리거 우선순위 고정.
- **속도**(§2): Time-to-Apex 역산(v0=2h/T, g=2h/T²) + 비대칭 중력 + apex 반중력 + Approach 수평 + 종단속도/패스트폴. semi-implicit Euler, 고정 dt.
- **상태별 변화**(§3): FSM(Grounded/Rising/Falling/WallSlide/Dashing) × 파라미터셋 테이블 + 리셋 규칙.

## 부록 B. 검증 체크리스트
- [ ] 같은 (h,T_up)로 fps 30/60/144에서 점프 정점 높이 동일(±1px) — 고정 dt 확인
- [ ] 코요테/버퍼 각각 0으로 두면 "빡빡한" 점프, 켜면 관대 — 토글 동작
- [ ] 벽점프 직후 0.16s 입력 무시 — 재흡착 불가
- [ ] 천장 4px 이내 모서리 통과, 초과 시 vy=0
- [ ] 더블점프 2회 후 착지 전 추가점프 불가, 착지 시 리셋
