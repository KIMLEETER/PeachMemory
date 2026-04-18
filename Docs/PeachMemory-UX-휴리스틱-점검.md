# PeachMemory UX 휴리스틱 점검

점검 일자: 2026-04-18

점검 방식:
- 실제 사용자 모집 테스트가 아닌 `전문가 휴리스틱 점검`
- 기준: 첫 실행, 세트 생성, 시험, 오답 복습, 설정 변경 흐름
- 초점: 학습성, 오류 예방, 복구 가능성, 효율성, 정보 밀도

전체 판단:
- 현재 버전은 `혼자 바로 써볼 수 있는 수준`까지 올라와 있습니다.
- 강점은 `첫 진입 안내`, `세트 관리와 시험 흐름의 분리`, `오답 복습 구조`, `부드러운 시각 톤`입니다.
- 남은 주요 리스크는 `실수 방지`, `결과 화면 압축`, `초보자용 최소 모드`입니다.

## 좋은 점

- 첫 실행 시 환영 오버레이와 `?` 가이드가 있어 첫 인상이 안정적입니다.
- 세트 관리에서 `새 카드` 진입 강조와 필수값 검증이 초보자 실수를 줄여 줍니다.
- 시험은 `제출 -> 힌트 -> 다시 제출 -> 오답노트` 흐름이 분명해 학습 루틴에 잘 맞습니다.
- 오답노트에서 바로 재시험이 가능해 복습 동선이 짧습니다.

## 주요 발견 사항

### 1. 파괴적 동작에 확인 단계가 없어 실수 위험이 큼
심각도: 높음

- 세트 삭제가 즉시 실행됩니다.
- 오답노트 비우기가 즉시 실행됩니다.
- 설정의 추천값 복원도 즉시 실행됩니다.

영향:
- 초보 사용자는 버튼 의미를 탐색하다가 학습 데이터나 설정을 원치 않게 잃을 수 있습니다.

권장:
- `정말 삭제할까요?` 확인 대화상자 추가
- `되돌리기` 또는 최소한 `취소` 버튼 제공

참고 위치:
- [StudySetsView.swift](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Sources/PeachMemory/Features/StudySetsView.swift:113)
- [MistakeNotebookView.swift](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Sources/PeachMemory/Features/MistakeNotebookView.swift:62)
- [SettingsView.swift](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Sources/PeachMemory/Features/SettingsView.swift:37)

### 2. 시험 완료 화면은 세트가 길어질수록 훑어보기 피로가 커짐
심각도: 중간

- `최근 결과`가 모든 문항을 세로로 나열합니다.
- 세트가 길면 사용자는 점수 확인 뒤 핵심만 보고 싶어도 스캔 부담이 커집니다.

영향:
- 시험 직후 피드백이 길어져 복습 전환 속도가 느려질 수 있습니다.

권장:
- 기본은 `틀린 문제만 보기`
- 또는 `최근 결과 접기/펼치기`
- 또는 `상위 5개만 표시 + 전체 보기`

참고 위치:
- [QuizView.swift](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Sources/PeachMemory/Features/QuizView.swift:331)

### 3. 세트 관리의 첫 입력 화면은 아직 초보자에게 약간 밀도가 높음
심각도: 중간

- 직접 입력 기능은 강력하지만, 처음 쓰는 사람은 `세트 이름`, `문항 유형`, `정답`, `키워드`, `힌트`, `메모`, `태그`를 한 화면에서 동시에 접합니다.
- 현재는 개선되었지만 여전히 `빠르게 1장만 만들어 보기` 모드가 있으면 진입 장벽이 더 낮아집니다.

영향:
- 첫 세트를 만드는 데 필요한 판단 수가 많아 보일 수 있습니다.

권장:
- 기본 모드: `문항 + 정답`만 먼저
- 추가 정보는 `더 보기`로 접기

참고 위치:
- [StudySetsView.swift](/Users/gimgiwon/Documents/Codex/2026-04-18-dmg/peach-memory/Sources/PeachMemory/Features/StudySetsView.swift:248)

## 우선순위 제안

1. 삭제/초기화 계열 버튼에 확인 단계 추가
2. 시험 완료 화면을 `요약 우선` 구조로 축소
3. 세트 관리에 `간단 입력 모드` 추가

## 결론

PeachMemory는 이미 `개인 학습용으로 배포 가능한 수준`에 가깝습니다. 다음 개선은 새로운 기능 추가보다 `실수 방지`와 `결과 화면 단순화`에 투자하는 편이 체감 만족도를 더 크게 올릴 가능성이 높습니다.
