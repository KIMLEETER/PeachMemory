# PeachMemory / 피치기억

피치기억은 PeachMemory라는 파일명으로 배포되는 macOS/iOS용 암기 시험 앱입니다.
현재는 무료 베타 배포 단계이며, macOS는 DMG로, iPhone/iPad는 Xcode 개인 설치 방식으로 실행합니다.

## 핵심 기능

- 앱 안에서 세트/문항 직접 입력
- 표 붙여넣기/CSV 가져오기 미리보기
- 단어 보고 뜻 쓰기, 파싱 문제 지원
- 첫 오답 시 힌트 표시, 다시 제출 시 즉시 정오답/정답 확인
- 적응형 채점 모드와 수동 채점 옵션
- 시험 종료 후 오답노트 자동 생성

## CSV 양식

템플릿 파일은 [Templates/peach-memory-template.csv](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Templates/peach-memory-template.csv) 에 포함되어 있습니다.

앱 안의 `가져오기` 화면에서 먼저 미리보고, 빠진 행이 있는지 확인한 뒤 저장할 수 있습니다.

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

## iPhone/iPad에서 실행

```text
PeachMemory.xcodeproj
```

Xcode에서 위 프로젝트를 열고 `PeachMemory` 타깃의 Signing Team을 본인 Apple ID로 선택한 뒤 iPhone/iPad에 Run 하면 됩니다.
자세한 순서는 [Docs/PeachMemory-iOS-설치.md](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Docs/PeachMemory-iOS-설치.md)를 참고하세요.

## DMG 패키징

```bash
swift build -c release
./Scripts/package-dmg.sh
```

패키징 결과물:

- `dist/PeachMemory.app`
- `dist/PeachMemory.dmg`

참고:

- 지금 베타는 Apple Developer ID 서명/노타리제이션을 미뤄 둔 상태라 다른 Mac에서 Gatekeeper 경고가 날 수 있습니다.
- 신뢰하는 파일인데 macOS가 막는 경우 `xattr -dr com.apple.quarantine /Applications/PeachMemory.app`로 격리 표시를 지울 수 있습니다.
- `APPLE_DEVELOPER_ID` 환경 변수를 지정하면 스크립트가 `codesign` 을 시도합니다.
- 현재 구조는 데이터/채점 로직을 분리해 두어서 향후 Windows/iOS/Android 확장에 유리하게 작성했습니다.
