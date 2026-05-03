#!/bin/bash
# ============================================================================
#  config.sh (설정 파일)
#
#  이 파일의 사용법:
#    1. 이 파일을 복사하여 「config.sh」 라는 이름으로 만든다
#       cp config.example.sh config.sh
#    2. OBSIDIAN_DIR 을 자신의 환경에 맞게 변경한다
#    3. config.sh 는 .gitignore 로 제외되므로 GitHub 에 공개되지 않는다
# ============================================================================


# ----------------------------------------------------------------------------
#  필수 설정
# ----------------------------------------------------------------------------

# Obsidian Vault 의 루트 폴더 경로
OBSIDIAN_DIR="/Users/사용자명/path/to/your/obsidian/vault"

# 저장 폴더는 prompt.md 에서 지정한다 (config.sh 에는 불필요)


# ----------------------------------------------------------------------------
#  아래는 옵션 (변경하고 싶은 경우에만 수정)
#  지정하지 않으면 스크립트가 기본값을 사용한다
# ----------------------------------------------------------------------------

# Clippings 폴더 경로 (기본값: $OBSIDIAN_DIR/Clippings)
# CLIPPINGS_DIR="$OBSIDIAN_DIR/Clippings"

# Claude CLI 경로 (기본값: 자동 검출)
# CLAUDE_PATH="/Users/사용자명/.local/bin/claude"

# 로그 파일 경로 (기본값: ~/Library/Logs/obsidian-clippings.log)
# LOGFILE="$HOME/Library/Logs/obsidian-clippings.log"

# Claude 모델 (기본값: sonnet)
# 선택지: haiku, sonnet, opus
# CLAUDE_MODEL="sonnet"

