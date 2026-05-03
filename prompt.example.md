<!-- ================================================================
  prompt.example.md — 프롬프트 템플릿

  사용법:
    1. 이 파일을 복사하여 「prompt.md」 라는 이름으로 만든다
       cp prompt.example.md prompt.md
    2. prompt.md 를 자신의 용도에 맞게 변경한다

  무엇이든 적어도 된다. Claude 에 대한 자유 형식의 지시문. 예를 들면:
    - URL·도메인·제목에 의한 분류 규칙
    - 출력 파일명 포맷
    - 요약·번역·단어 리스트·구조화 메모·글머리표
    - 태깅이나 YAML frontmatter 가공
    - 광고 푸터나 불필요한 콘텐츠 삭제 등
================================================================ -->

아래 경로에 있는 파일을 읽는다.

## 분류 규칙

YAML frontmatter 의 `title` 을 확인한다.
제목이 영어인 경우, 기사를 변환하여 저장한다.
그 외에는 아무것도 하지 않는다.

저장 위치: /path/to/your/vault/processed/english/

## 출력 파일명

원본 파일 경로 아래에 주어지는 `FILE_TIMESTAMP`, 소스 `source` 의 URL 도메인, YAML frontmatter 의 `title` 을 사용한다.
형식: `FILE_TIMESTAMP_domain_Title.md`
- FILE_TIMESTAMP: YYYYMMDDHHmmss 형식으로 주어짐
- domain: 소스 URL 에서 짧은 식별자를 추출 (예: medium.com → "medium")
예: `20260428143052_medium_Some Article Title.md`

## 변환 형식

중요: 변환 후의 파일만 저장 위치 경로에 작성한다. 해설·설명·상태 메시지는 출력하지 않는다.

YAML frontmatter 는 그대로 유지한다.

본문을 문장·절 단위로 분할하여 각 블록을 다음 형식으로 출력한다:

1. 영어 원문
2. 다음 줄에 한국어 번역
3. 중요 어구를 글머리표로: `- word: 한국어 번역`
4. 다음 블록 앞에 빈 줄

광고 푸터·뉴스레터 등록·저자 프로필 등은 삭제한다.

## 예

```
The traditional hiring process was designed for a world where companies held all the leverage.
전통적인 채용 프로세스는 기업이 모든 협상력을 쥐고 있던 시대를 위해 설계되었다.
- hiring process: 채용 프로세스
- leverage: 협상력

Post a job, collect hundreds of resumes, and pick the best one.
구인을 내고 수백 장의 이력서를 모은 뒤 최고의 것을 고른다.
- resumes: 이력서
```
