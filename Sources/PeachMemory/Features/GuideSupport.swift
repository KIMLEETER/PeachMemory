import SwiftUI

enum GuideStep: Int, CaseIterable, Identifiable {
    case dashboard
    case library
    case quiz
    case notebook
    case settings

    var id: Int { rawValue }

    var screen: AppScreen {
        switch self {
        case .dashboard:
            return .dashboard
        case .library:
            return .library
        case .quiz:
            return .quiz
        case .notebook:
            return .notebook
        case .settings:
            return .settings
        }
    }

    var title: String {
        switch self {
        case .dashboard:
            return "홈에서 흐름부터 익히기"
        case .library:
            return "세트와 카드를 먼저 준비하기"
        case .quiz:
            return "시험은 제출 -> 힌트 -> 다시 제출"
        case .notebook:
            return "오답노트로 복습 루틴 만들기"
        case .settings:
            return "설정은 추천값으로 시작해도 충분해요"
        }
    }

    var message: String {
        switch self {
        case .dashboard:
            return "세트 관리에서 세트를 만든 뒤 시험을 시작하세요."
        case .library:
            return "새 세트를 만들거나 CSV로 카드를 가져옵니다."
        case .quiz:
            return "틀리면 힌트가 나오고, 다시 제출하면 바로 채점됩니다."
        case .notebook:
            return "틀린 문제를 다시 모아 복습합니다."
        case .settings:
            return "처음엔 추천값 그대로 두고 필요할 때만 바꾸세요."
        }
    }

    var shortLabel: String {
        switch self {
        case .dashboard:
            return "홈"
        case .library:
            return "세트"
        case .quiz:
            return "시험"
        case .notebook:
            return "오답"
        case .settings:
            return "설정"
        }
    }
}

@MainActor
final class GuideCenter: ObservableObject {
    @Published var isPresented = false
    @Published var currentStep: GuideStep = .dashboard

    private let completionKey = "PeachMemory.completedGuide"
    private var didCheckAutoPresentation = false

    func presentIfNeeded() {
        guard !didCheckAutoPresentation else { return }
        didCheckAutoPresentation = true
    }

    func start(at step: GuideStep = .dashboard) {
        currentStep = step
        isPresented = true
    }

    func toggle(from screen: AppScreen) {
        if isPresented {
            dismiss(markCompleted: true)
        } else {
            start(at: screen.guideStep)
        }
    }

    func next() {
        if let nextStep = GuideStep(rawValue: currentStep.rawValue + 1) {
            currentStep = nextStep
        } else {
            dismiss(markCompleted: true)
        }
    }

    func previous() {
        if let previousStep = GuideStep(rawValue: currentStep.rawValue - 1) {
            currentStep = previousStep
        }
    }

    func dismiss(markCompleted: Bool) {
        if markCompleted {
            UserDefaults.standard.set(true, forKey: completionKey)
        }
        isPresented = false
    }

    func resetAndStart() {
        UserDefaults.standard.set(false, forKey: completionKey)
        start(at: .dashboard)
    }

    func isShowing(_ step: GuideStep) -> Bool {
        isPresented && currentStep == step
    }

    var hasCompletedGuide: Bool {
        UserDefaults.standard.bool(forKey: completionKey)
    }
}

extension AppScreen {
    var guideStep: GuideStep {
        switch self {
        case .dashboard:
            return .dashboard
        case .library:
            return .library
        case .quiz:
            return .quiz
        case .notebook:
            return .notebook
        case .settings:
            return .settings
        }
    }
}

struct GuideBubble: View {
    let title: String?
    let text: String

    init(title: String? = nil, text: String) {
        self.title = title
        self.text = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PeachTheme.deepOrange)
            }

            Text(text)
                .font(.footnote)
                .foregroundStyle(PeachTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(PeachTheme.apricot.opacity(0.58))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(PeachTheme.orange.opacity(0.25), lineWidth: 1)
                )
        )
    }
}

struct GuideBanner: View {
    let step: GuideStep

    var body: some View {
        Text(step.message)
            .font(.footnote.weight(.medium))
            .foregroundStyle(PeachTheme.softText)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.72))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(PeachTheme.orange.opacity(0.18), lineWidth: 1)
                )
        )
    }
}

struct GuideOverlayCard: View {
    @EnvironmentObject private var guideCenter: GuideCenter
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenTheme) private var screenTheme

    private var cardFill: Color {
        colorScheme == .dark ? Color.black.opacity(0.72) : Color.white.opacity(0.95)
    }

    private var cardStroke: Color {
        colorScheme == .dark ? screenTheme.cardStroke.opacity(1) : PeachTheme.orange.opacity(0.18)
    }

    private var closeButtonFill: Color {
        colorScheme == .dark ? screenTheme.secondaryButtonFill : Color.white.opacity(0.85)
    }

    var body: some View {
        let step = guideCenter.currentStep

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("\(step.rawValue + 1) / \(GuideStep.allCases.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PeachTheme.softText)
                Spacer()
                Button {
                    guideCenter.dismiss(markCompleted: true)
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(PeachTheme.softText)
                        .padding(8)
                        .background(
                            Circle()
                                .fill(closeButtonFill)
                                .overlay(
                                    Circle()
                                        .stroke(cardStroke, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .platformHelp("가이드를 닫습니다. 나중에 ? 버튼으로 다시 열 수 있어요.")
            }

            Text(step.message)
                .font(.subheadline)
                .foregroundStyle(PeachTheme.text)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("이전") {
                    guideCenter.previous()
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .disabled(step == .dashboard)

                Spacer()

                Button(step == .settings ? "가이드 완료" : "다음") {
                    guideCenter.next()
                }
                .buttonStyle(PeachPrimaryButtonStyle())
            }
        }
        .frame(width: 300)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(cardStroke, lineWidth: 1)
                )
        )
        .shadow(color: colorScheme == .dark ? Color.black.opacity(0.28) : PeachTheme.deepOrange.opacity(0.12), radius: 28, x: 0, y: 18)
    }
}

struct ExplainedToggleRow: View {
    @Environment(\.screenTheme) private var screenTheme

    let title: String
    let description: String
    let helpText: String
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(PeachTheme.text)
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(PeachTheme.softText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Toggle("", isOn: $isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(screenTheme.deepAccent)
                    .platformHelp(helpText)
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
        .platformHelp(helpText)
    }
}

struct ExplainedSliderRow: View {
    @Environment(\.screenTheme) private var screenTheme

    let title: String
    let description: String
    let helpText: String
    @Binding var value: Double
    var range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(PeachTheme.text)
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(PeachTheme.softText)
                }

                Spacer()

                Text("\(Int((value * 100).rounded()))%")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(screenTheme.deepAccent)
            }

            Slider(value: $value, in: range, step: 0.05)
                .tint(screenTheme.deepAccent)
                .platformHelp(helpText)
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
        .platformHelp(helpText)
    }
}
