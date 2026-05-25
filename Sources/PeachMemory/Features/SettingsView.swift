import SwiftUI

struct SettingsView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.usesNarrowLayout) private var usesNarrowLayout
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var guideCenter: GuideCenter

    @State private var showAdvancedMatching = false
    @State private var showRestoreDefaultsConfirmation = false
    @State private var showStorageDetails = false

    private var isCompactLayout: Bool {
        horizontalSizeClass == .compact || usesNarrowLayout
    }

    private var bottomPadding: CGFloat {
        PlatformSupport.isTouchPlatform && isCompactLayout ? 96 : 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                appearanceSection
                gradingSection
                hintSection
                storageSection
            }
            .padding(.top, isCompactLayout ? 22 : 0)
            .padding(.bottom, bottomPadding)
        }
        .background(screenTheme.backgroundGradient.ignoresSafeArea())
        .confirmationDialog(
            "추천 설정으로 되돌릴까요?",
            isPresented: $showRestoreDefaultsConfirmation,
            titleVisibility: .visible
        ) {
            Button("추천값 복원", role: .destructive) {
                store.settings = .recommended
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("현재 채점과 시험 설정이 추천값으로 바뀝니다.")
        }
    }

    private var headerSection: some View {
        Group {
            if isCompactLayout {
                VStack(alignment: .leading, spacing: 14) {
                    settingsTitle
                    HStack(spacing: 10) {
                        settingsHeaderButtons
                    }
                }
            } else {
                HStack(alignment: .top) {
                    settingsTitle

                    Spacer()

                    HStack(spacing: 10) {
                        settingsHeaderButtons
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, isCompactLayout ? 4 : 0)
        .padding(.bottom, isCompactLayout ? 2 : 0)
    }

    private var settingsTitle: some View {
        VStack(alignment: .leading, spacing: isCompactLayout ? 5 : 8) {
            Text("설정")
                .font(.system(size: isCompactLayout ? 34 : 30, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            Text("처음엔 추천값 그대로, 필요할 때만 바꿔요.")
                .font(isCompactLayout ? .subheadline.weight(.medium) : .headline)
                .foregroundStyle(PeachTheme.softText)
        }
    }

    @ViewBuilder
    private var settingsHeaderButtons: some View {
        if isCompactLayout {
            compactHeaderButton("추천값") {
                showRestoreDefaultsConfirmation = true
            }

            compactHeaderButton("가이드 보기") {
                guideCenter.resetAndStart()
            }
        } else {
            Button("추천값 복원") {
                showRestoreDefaultsConfirmation = true
            }
            .buttonStyle(PeachSecondaryButtonStyle())
            .platformHelp("처음 사용자를 위한 추천 설정으로 되돌립니다.")

            Button("가이드 처음부터") {
                guideCenter.resetAndStart()
            }
            .buttonStyle(PeachSecondaryButtonStyle())
            .platformHelp("앱 기능 가이드를 처음 단계부터 다시 시작합니다.")
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsSectionTitle("화면 모드")

            Picker("화면 모드", selection: $store.settings.appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(screenTheme.deepAccent)

            Text("탭마다 다른 색을 쓰고, 다크 모드는 같은 분위기에서 톤만 낮춥니다.")
                .font(.footnote)
                .foregroundStyle(PeachTheme.softText)
        }
        .peachCard()
    }

    private var gradingSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsSectionTitle("채점 기준")

            Picker("채점 모드", selection: $store.settings.strictness) {
                ForEach(MatchStrictness.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(screenTheme.deepAccent)
            .platformHelp("정답 판정의 전체적인 엄격도를 고릅니다.")

            modeSummaryCard(for: store.settings.strictness)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showAdvancedMatching.toggle()
                }
            } label: {
                HStack {
                    Text("고급 채점 옵션")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(PeachTheme.text)
                    Spacer()
                    Image(systemName: showAdvancedMatching ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(screenTheme.deepAccent)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(screenTheme.secondaryButtonFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(screenTheme.cardStroke, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .platformHelp("대소문자, 공백, 구두점 허용 범위를 세부 조정합니다.")

            if showAdvancedMatching {
                VStack(alignment: .leading, spacing: 12) {
                    ExplainedToggleRow(
                        title: "대소문자 차이 무시",
                        description: "영문 대소문자 무시",
                        helpText: "영단어나 영문 답안의 대소문자 차이를 무시합니다.",
                        isOn: $store.settings.ignoreCase
                    )

                    ExplainedToggleRow(
                        title: "공백 차이 무시",
                        description: "띄어쓰기 차이 무시",
                        helpText: "답안의 공백이나 줄바꿈 차이를 완화해 줍니다.",
                        isOn: $store.settings.ignoreWhitespace
                    )

                    ExplainedToggleRow(
                        title: "구두점 차이 무시",
                        description: "쉼표, 마침표 차이 무시",
                        helpText: "구두점 때문에 오답 처리되는 일을 줄입니다.",
                        isOn: $store.settings.ignorePunctuation
                    )
                }
                .padding(.top, 12)
            }
        }
        .peachCard()
    }

    private var hintSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsSectionTitle("시험 진행")

            ExplainedToggleRow(
                title: "첫 오답 때 힌트 표시",
                description: "틀리면 힌트 먼저 표시",
                helpText: "사용자가 한번 틀린 뒤 힌트를 보고 다시 도전할 수 있게 해 줍니다.",
                isOn: $store.settings.showHintOnFirstMiss
            )

            ExplainedToggleRow(
                title: "문항 순서 랜덤",
                description: "카드 순서 섞기",
                helpText: "시험 시작 시 카드 순서를 섞습니다.",
                isOn: $store.settings.randomizeQuestions
            )

            ExplainedToggleRow(
                title: "오답노트 자동 기록",
                description: "틀린 문제 자동 저장",
                helpText: "시험 후 틀린 문제를 자동으로 오답노트에 저장합니다.",
                isOn: $store.settings.recordMistakes
            )

            ExplainedSliderRow(
                title: "힌트 후 정답 인정 점수",
                description: "힌트 후 맞춘 문제의 점수",
                helpText: "힌트 사용 후 정답 처리된 문제의 점수를 조정합니다.",
                value: $store.settings.hintedAnswerCredit,
                range: 0.3...1.0
            )
        }
        .peachCard()
    }

    private var storageSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingsSectionTitle("데이터")

            Text(store.storageRecoveryNotice ?? "세트와 오답은 이 Mac에 저장됩니다.")
                .font(.subheadline)
                .foregroundStyle(store.storageRecoveryNotice == nil ? PeachTheme.softText : PeachTheme.danger)

            Button(showStorageDetails ? "위치 숨기기" : "저장 위치 보기") {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showStorageDetails.toggle()
                }
            }
            .buttonStyle(PeachSecondaryButtonStyle())

            if showStorageDetails {
                Text(store.storagePath)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(PeachTheme.softText)
                    .textSelection(.enabled)
            }
        }
        .peachCard()
    }

    private func settingsSectionTitle(_ title: String) -> some View {
        Text(title)
            .font((isCompactLayout ? Font.headline : Font.title2).weight(.bold))
            .foregroundStyle(PeachTheme.text)
    }

    private func compactHeaderButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(screenTheme.secondaryButtonText)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(screenTheme.secondaryButtonFill.opacity(0.86))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
            .buttonStyle(.plain)
    }

    private func modeSummaryCard(for strictness: MatchStrictness) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "slider.horizontal.3")
                .font(.title3)
                .foregroundStyle(screenTheme.deepAccent)

            VStack(alignment: .leading, spacing: 8) {
                Text("\(strictness.title) 모드")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Text(strictness.summary)
                    .font(.footnote)
                    .foregroundStyle(PeachTheme.softText)
                if strictness == .adaptive {
                    Text("초반 유연, 나중엔 엄격")
                        .font(.footnote)
                        .foregroundStyle(screenTheme.deepAccent)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(screenTheme.secondaryButtonFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }
}
