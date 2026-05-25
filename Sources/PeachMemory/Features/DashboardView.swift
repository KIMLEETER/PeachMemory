import SwiftUI

struct DashboardView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.usesNarrowLayout) private var usesNarrowLayout
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var quizRunner: QuizRunner

    let onStartQuiz: () -> Void

    @State private var greetingIndex = 0

    private let greetings: [(String, String)] = [
        ("환영해요", "오늘도 같이 차분하게 공부해요."),
        ("다시 시작해볼까요?", "세트를 고르고 바로 복습을 이어가요."),
        ("같이 외워봐요", "오늘 할 만큼만, 가볍게 시작해요."),
        ("돌아와서 반가워요", "시험 보고, 틀린 것만 다시 정리해요.")
    ]

    private var totalCards: Int {
        store.studySets.reduce(0) { partial, set in
            partial + set.cards.count
        }
    }

    private var averageAccuracy: Double {
        guard !store.studySets.isEmpty else { return 0 }
        let total = store.studySets.reduce(0) { partial, set in
            partial + set.averageCorrectRate
        }
        return total / Double(store.studySets.count)
    }

    private var isCompactLayout: Bool {
        horizontalSizeClass == .compact || usesNarrowLayout
    }

    private var bottomPadding: CGFloat {
        PlatformSupport.isTouchPlatform && isCompactLayout ? 96 : 20
    }

    var body: some View {
        ScrollView {
            dashboardContent
            .padding(.top, isCompactLayout ? 18 : 0)
            .padding(.bottom, bottomPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(screenTheme.backgroundGradient.ignoresSafeArea())
        .onAppear {
            greetingIndex = Int.random(in: 0..<greetings.count)
        }
    }

    @ViewBuilder
    private var dashboardContent: some View {
        if isCompactLayout {
            VStack(alignment: .leading, spacing: 18) {
                heroSection

                if !store.mistakes.isEmpty {
                    mistakeSection
                }

                recentSetsSection
                metricsSection

                if store.studySets.isEmpty {
                    quickStartSection
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 24) {
                heroSection
                quickStartSection
                metricsSection
                recentSetsSection

                if !store.mistakes.isEmpty {
                    mistakeSection
                }
            }
        }
    }

    private var heroSection: some View {
        VStack(spacing: isCompactLayout ? 8 : 12) {
            Text(greetings[greetingIndex].0)
                .font(.system(size: isCompactLayout ? 32 : 36, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            Text(greetings[greetingIndex].1)
                .font(isCompactLayout ? .headline.weight(.medium) : .title3.weight(.medium))
                .foregroundStyle(PeachTheme.softText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding(.top, isCompactLayout ? 14 : 28)
        .padding(.bottom, isCompactLayout ? 8 : 28)
    }

    private var quickStartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader("처음 시작 순서", subtitle: isCompactLayout ? "처음이면 이것만 보면 돼요." : nil)

            if isCompactLayout {
                VStack(spacing: 10) {
                    quickStartRow(number: "1", title: "세트 만들기", subtitle: "직접 입력 또는 CSV")
                    Divider().opacity(0.35)
                    quickStartRow(number: "2", title: "시험 보기", subtitle: "힌트 후 다시 제출")
                    Divider().opacity(0.35)
                    quickStartRow(number: "3", title: "오답 복습", subtitle: "틀린 문제만 다시")
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(screenTheme.cardFill.opacity(0.82))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(screenTheme.cardStroke, lineWidth: 1)
                        )
                )
            } else {
                HStack(spacing: 16) {
                    quickStartCard(title: "1. 세트 만들기", value: "세트 관리", subtitle: "직접 입력 또는 CSV")
                    quickStartCard(title: "2. 시험 보기", value: "시험", subtitle: "힌트 후 다시 제출")
                    quickStartCard(title: "3. 오답 복습", value: "오답노트", subtitle: "틀린 문제만 다시")
                }
            }
        }
    }

    private var recentSetsSection: some View {
        VStack(alignment: .leading, spacing: isCompactLayout ? 12 : 16) {
            sectionHeader("최근 세트", subtitle: isCompactLayout ? "바로 이어서 시작해요." : nil)

            ForEach(store.studySets.prefix(4)) { set in
                Group {
                    if isCompactLayout {
                        Button {
                            startQuiz(with: set)
                        } label: {
                            compactRecentSetRow(for: set)
                        }
                        .buttonStyle(.plain)
                        .disabled(set.cards.isEmpty)
                        .platformHelp("\(set.title) 세트로 시험을 시작합니다.")
                    } else {
                        HStack(spacing: 18) {
                            recentSetSummary(for: set)

                            Spacer()

                            Button("시험 시작") {
                                startQuiz(with: set)
                            }
                            .buttonStyle(PeachSecondaryButtonStyle())
                            .disabled(set.cards.isEmpty)
                            .platformHelp("\(set.title) 세트로 시험을 시작합니다.")
                        }
                        .peachCard()
                    }
                }
            }
        }
    }

    private var mistakeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("바로 이어서 복습하기")
                .font((isCompactLayout ? Font.headline : Font.title2).weight(.bold))
                .foregroundStyle(PeachTheme.text)

            if isCompactLayout {
                VStack(alignment: .leading, spacing: 12) {
                    mistakeSummary
                    Button("오답 재시험 시작") {
                        let cards = store.reviewCards()
                        guard !cards.isEmpty else { return }
                        quizRunner.startMistakeReview(
                            title: "전체 오답 재시험",
                            setID: nil,
                            cards: cards,
                            settings: store.settings
                        )
                        onStartQuiz()
                    }
                    .buttonStyle(PeachPrimaryButtonStyle())
                    .platformHelp("최근 오답 카드만 다시 출제해 복습합니다.")
                }
                .peachCard()
            } else {
                HStack {
                    mistakeSummary

                    Spacer()

                    Button("오답 재시험 시작") {
                        let cards = store.reviewCards()
                        guard !cards.isEmpty else { return }
                        quizRunner.startMistakeReview(
                            title: "전체 오답 재시험",
                            setID: nil,
                            cards: cards,
                            settings: store.settings
                        )
                        onStartQuiz()
                    }
                    .buttonStyle(PeachPrimaryButtonStyle())
                    .platformHelp("최근 오답 카드만 다시 출제해 복습합니다.")
                }
                .peachCard()
            }
        }
    }

    private var metricsSection: some View {
        Group {
            if isCompactLayout {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        compactMetric(title: "세트", value: "\(store.studySets.count)")
                        compactMetric(title: "문항", value: "\(totalCards)")
                        compactMetric(title: "정확도", value: "\(Int((averageAccuracy * 100).rounded()))%")
                    }

                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            compactMetric(title: "세트", value: "\(store.studySets.count)")
                            compactMetric(title: "문항", value: "\(totalCards)")
                        }
                        compactMetric(title: "정확도", value: "\(Int((averageAccuracy * 100).rounded()))%")
                    }
                }
            } else {
                HStack(spacing: 16) {
                    MetricCard(
                        title: "전체 세트",
                        value: "\(store.studySets.count)",
                        subtitle: "직접 입력과 CSV 가져오기를 함께 지원"
                    )
                    MetricCard(
                        title: "전체 문항",
                        value: "\(totalCards)",
                        subtitle: "단어 뜻쓰기와 파싱 문제를 한 곳에서 관리"
                    )
                    MetricCard(
                        title: "평균 정확도",
                        value: "\(Int((averageAccuracy * 100).rounded()))%",
                        subtitle: "적응형 채점과 힌트 사용 기록을 반영"
                    )
                }
            }
        }
    }

    private func sectionHeader(_ title: String, subtitle: String? = nil) -> some View {
        HStack(alignment: .lastTextBaseline) {
            Text(title)
                .font((isCompactLayout ? Font.headline : Font.title2).weight(.bold))
                .foregroundStyle(PeachTheme.text)

            if let subtitle {
                Text(subtitle)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(PeachTheme.softText)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
    }

    private func quickStartCard(title: String, value: String, subtitle: String) -> some View {
        MetricCard(title: title, value: value, subtitle: subtitle)
    }

    private func quickStartRow(number: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(screenTheme.deepAccent))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(PeachTheme.softText)
            }

            Spacer()
        }
    }

    private func compactMetric(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PeachTheme.softText)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(PeachTheme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(screenTheme.secondaryButtonFill.opacity(0.92))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    private func compactRecentSetRow(for set: StudySet) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(set.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PeachTheme.text)

                Text(set.overview.isEmpty ? "설명이 없는 세트" : set.overview)
                    .font(.caption)
                    .foregroundStyle(PeachTheme.softText)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 5) {
                Text("\(set.cardCount)문항")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Text("숙달 \(set.masteredCardCount)개")
                    .font(.caption)
                    .foregroundStyle(PeachTheme.softText)
            }

            Image(systemName: set.cards.isEmpty ? "plus" : "play.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(
                    Circle()
                        .fill(set.cards.isEmpty ? PeachTheme.softText.opacity(0.35) : screenTheme.deepAccent)
                )
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(screenTheme.cardFill.opacity(0.88))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    private func recentSetSummary(for set: StudySet) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(set.title)
                    .font(isCompactLayout ? .subheadline.weight(.bold) : .headline)
                    .foregroundStyle(PeachTheme.text)

                Text(set.overview.isEmpty ? "설명이 없는 세트" : set.overview)
                    .font(isCompactLayout ? .caption : .subheadline)
                    .foregroundStyle(PeachTheme.softText)
                    .lineLimit(isCompactLayout ? 1 : 2)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Text("\(set.cardCount)문항")
                    .font(isCompactLayout ? .subheadline.weight(.bold) : .headline)
                    .foregroundStyle(PeachTheme.text)
                Text("숙달 \(set.masteredCardCount)개")
                    .font(.footnote)
                    .foregroundStyle(PeachTheme.softText)
            }
        }
    }

    private var mistakeSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("오답노트에 \(store.latestMistakes().count)개의 핵심 문항이 남아 있어요.")
                .font(.headline)
                .foregroundStyle(PeachTheme.text)
            Text("가장 최근에 틀린 카드만 추려서 다시 시험할 수 있습니다.")
                .font(.subheadline)
                .foregroundStyle(PeachTheme.softText)
        }
    }

    private func startQuiz(with set: StudySet) {
        quizRunner.start(set: set, settings: store.settings)
        onStartQuiz()
    }
}
