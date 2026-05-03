# obsidian-clippings

Obsidian 의 Clippings 폴더를 감시하여 새로운 기사를 Claude AI 로 자동 처리하는 도구.

어떤 기사를 어떻게 변환하여 어디에 저장할지는 모두 `prompt.md` 에서 결정된다.
예: 영어 학습용 번역·단어 리스트 첨부 포맷, 요약, 구조화 메모 등.

## 어떤 구조인가?

```
Clippings 폴더에 기사 추가
        ↓
macOS 가 변경을 감지 (launchd)
        ↓
process-clippings.sh 가 자동으로 기동
        ↓
Claude AI 가 prompt.md 의 지시에 따라 판단·변환·저장
```

## 파일 구성

```
cc-obsidian-clippings/
├── config.example.sh    ← 설정 파일 템플릿 (이것을 복사하여 사용)
├── config.sh            ← 자신용 설정 파일 (.gitignore 로 제외)
├── prompt.example.md    ← 프롬프트 템플릿 (이것을 복사하여 사용)
├── prompt.md            ← 자신용 프롬프트 (.gitignore 로 제외)
├── process-clippings.sh ← 메인 스크립트
├── setup.sh             ← 셋업용 스크립트
├── .gitignore           ← Git 관리에서 제외할 파일 목록
└── README.md            ← 이 파일
```

## 필요한 것

- macOS
- [Obsidian](https://obsidian.md/) + [Obsidian Web Clipper](https://obsidian.md/clipper)
- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) 가 설치되어 있을 것

## 셋업 절차

### 1. 저장소 클론

```bash
git clone https://github.com/gaebalai/obsidian-clippings.git
cd obsidian-clippings
```

### 2. 템플릿 복사

```bash
cp config.example.sh config.sh
cp prompt.example.md prompt.md
```

### 3. config.sh 편집

자신의 환경에 맞게 경로를 변경:

**필수 설정:**

- `OBSIDIAN_DIR` — Obsidian Vault 의 경로

**옵션 설정 (변경하고 싶은 경우에만):**

- `CLIPPINGS_DIR` — Clippings 폴더 경로 (기본값: `$OBSIDIAN_DIR/Clippings`)
- `CLAUDE_PATH` — Claude CLI 경로 (기본값: `which claude` 의 결과)
- `LOGFILE` — 로그 파일 경로 (기본값: `~/Library/Logs/obsidian-clippings.log`)
- `CLAUDE_MODEL` — 사용할 모델 (기본값: `sonnet`, 선택지: `haiku` / `sonnet` / `opus`)

### 4. prompt.md 편집

**여기가 이 도구의 핵심.** Claude AI 에 대한 지시문을 자신의 용도에 맞게 작성한다.

prompt.md 에 작성할 내용의 예:
- 어떤 기사를 처리할지 (URL 이나 사이트명에 의한 분류)
- 어떤 폴더·파일명으로 저장할지
- 어떻게 변환할지 (요약, 번역, 단어 리스트, 구조화 메모 등)
- 그 외 Claude 에 전달하고 싶은 임의의 지시

템플릿 (`prompt.example.md`) 에 기본적인 작성법의 예가 있다.

### 5. 셋업 실행

```bash
chmod +x setup.sh process-clippings.sh
./setup.sh
```

### 6. 전체 디스크 접근 설정

**Obsidian Vault 가 iCloud Drive 위에 있는 경우에만 이 설정이 필요. 로컬 폴더 (`~/Documents/ObsidianVault` 등) 를 사용하는 경우는 건너뛰어도 된다.**

macOS 의 프라이버시 보호로 인해 launchd 에서 실행되는 프로그램은 iCloud 폴더 (`~/Library/Mobile Documents/`) 에 접근할 수 없다. 이 제한을 풀기 위해 래퍼 앱에 전체 디스크 접근 권한을 부여한다.

#### 왜 앱이 필요한가

macOS 의 전체 디스크 접근 권한은 `.app` 형식에만 부여할 수 있으므로, 스크립트를 호출하는 작은 래퍼 앱을 경유하여 권한을 취득한다.

#### 설정 절차

**1. setup.sh 를 재실행:**

```bash
./setup.sh
```

이로 인해 전체 디스크 접근용 래퍼 앱 (권한 취득을 위한 작은 `.app`) 의 생성과, 자동 실행 스케줄 (launchd 의 설정 파일) 의 갱신이 한꺼번에 진행된다.

**2. 전체 디스크 접근 권한 부여:**

1. **시스템 설정** → **개인정보 보호 및 보안** → **전체 디스크 접근 권한** 을 연다
2. **+** 버튼 클릭
3. **Cmd+Shift+G** 를 눌러 `~/Applications` 입력
4. **ObsidianClippings** 선택 후 「열기」
5. 토글을 켠다

#### 해제 방법

전체 디스크 접근 권한 설정 화면에서 ObsidianClippings 의 토글을 끄거나, 목록에서 삭제한다. 래퍼 앱 자체를 삭제하려면:

```bash
rm -rf ~/Applications/ObsidianClippings.app
```

## 처리 구조

- 스크립트는 `.last_run` 이라는 타임스탬프 파일을 사용해, 직전 실행 이후에 추가된 파일만 처리한다
- 처리가 끝난 파일은 Clippings 폴더에 남는다 (삭제되지 않음)
- 같은 파일이 재처리되는 일은 없다
- 기사 처리 중에 새로운 파일이 추가된 경우에도 누락되지 않는다. 1라운드의 처리가 끝날 때마다 새 파일이 없는지 다시 확인하고, 없어질 때까지 반복한다

## 자주 사용하는 명령어

### 어디서든 실행할 수 있도록 하기 (옵션)

`~/.zshrc` 에 별칭을 추가하면 어떤 디렉터리에서든 실행할 수 있다:

```zsh
alias obc='/path/to/obsidian-clippings/process-clippings.sh'
```

추가 후에는 `source ~/.zshrc` 를 실행하거나 터미널을 재시작한다.

### 수동으로 스크립트 실행 (테스트용)

```bash
./process-clippings.sh
```

### 로그 확인

```bash
# 처리 로그 보기 (경로는 config.sh 의 LOGFILE 로 변경 가능)
cat ~/Library/Logs/obsidian-clippings.log

# 실시간으로 로그 모니터링
tail -f ~/Library/Logs/obsidian-clippings.log
```

### 감시가 동작하는지 확인

```bash
launchctl list | grep obsidian-clippings
```

출력이 있으면 동작 중. 없으면 정지 상태.

### 자동 실행 정지

```bash
./setup.sh uninstall
```

### 설정을 변경한 후 재셋업

```bash
./setup.sh
```

## 트러블슈팅

### 기사가 처리되지 않을 경우

1. 로그를 확인 (위의 명령 참조)
2. `prompt.md` 의 분류 규칙을 확인
3. 로그에 `Operation not permitted` 가 나오면 「전체 디스크 접근 설정」 을 확인

### Mac 재시작 후 동작하지 않을 경우

보통은 자동으로 재개되지만, 만약 동작하지 않으면:

```bash
./setup.sh
```
## LICENSE

MIT