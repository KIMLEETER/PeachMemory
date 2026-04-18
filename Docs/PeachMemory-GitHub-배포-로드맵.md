# PeachMemory GitHub 배포 로드맵

정식 표시명은 `피치기억`, 배포 파일명은 `PeachMemory.app` / `PeachMemory.dmg` 기준입니다.

```mermaid
flowchart TD
    A[현재 상태 정리] --> B[앱 이름과 아이콘 마감]
    B --> C[README와 스크린샷 정리]
    C --> D[GitHub 저장소 생성]
    D --> E[코드 업로드]
    E --> F[릴리스 노트 작성]
    F --> G[DMG를 GitHub Releases에 첨부]
    G --> H[배포 링크 공유]
    H --> I[초기 피드백 수집]
    I --> J{Gatekeeper 경고가 문제인가?}
    J -->|예| K[Apple Developer 가입]
    K --> L[Developer ID 서명]
    L --> M[노타리제이션]
    M --> N[서명된 DMG 재배포]
    J -->|아니오| O[다음 버전 개선]
    N --> O
    O --> P[버전 태그 관리]
    P --> Q[릴리스 반복]
```

## 체크리스트

- 앱 소개 문구 한 줄 정리
- 아이콘과 표시명 최종 확정
- `README.md`에 설치 방법 추가
- 홈/세트 관리/시험 화면 스크린샷 3~5장 준비
- GitHub 저장소 공개
- `v1.0.0` 태그 생성
- `PeachMemory.dmg` 업로드
- 배포 링크 공유
- 초기 사용자 피드백 정리
- 필요 시 서명/노타리제이션 단계로 확장
