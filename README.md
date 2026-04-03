# dev-session

Claude Code + lazygit + 실행 로그를 위한 tmux 개발 환경

## 레이아웃

### 4 pane 모드 (기본)
```
┌─────────────────┬─────────────────┐
│    터미널       │    exec.log     │
├─────────────────┼─────────────────┤
│    lazygit      │   Claude Code   │
└─────────────────┴─────────────────┘
```

### 4 window 모드 (`-w`)
```
[terminal] [lazygit] [log] [claude]
```
각 window에 하나의 프로그램 실행. 전체 화면 활용 가능.

## 의존성

- tmux (3.2+)
- claude (Claude Code CLI)
- lazygit

## 설치

```bash
# 스크립트 설치
mkdir -p ~/.local/bin
cp dev-session.sh ~/.local/bin/dev-session
chmod +x ~/.local/bin/dev-session

# tmux 설정
cp .tmux.conf ~/.tmux.conf
# 또는 기존 설정에 병합: cat .tmux.conf >> ~/.tmux.conf

# tmux 실행 중이면 설정 적용
tmux source-file ~/.tmux.conf

# PATH 설정 (~/.bashrc 또는 ~/.zshrc)
export PATH="$HOME/.local/bin:$PATH"
```

## 사용법

```bash
dev-session ~/project           # 4 pane 모드 (기본)
dev-session -w ~/project        # 4 window 모드
dev-session toggle ~/project    # 레이아웃 전환 (4 pane ↔ 4 window)
```

### 세션 관리

- 세션 이름: `dev-<프로젝트폴더명>` (예: `dev-kraken`)
- 이미 세션이 존재하면 자동으로 attach
- git 저장소 내에서만 실행 가능

## 단축키

| 키 | 동작 |
|----|------|
| `Ctrl+b z` | 현재 pane 확대/축소 |
| `Ctrl+b T` | 레이아웃 토글 (4 pane ↔ 4 window) |
| `Ctrl+b h/j/k/l` | pane 이동 (vim 스타일) |
| `Ctrl+b H/J/K/L` | pane 크기 조절 |
| `Ctrl+b g` | lazygit 팝업 |
| `Ctrl+b G` | gpustat 팝업 |

## 자동 설정

### 실행 로그 규칙

세션 시작 시 `~/.claude/CLAUDE.md`와 `<project>/.claude/CLAUDE.md`에 다음 규칙이 자동 추가됩니다:

```markdown
## Execution logging — MANDATORY
ALWAYS pipe stdout/stderr of any long-running process to `.claude/logs/exec.log`.
No exceptions. Use: `cmd 2>&1 | tee -a .claude/logs/exec.log`
```

로그 파일 위치: `<project>/.claude/logs/exec.log`
