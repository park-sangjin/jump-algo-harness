#!/bin/bash
# pre-tool-use.sh
# PreToolUse 훅: knowledge/ 파일 덮어쓰기 가드 (append-only 불변식)

TOOL_NAME="${TOOL_NAME:-}"
TOOL_INPUT="${TOOL_INPUT:-}"

# Write 도구가 knowledge/ 파일을 덮어쓰려는 경우 차단
if [ "$TOOL_NAME" = "Write" ]; then
  FILE_PATH=$(echo "$TOOL_INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('file_path',''))" 2>/dev/null || echo "")

  case "$FILE_PATH" in
    *knowledge/explored.md|*knowledge/graph.md|*knowledge/candidates.md)
      echo "ERROR: knowledge/ 파일은 append-only입니다. Write 대신 Edit(append) 또는 /graphify를 사용하세요." >&2
      echo "차단된 파일: $FILE_PATH" >&2
      exit 2
      ;;
  esac
fi

exit 0
