#!/bin/bash
# ============================================================================
#  setup.sh (셋업 스크립트)
#
#  이 스크립트의 역할:
#    config.sh 의 설정값을 바탕으로 launchd 의 plist 파일을 자동 생성하고
#    macOS 에 등록한다.
#
#  하는 일:
#    1. config.sh 를 읽어 들임
#    2. plist 파일(macOS 의 자동 실행 설정)을 생성
#    3. ~/Library/LaunchAgents/ 에 배치
#    4. launchctl 로 macOS 에 등록
#
#  사용법:
#    ./setup.sh          ← 최초 셋업, 또는 설정 변경 후 재실행
#    ./setup.sh uninstall ← 등록 해제(자동 실행을 중지)
# ============================================================================

set -euo pipefail

# 이 스크립트가 존재하는 디렉터리의 절대 경로(상대 경로 실행에도 대응)
# 예: 어디에 있든 `./setup.sh` 또는 `obsidian-clippings/setup.sh` 로 실행했을 때,
#     SCRIPT_DIR 은 항상 setup.sh 가 있는 폴더(예: /Users/you/.../obsidian-clippings)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# 프로젝트 바로 아래의 설정 파일
CONFIG_FILE="$SCRIPT_DIR/config.sh"
# launchd 의 Label 용. 사용자명을 넣어 다른 사용자·다른 잡과 겹치지 않도록 함
PLIST_NAME="com.$(whoami).obsidian-clippings"
# 생성할 LaunchAgent plist 의 경로
PLIST_DEST="$HOME/Library/LaunchAgents/$PLIST_NAME.plist"


# ============================================================================
#  언인스톨(인자에 "uninstall" 을 지정한 경우)
# ============================================================================

if [ "${1:-}" = "uninstall" ]; then
    echo "Uninstalling..."

    if launchctl list | grep -q "$PLIST_NAME"; then
        launchctl unload "$PLIST_DEST" 2>/dev/null || true
        echo "  launchd 에서 등록 해제했습니다"
    fi

    if [ -f "$PLIST_DEST" ]; then
        rm "$PLIST_DEST"
        echo "  plist 파일을 삭제했습니다"
    fi

    echo "Done. 자동 실행을 중지했습니다."
    exit 0
fi


# ============================================================================
#  config.sh 의 존재 확인
# ============================================================================

if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: config.sh 를 찾을 수 없습니다."
    echo ""
    echo "  아래 명령으로 템플릿에서 복사해 주세요:"
    echo "  cp $SCRIPT_DIR/config.example.sh $SCRIPT_DIR/config.sh"
    echo ""
    echo "  복사 후, config.sh 를 자신의 환경에 맞게 편집해 주세요."
    exit 1
fi

source "$CONFIG_FILE"


# ============================================================================
#  기본값 설정 (process-clippings.sh 와 동일)
# ============================================================================

CLIPPINGS_DIR="${CLIPPINGS_DIR:-$OBSIDIAN_DIR/Clippings}"
CLAUDE_PATH="${CLAUDE_PATH:-$(which claude 2>/dev/null || echo "")}"
LOGFILE="${LOGFILE:-$HOME/Library/Logs/obsidian-clippings.log}"


# ============================================================================
#  설정값 확인
# ============================================================================

errors=0

if [ -z "${OBSIDIAN_DIR:-}" ]; then
    echo "ERROR: config.sh 에 OBSIDIAN_DIR 이 설정되어 있지 않습니다."
    errors=1
fi

if [ ! -d "$CLIPPINGS_DIR" ]; then
    echo "ERROR: Clippings 폴더를 찾을 수 없습니다: $CLIPPINGS_DIR"
    errors=1
fi

if [ -z "$CLAUDE_PATH" ]; then
    echo "ERROR: Claude CLI 를 찾을 수 없습니다."
    echo "  config.sh 에 CLAUDE_PATH 를 설정하거나, Claude Code CLI 를 설치해 주세요."
    errors=1
fi

if [ $errors -eq 1 ]; then
    echo ""
    echo "config.sh 의 설정을 확인해 주세요."
    exit 1
fi


# ============================================================================
#  기존 등록이 있다면 해제(재셋업 시를 위해)
# ============================================================================

if launchctl list 2>/dev/null | grep -q "$PLIST_NAME"; then
    echo "기존 등록을 해제하고 있습니다..."
    launchctl unload "$PLIST_DEST" 2>/dev/null || true
fi


# ============================================================================
#  로그 폴더 생성
# ============================================================================

LOG_DIR=$(dirname "$LOGFILE")
mkdir -p "$LOG_DIR"


# ============================================================================
#  래퍼 앱 생성
#  iCloud 폴더 접근에는 전체 디스크 접근(FDA)이 필요.
#  FDA 는 .app 형식이 아니면 등록할 수 없으므로, 스크립트를 실행하기만 하는
#  최소한의 앱을 생성한다.
# ============================================================================

WRAPPER_APP="$HOME/Applications/ObsidianClippings.app"
WRAPPER_BIN="$WRAPPER_APP/Contents/MacOS/applet"

echo "래퍼 앱을 생성하고 있습니다..."
mkdir -p "$HOME/Applications"
osacompile -o "$WRAPPER_APP" \
    -e "do shell script \"$SCRIPT_DIR/process-clippings.sh\"" 2>/dev/null
echo "  생성 위치: $WRAPPER_APP"


# ============================================================================
#  plist 파일 생성
#  config.sh 의 값을 바탕으로 macOS 의 자동 실행 설정 파일을 조립한다.
# ============================================================================

echo "plist 파일을 생성하고 있습니다..."

cat > "$PLIST_DEST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$PLIST_NAME</string>
    <key>ProgramArguments</key>
    <array>
        <string>$WRAPPER_BIN</string>
    </array>
    <key>WatchPaths</key>
    <array>
        <string>$CLIPPINGS_DIR</string>
    </array>
    <key>StandardOutPath</key>
    <string>$LOGFILE</string>
    <key>StandardErrorPath</key>
    <string>${LOGFILE%.log}-error.log</string>
</dict>
</plist>
EOF

echo "  생성 위치: $PLIST_DEST"


# ============================================================================
#  launchd 에 등록
# ============================================================================

echo "launchd 에 등록하고 있습니다..."
launchctl load "$PLIST_DEST"

echo ""
echo "========================================="
echo "  셋업 완료!"
echo "========================================="
echo ""
echo "  Clippings 폴더 감시 중:"
echo "    $CLIPPINGS_DIR"
echo ""
echo "  로그 확인:"
echo "    tail -f $LOGFILE"
echo ""
echo "  중지하려면:"
echo "    ./setup.sh uninstall"
echo ""
echo "  ⚠ iCloud Drive 위의 Vault 를 사용하는 경우:"
echo "    ObsidianClippings 앱에 전체 디스크 접근 권한을 부여해 주세요."
echo "    자세한 내용은 README.md 의 「전체 디스크 접근 설정」 항목 참조."
echo ""
