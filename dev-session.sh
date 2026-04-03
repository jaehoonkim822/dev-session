#!/bin/bash
# dev-session.sh — Claude Code + lazygit + 실행 로그 개발 환경
#
# 사용법:
#   dev-session ~/project           # 1 window, 4 pane (기본)
#   dev-session -w ~/project        # 4 window, 1 pane
#   dev-session toggle ~/project    # 레이아웃 전환
#
# 레이아웃 (4 pane 모드):
#   좌상 터미널 | 좌하 lazygit | 우상 log | 우하 Claude Code
#
# Ctrl+b z: 현재 pane zoom/unzoom
# Ctrl+b T: 레이아웃 토글 (tmux.conf 설정 필요)

# ── toggle 함수 ─────────────────────────────────────────
toggle_layout() {
    local session="$1"

    if ! tmux has-session -t "$session" 2>/dev/null; then
        echo "error: session '$session' not found"
        exit 1
    fi

    local window_count=$(tmux list-windows -t "$session" 2>/dev/null | wc -l | tr -d ' ')

    if [ "$window_count" -eq 1 ]; then
        # 1 window (4 pane) → 4 window (1 pane each)
        # pane 순서: .0=좌상(터미널), .1=좌하(lazygit), .2=우상(log), .3=우하(claude)
        local first_win=$(tmux list-windows -t "$session" -F "#{window_index}" | head -1)
        # 큰 번호부터 분리 (번호 변경 방지)
        tmux break-pane -s "$session:$first_win.3" -d -n "claude"
        tmux break-pane -s "$session:$first_win.2" -d -n "log"
        tmux break-pane -s "$session:$first_win.1" -d -n "lazygit"
        tmux rename-window -t "$session:$first_win" "terminal"
        tmux select-window -t "$session:claude"
        echo "switched to 4 window mode"
    else
        # 4 window → 1 window (4 pane)
        # 목표: .0=좌상(터미널), .1=좌하(lazygit), .2=우상(log), .3=우하(claude)
        # window 인덱스로 접근 (이름에 의존하지 않음)
        local wins=$(tmux list-windows -t "$session" -F "#{window_index}" | sort -n)
        local win_arr=($wins)
        local w0=${win_arr[0]}  # terminal (or main)
        local w1=${win_arr[1]}  # claude/lazygit/log
        local w2=${win_arr[2]}
        local w3=${win_arr[3]}

        # 첫 번째 window에 나머지 합치기 (4분면 레이아웃)
        tmux join-pane -s "$session:$w1" -t "$session:$w0" -h
        tmux join-pane -s "$session:$w2" -t "$session:$w0.1" -v -b
        tmux join-pane -s "$session:$w3" -t "$session:$w0.0" -v
        tmux select-pane -t "$session:$w0.3"
        echo "switched to 4 pane mode"
    fi
}

# ── 옵션 파싱 ───────────────────────────────────────────
WINDOW_MODE=false

case "$1" in
    toggle)
        shift
        WORK_DIR="$(cd "${1:-$(pwd)}" 2>/dev/null && pwd)" || {
            echo "error: ${1} — no such directory"
            exit 1
        }
        SESSION_NAME="dev-$(basename "$WORK_DIR")"
        toggle_layout "$SESSION_NAME"
        exit 0
        ;;
    -w)
        WINDOW_MODE=true
        shift
        ;;
esac

# ── 환경 확인 ───────────────────────────────────────────
MISSING=()
command -v tmux    >/dev/null || MISSING+=("tmux")
command -v claude  >/dev/null || MISSING+=("claude")
command -v lazygit >/dev/null || MISSING+=("lazygit")
if [ ${#MISSING[@]} -gt 0 ]; then
    echo "error: missing tools —" "${MISSING[@]}"
    exit 1
fi

WORK_DIR="$(cd "${1:-$(pwd)}" 2>/dev/null && pwd)" || {
    echo "error: ${1} — no such directory"
    exit 1
}

if ! git -C "$WORK_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    echo "error: $WORK_DIR is not inside a git repository"
    exit 1
fi

SESSION_NAME="dev-$(basename "$WORK_DIR")"
LOG_DIR="$WORK_DIR/.claude/logs"
LOG_FILE="$LOG_DIR/exec.log"

# 이미 세션이 존재하면 attach만
if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
    tmux attach-session -t "$SESSION_NAME"
    exit 0
fi

# 로그 디렉토리 생성 + 초기화
mkdir -p "$LOG_DIR"
> "$LOG_FILE"

# ── CLAUDE.md에 로그 규칙 삽입 ──────────────────────────
MARKER="<!-- dev-session:exec-log -->"
RULE=$(cat << 'EOF'
<!-- dev-session:exec-log -->
## Execution logging — MANDATORY
ALWAYS pipe stdout/stderr of any long-running process to `.claude/logs/exec.log`.
No exceptions. Use: `cmd 2>&1 | tee -a .claude/logs/exec.log`
EOF
)
USER_CLAUDE_MD="$HOME/.claude/CLAUDE.md"
if ! grep -qF "$MARKER" "$USER_CLAUDE_MD" 2>/dev/null; then
    mkdir -p "$(dirname "$USER_CLAUDE_MD")"
    echo "$RULE" >> "$USER_CLAUDE_MD"
fi
PROJECT_CLAUDE_MD="$WORK_DIR/.claude/CLAUDE.md"
if ! grep -qF "$MARKER" "$PROJECT_CLAUDE_MD" 2>/dev/null; then
    mkdir -p "$(dirname "$PROJECT_CLAUDE_MD")"
    echo "$RULE" >> "$PROJECT_CLAUDE_MD"
fi

# ── 세션 생성 ───────────────────────────────────────────
COLS=$(tput cols 2>/dev/null || echo 200)
LINES=$(tput lines 2>/dev/null || echo 50)

if [ "$WINDOW_MODE" = true ]; then
    # 4 window 모드
    tmux new-session -d -s "$SESSION_NAME" -c "$WORK_DIR" -x "$COLS" -y "$LINES" -n "terminal"
    tmux new-window -t "$SESSION_NAME" -c "$WORK_DIR" -n "lazygit"
    tmux new-window -t "$SESSION_NAME" -c "$WORK_DIR" -n "log"
    tmux new-window -t "$SESSION_NAME" -c "$WORK_DIR" -n "claude"

    tmux send-keys -t "$SESSION_NAME:lazygit" "lazygit" Enter
    tmux send-keys -t "$SESSION_NAME:log" "touch $LOG_FILE; tail -f $LOG_FILE" Enter
    tmux send-keys -t "$SESSION_NAME:claude" "claude --dangerously-skip-permissions" Enter
    tmux select-window -t "$SESSION_NAME:claude"
else
    # 4 pane 모드 (기본)
    tmux new-session -d -s "$SESSION_NAME" -c "$WORK_DIR" -x "$COLS" -y "$LINES"
    tmux split-window -h -t "$SESSION_NAME" -c "$WORK_DIR"
    tmux split-window -v -t "$SESSION_NAME:.1" -c "$WORK_DIR"
    tmux split-window -v -t "$SESSION_NAME:.0" -c "$WORK_DIR"
    # 결과: .0=좌상, .1=좌하, .2=우상, .3=우하

    # .0 = 좌상: 빈 터미널
    tmux send-keys -t "$SESSION_NAME:.1" "lazygit" Enter
    tmux send-keys -t "$SESSION_NAME:.2" "touch $LOG_FILE; tail -f $LOG_FILE" Enter
    tmux send-keys -t "$SESSION_NAME:.3" "claude --dangerously-skip-permissions" Enter
    tmux select-pane -t "$SESSION_NAME:.3"
fi

# attach
tmux attach-session -t "$SESSION_NAME"
