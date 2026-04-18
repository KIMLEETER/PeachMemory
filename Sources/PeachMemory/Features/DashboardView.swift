import SwiftUI

struct DashboardView: View {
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection
                quickStartSection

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

                recentSetsSection

                if !store.mistakes.isEmpty {
                    mistakeSection
                }
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            greetingIndex = Int.random(in: 0..<greetings.count)
        }
    }

    private var heroSection: some View {
        VStack(spacing: 12) {
            Text(greetings[greetingIndex].0)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            Text(greetings[greetingIndex].1)
                .font(.title3.weight(.medium))
                .foregroundStyle(PeachTheme.softText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding(.vertical, 28)
    }

    private var quickStartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("처음 시작 순서")
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            HStack(spacing: 16) {
                MetricCard(
                    title: "1. 세트 만들기",
                    value: "세트 관리",
                    subtitle: "직접 입력 또는 CSV"
                )
                MetricCard(
                    title: "2. 시험 보기",
                    value: "시험",
                    subtitle: "힌트 후 다시 제출"
                )
                MetricCard(
                    title: "3. 오답 복습",
                    value: "오답노트",
                    subtitle: "틀린 문제만 다시"
                )
            }
        }
    }

    private var recentSetsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("최근 세트")
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            ForEach(store.studySets.prefix(4)) { set in
                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(set.title)
                            .font(.headline)
                            .foregroundStyle(PeachTheme.text)

                        Text(set.overview.isEmpty ? "설명이 없는 세트" : set.overview)
                            .font(.subheadline)
                            .foregroundStyle(PeachTheme.softText)
                            .lineLimit(2)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        Text("\(set.cardCount)문항")
                            .font(.headline)
                            .foregroundStyle(PeachTheme.text)
                        Text("숙달 \(set.masteredCardCount)개")
                            .font(.footnote)
                            .foregroundStyle(PeachTheme.softText)
                    }

                    Button("시험 시작") {
                        startQuiz(with: set)
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                    .disabled(set.cards.isEmpty)
                    .help("\(set.title) 세트로 시험을 시작합니다.")
                }
                .peachCard()
            }
        }
    }

    private var mistakeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("바로 이어서 복습하기")
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text("오답노트에 \(store.latestMistakes().count)개의 핵심 문항이 남아 있어요.")
                        .font(.headline)
                        .foregroundStyle(PeachTheme.text)
                    Text("가장 최근에 틀린 카드만 추려서 다시 시험할 수 있습니다.")
                        .font(.subheadline)
                        .foregroundStyle(PeachTheme.softText)
                }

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
                .help("최근 오답 카드만 다시 출제해 복습합니다.")
            }
            .peachCard()
        }
    }

    private func startQuiz(with set: StudySet) {
        quizRunner.start(set: set, settings: store.settings)
        onStartQuiz()
    }
}
