#!/bin/bash
# post-tool-use.sh
# PostToolUse 훅: AI-slop 탐지 → 다음 턴 경고 주입

TOOL_OUTPUT="${TOOL_OUTPUT:-}"

# AI-slop 패턴 탐지
if echo "$TOOL_OUTPUT" | grep -qiE "certainly|absolutely|as an AI|I'd be happy to|of course|great question|I understand that|I hope this helps"; then
  cat <<EOF
[경고] AI-slop 패턴 감지됨.
다음 출력부터는 장황한 인사말·동의 표현 없이 바로 결과만 출력하라.
탐색 결과는 간결하고 구체적으로: 수식, 파라미터, 로직만.
EOF
fi

exit 0
