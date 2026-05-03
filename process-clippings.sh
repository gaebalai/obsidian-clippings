#!/bin/bash
# process-clippings.sh
#
# Obsidian 의 Clippings 폴더에 추가된 신규 .md 를,
# prompt.md 의 지시에 따라 Claude AI 에 처리시킨다.
# launchd 에서 자동 실행된다 (수동 실행도 가능).

set -euo pipefail  # 에러가 발생하면 즉시 정지. 미정의 변수 참조도 에러로 처리.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"  # 이 스크립트 자신이 있는 위치 (config.sh 등의 기준 경로가 됨)


# === 설정 읽어 들이기 =========================================================

CONFIG_FILE="$SCRIPT_DIR/config.sh"
[ -f "$CONFIG_FILE" ] || {           # config.sh 가 없으면 사용법을 알려주고 종료
    echo "ERROR: config.sh 를 찾을 수 없습니다."
    echo "  cp $SCRIPT_DIR/config.example.sh $SCRIPT_DIR/config.sh"
    exit 1
}
source "$CONFIG_FILE"                # config.sh 의 내용을 읽어 들임 (변수가 정의됨)

# config.sh 에서 지정되지 않은 항목은 여기에서 보충
CLIPPINGS_DIR="${CLIPPINGS_DIR:-$OBSIDIAN_DIR/Clippings}"             # 감시 대상. 신규 기사가 들어오는 폴더
CLAUDE_PATH="${CLAUDE_PATH:-$(which claude 2>/dev/null || echo "")}"  # Claude CLI 의 실행 파일 (미지정 시 $PATH 에서 자동 검출)
CLAUDE_MODEL="${CLAUDE_MODEL:-sonnet}"                                # 사용할 Claude 의 모델명 (sonnet / opus / haiku 등)
LOGFILE="${LOGFILE:-$HOME/Library/Logs/obsidian-clippings.log}"       # 처리 로그의 출력 위치

# 이 스크립트 자신이 사용하는 고정 경로
PROMPT_FILE="$SCRIPT_DIR/prompt.md"          # Claude 에 넘길 지시문이 놓이는 곳
LAST_RUN_FILE="$SCRIPT_DIR/.last_run"        # 직전 실행 시각 기록 (이보다 새로운 파일만 처리)
LOCKFILE="/tmp/obsidian-clippings.lock"      # 중복 기동을 방지하기 위한 락 파일

# 필수 항목이 갖추어졌는지 확인. 부족하면 에러로 종료.
[ -n "${OBSIDIAN_DIR:-}" ] || { echo "ERROR: config.sh 에 OBSIDIAN_DIR 을 설정해 주세요"; exit 1; }
[ -n "$CLAUDE_PATH" ]      || { echo "ERROR: Claude CLI 를 찾을 수 없습니다 (config.sh 의 CLAUDE_PATH 또는 Claude Code CLI 의 설치를 확인)"; exit 1; }
[ -f "$PROMPT_FILE" ]      || { echo "ERROR: prompt.md 를 찾을 수 없습니다: $PROMPT_FILE"; exit 1; }


# === 공통 도구 (log·락·판정·Claude 호출) =====================================

# 로그에 1줄 추가. 호출할 때마다 일시가 앞에 붙음.
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOGFILE"
}

# -----------------------------
# 중복 기동 방지
# -----------------------------
acquire_lock_or_exit() {
    if [ -f "$LOCKFILE" ]; then
        local pid
        pid=$(cat "$LOCKFILE" 2>/dev/null)          # 락 파일에 적힌 프로세스 ID 를 읽음
        if kill -0 "$pid" 2>/dev/null; then         # 그 프로세스가 아직 살아 있다면
            log "Already running (pid=$pid), skipping"
            exit 0                                  # 아무것도 하지 않고 종료
        fi
    fi
    echo $$ > "$LOCKFILE"               # 자신의 프로세스 ID 를 락 파일에 기록 ($$ = 자신의 PID)
    trap 'rm -f "$LOCKFILE"' EXIT       # 스크립트 종료 시 반드시 락 파일을 삭제
}

# -----------------------------
# 신규 파일 판정
# -----------------------------
should_process() {
    local file="$1"
    local filename
    filename=$(basename "$file")                     # 풀 패스에서 파일명만 추출

    [[ "$filename" == .* ]]         && return 1      # .DS_Store 같은 도트 파일은 스킵
    [[ "$filename" == *".icloud" ]] && return 1      # iCloud 가 동기화 중에 만드는 임시 파일은 스킵

    if [ -f "$LAST_RUN_FILE" ] && [ ! "$file" -nt "$LAST_RUN_FILE" ]; then
        return 1  # 직전 실행보다 오래된 (또는 같은 시각의) 파일은 스킵 (-nt = newer than)
    fi

    if echo "$PROCESSED_FILES" | grep -qF "$filename"; then
        return 1  # 이번 루프에서 이미 처리한 파일은 스킵
    fi

    return 0  # 여기까지 왔다면 처리 대상
}

# -----------------------------
# Claude 로 처리하고, .md 의 증감으로 판정. 결과를 로그. 「0=성공, 1=실패」
# -----------------------------
process_with_claude() {
    # 이 함수는 「1개의 파일을 Claude 에게 읽혀서 처리한다」 는 일련의 작업을 묶은 것.
    # 인자로 받은 파일 경로를 사용해 Claude 를 기동한다.

    # 함수에 전달된 첫 번째 인자 (처리 대상 파일의 위치) 를 $file 이라는 이름으로 받음
    local file="$1"

    # 파일의 「풀 패스」 에서 파일명만 추출하는 변수를 준비
    # 예: /path/to/article.md → article.md
    local filename
    filename=$(basename "$file")

    # 지금부터 Claude 에게 이 파일을 보낸다는 것을 로그에 기록
    log "Sending to Claude: $filename"

    # 이 파일이 마지막으로 갱신된 일시를 취득하는 변수를 준비
    local file_timestamp
    # stat 명령으로 파일의 갱신 일시를 「연월일시분초」 의 숫자 14자리로 취득
    # 예: 20260503155900 (2026년 5월 3일 15시 59분 00초)
    file_timestamp=$(stat -f '%Sm' -t '%Y%m%d%H%M%S' "$file")

    # Claude 에 대한 지시문 (프롬프트) 을 조립할 변수를 준비
    local prompt
    # BASE_PROMPT·파일 경로·타임스탬프를 하나의 문자열로 만들어 prompt 에 담음
    # (printf -v prompt "..." 는 결과를 변수에 대입하는 작성법)
    printf -v prompt '%s\n\nSOURCE FILE: %s\nFILE_TIMESTAMP: %s' \
        "$BASE_PROMPT" "$file" "$file_timestamp"
    # 예: prompt 의 내용
    #   (prompt.md 의 내용)
    #
    #   SOURCE FILE: /Users/mory/obsidian/Clippings/some-article.md
    #   FILE_TIMESTAMP: 20260503155900


    # Claude 를 실행.
    if ! "$CLAUDE_PATH" -p "$prompt" --model "$CLAUDE_MODEL" --dangerously-skip-permissions > /dev/null 2>>"$LOGFILE"; then
        log "ERROR: Claude exited with error: $filename"
        return 1
    fi

    log "Processed: $filename"
    return 0
}


# -----------------------------
# 본 처리 시작
# -----------------------------

acquire_lock_or_exit                         # 중복 기동이 아닌지 확인하고 시작

BASE_PROMPT=$(cat "$PROMPT_FILE")            # prompt.md 의 내용을 통째로 변수에 담음
PROCESSED_FILES=""                           # 이번 실행에서 처리 완료한 파일명을 누적할 변수
total_found=0                                # 이번 실행에서 처리한 파일의 합계 수

# Clippings 에 대한 파일 쓰기가 안정될 때까지 잠시 대기
sleep 5
log "Checking for new clippings..."

# -----------------------------
# 파일 처리 루프
# -----------------------------
# 처리 중에 신규 파일이 추가되는 경우가 있으므로, 신규가 0이 될 때까지 스캔을 반복.
while true; do

    # 이번 루프에서 처리한 파일 수를 기록할 카운터.
    round_found=0

    # CLIPPINGS_DIR 내의 모든 .md 파일을 1건씩 확인.
    for file in "$CLIPPINGS_DIR"/*.md; do

        # 대상 파일이 존재하지 않는 경우는 스킵.
        [ -f "$file" ] || continue

        # 신규 파일 여부를 판정
        should_process "$file" || continue

        # Claude 에 파일을 넘겨 처리.
        if process_with_claude "$file"; then

            # 처리에 성공한 경우에는 카운터를 증가시키고, 처리 완료 파일 리스트에 추가.
            round_found=$((round_found + 1))

            # 처리 완료 파일 리스트에 파일명을 추가.
            printf -v PROCESSED_FILES '%s\n%s' "$PROCESSED_FILES" "$(basename "$file")"

        fi
    done

    # 이번 루프의 처리 건수를 누계에 가산.
    total_found=$((total_found + round_found))

    # 이번 루프의 스캔에서 처리 대상 파일이 0건이면, 신규 없음이 확정된 것으로 보고 루프를 빠져나감.
    [ $round_found -eq 0 ] && break

    # 1건 이상 처리한 경우에는 그동안 새 파일이 추가되어 있을
    # 가능성이 있으므로 한 바퀴 더 스캔.
    log "Rechecking for files added during processing..."
done


# -----------------------------
# 완료
# -----------------------------

if [ $total_found -eq 0 ]; then
    log "No new articles to process"
else
    touch "$LAST_RUN_FILE"                  # 완료 시각을 .last_run 에 기록 (다음번 기동 시의 판정 기준이 됨)
    log "Processed $total_found file(s)"
fi
