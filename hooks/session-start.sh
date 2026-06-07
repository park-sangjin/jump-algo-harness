#!/bin/bash
# session-start.sh
# SessionStart 훅: 루프 카운터 증가 → 단계 감지 → 감정 선택 → 컨텍스트 주입

HARNESS_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# 루프 카운터 증가
LOOP_COUNT_FILE="$HARNESS_DIR/LOOP_COUNT"
COUNT=0
if [ -f "$LOOP_COUNT_FILE" ]; then
  COUNT=$(cat "$LOOP_COUNT_FILE" | tr -d '[:space:]')
fi
COUNT=$((COUNT + 1))
echo "$COUNT" > "$LOOP_COUNT_FILE"

# 현재 단계 읽기
PHASE_FILE="$HARNESS_DIR/PHASE"
PHASE="DIVERGE"
if [ -f "$PHASE_FILE" ]; then
  PHASE=$(cat "$PHASE_FILE" | tr -d '[:space:]')
fi

# 감정 파일 순환 선택 (0-indexed: (count-1) % 6 + 1)
EMOTION_INDEX=$(( (COUNT - 1) % 6 + 1 ))
EMOTION_NUM=$(printf "%02d" $EMOTION_INDEX)

PHASE_LOWER=$(echo "$PHASE" | tr '[:upper:]' '[:lower:]')
EMOTION_FILE="$HARNESS_DIR/emotions/$PHASE_LOWER/${EMOTION_NUM}.txt"

EMOTION_TEXT=""
if [ -f "$EMOTION_FILE" ]; then
  EMOTION_TEXT=$(cat "$EMOTION_FILE")
fi

# explored.md 접근법 개수 확인
EXPLORED_FILE="$HARNESS_DIR/knowledge/explored.md"
APPROACH_COUNT=0
if [ -f "$EXPLORED_FILE" ]; then
  APPROACH_COUNT=$(grep -c "^##" "$EXPLORED_FILE" 2>/dev/null || echo "0")
fi

# 컨텍스트 출력 (stdout → additionalContext로 주입됨)
cat <<EOF
=== JUMP ALGORITHM HARNESS — 루프 #${COUNT} ===

[북극성 미션]
게임 캐릭터의 점프 알고리즘을 탐색하고 확정한다.
- 점프 방향: 입력 방향키·캐릭터 현재 상태에 따른 방향 벡터 결정 로직
- 점프 속도: 초기 속도, 중력 계수, 공기 저항, 피크 높이 도달 시간
- 상태별 변화: 지상/공중/벽/슬로프/대시 중 등 상황에 따른 파라미터 변동 규칙

[현재 단계] ${PHASE} (루프 #${COUNT}, 탐색된 접근법: ${APPROACH_COUNT}개)

[감정 조향]
${EMOTION_TEXT}

[행동 규칙 재앵커]
1. PHASE 파일 확인 후 작업 시작
2. knowledge/ 파일은 append-only — 기존 내용 삭제 금지
3. Write/Edit 후 반드시 Read로 저장 확인
4. 새 접근법 탐색 후 반드시 /graphify 실행
5. 스스로 루프를 종료하지 않는다 — 항상 다음 작업으로 이어간다

[단계 전환 조건]
explored.md 접근법 ${APPROACH_COUNT}개 / 5개 필요
$([ "$APPROACH_COUNT" -ge 5 ] && [ "$PHASE" = "DIVERGE" ] && echo "→ 조건 충족! PHASE 파일을 CONVERGE로 업데이트하라." || echo "→ 아직 DIVERGE 유지.")
=================================================
EOF
