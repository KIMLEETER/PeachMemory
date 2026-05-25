# 피치기억 iOS 설치 가이드

이 문서는 iPhone/iPad에서 피치기억을 직접 실행하기 위한 최소 단계입니다.

## 준비

- Mac에 Xcode를 설치합니다.
- iPhone/iPad를 Mac에 연결합니다.
- iPhone 설정에서 개발자 모드가 필요하다고 나오면 안내에 따라 켭니다.

## 설치 순서

1. `PeachMemory.xcodeproj`를 Xcode로 엽니다.
2. 왼쪽 프로젝트에서 `PeachMemory` 타깃을 선택합니다.
3. `Signing & Capabilities`에서 본인의 Apple ID Team을 선택합니다.
4. Bundle Identifier가 중복된다고 나오면 `com.kimleeter.peachmemory` 뒤에 본인만의 짧은 단어를 붙입니다.
5. 상단 실행 기기를 연결한 iPhone/iPad로 바꿉니다.
6. Run 버튼을 누릅니다.

## 참고

- 무료 Apple ID로도 개인 기기 설치 테스트는 가능합니다.
- 무료 계정으로 설치한 앱은 일정 기간 뒤 다시 Xcode로 실행해야 할 수 있습니다.
- TestFlight나 App Store 배포는 Apple Developer Program 가입이 필요합니다.
