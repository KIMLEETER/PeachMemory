# PeachMemory / 피치기억

피치기억은 PeachMemory라는 파일명으로 배포되는 macOS용 암기 시험 앱입니다.

## 핵심 기능

- 앱 안에서 세트/문항 직접 입력
- CSV 템플릿 내보내기와 CSV 가져오기
- 단어 보고 뜻 쓰기, 파싱 문제 지원
- 첫 오답 시 힌트 표시, 다시 제출 시 즉시 정오답/정답 확인
- 적응형 채점 모드와 수동 채점 옵션
- 시험 종료 후 오답노트 자동 생성

## CSV 양식

템플릿 파일은 [Templates/peach-memory-template.csv](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Templates/peach-memory-template.csv) 에 포함되어 있습니다.

필수 컬럼:

- `set_title`
- `card_type`
- `prompt`
- `accepted_answers`

선택 컬럼:

- `hint`
- `note`
- `tags`

여러 정답과 여러 태그는 `|` 로 구분합니다.

## 로컬 실행

```bash
swift build
.build/debug/PeachMemory
```

## DMG 패키징

```bash
swift build -c release
./Scripts/package-dmg.sh
```

패키징 결과물:

- `dist/PeachMemory.app`
- `dist/PeachMemory.dmg`

참고:

- 서명되지 않은 앱은 다른 Mac에서 Gatekeeper 경고가 날 수 있습니다.
- `APPLE_DEVELOPER_ID` 환경 변수를 지정하면 스크립트가 `codesign` 을 시도합니다.
- 현재 구조는 데이터/채점 로직을 분리해 두어서 향후 Windows/iOS/Android 확장에 유리하게 작성했습니다.
