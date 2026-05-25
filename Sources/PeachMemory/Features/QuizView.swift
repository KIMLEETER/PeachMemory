#if os(macOS)
import AppKit
#endif
import SwiftUI

struct QuizView: View {
    private enum SummaryResultFilter: String, CaseIterable, Identifiable {
        case incorrectOnly
        case all

        var id: String { rawValue }

        var title: String {
            switch self {
            case .incorrectOnly:
                return "틀린 문제만"
            case .all:
                return "전체"
            }
        }
    }

    let isActive: Bool

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.usesNarrowLayout) private var usesNarrowLayout
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var quizRunner: QuizRunner

    @State private var selectedSetID: UUID?
    @State private var appliedSummaryID: UUID?
    @State private var keyMonitor: Any?
    @State private var showSummaryDetails = false
    @State private var summaryResultFilter: SummaryResultFilter = .incorrectOnly
    @State private var useQuestionLimit = false
    @State private var limitedQuestionCount = 20
    @FocusState private var answerIsFocused: Bool
    private let quickQuestionCounts = [3, 5, 10, 20]

    private var selectedStartSet: StudySet? {
        store.studySets.first { set in
            set.id == selectedSetID && !set.cards.isEmpty
        }
    }

    private var answerBinding: Binding<String> {
        Binding(
            get: { quizRunner.session?.answerText ?? "" },
            set: { newValue in
                #if os(iOS)
                if newValue.contains("\n") {
                    let cleanedAnswer = newValue
                        .replacingOccurrences(of: "\n", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    quizRunner.updateAnswer(cleanedAnswer)
                    if let session = quizRunner.session {
                        performPrimaryAction(for: session)
                    }
                    dismissAnswerKeyboard()
                } else {
                    quizRunner.updateAnswer(newValue)
                }
                #else
                quizRunner.updateAnswer(newValue)
                #endif
            }
        )
    }

    private var isCompactLayout: Bool {
        horizontalSizeClass == .compact || usesNarrowLayout
    }

    private var compactBottomPadding: CGFloat {
        if PlatformSupport.isTouchPlatform {
            return isActiveQuizInProgress ? 36 : 96
        }
        return 20
    }

    private var isActiveQuizInProgress: Bool {
        guard let session = quizRunner.session else { return false }
        return !session.cards.isEmpty && !session.isFinished
    }

    var body: some View {
        Group {
            if isCompactLayout {
                ScrollView {
                    quizContent
                        .padding(.top, 18)
                        .padding(.bottom, compactBottomPadding)
                }
                .peachScrollDismissesKeyboard()
            } else {
                quizContent
                    .padding(.top, 0)
                    .padding(.bottom, 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            screenTheme.backgroundGradient
                .ignoresSafeArea()
                .onTapGesture {
                    dismissAnswerKeyboard()
                }
        )
        .peachTabBarHidden(isActiveQuizInProgress)
        .onAppear {
            if isActive {
                installKeyboardMonitorIfNeeded()
            }
            if selectedSetID == nil {
                selectedSetID = store.studySets.first(where: { !$0.cards.isEmpty })?.id
            }
            syncQuestionLimit()
        }
        .onChange(of: isActive) { isNowActive in
            if isNowActive {
                installKeyboardMonitorIfNeeded()
            } else {
                removeKeyboardMonitor()
            }
        }
        .onChange(of: selectedSetID) { _ in
            syncQuestionLimit()
        }
        .onChange(of: quizRunner.completedSummary?.sessionID) { newValue in
            guard let summary = quizRunner.completedSummary else { return }
            guard appliedSummaryID != newValue else { return }
            store.apply(summary: summary)
            appliedSummaryID = newValue
            showSummaryDetails = false
            summaryResultFilter = .incorrectOnly
        }
        .onDisappear {
            removeKeyboardMonitor()
        }
    }

    private var quizContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("시험")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            if let session = quizRunner.session {
                if session.cards.isEmpty {
                    emptyState(
                        title: "출제할 카드가 없어요.",
                        subtitle: "세트 관리 탭에서 먼저 문항을 추가해 주세요."
                    )
                } else if session.isFinished, let summary = quizRunner.completedSummary {
                    summaryView(summary)
                } else {
                    activeQuizView(session)
                }
            } else {
                startView
            }
        }
    }

    private var startView: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("세트를 고르고 시작하세요.")
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            if store.studySets.allSatisfy(\.cards.isEmpty) {
                Text("카드를 추가하면 바로 시험을 볼 수 있어요.")
                    .foregroundStyle(PeachTheme.softText)
            } else {
                if isCompactLayout {
                    VStack(alignment: .leading, spacing: 12) {
                        setPicker
                        startQuizButton
                    }
                } else {
                    HStack(spacing: 16) {
                        setPicker
                        startQuizButton
                    }
                }

                if let selectedStartSet {
                    questionCountPicker(for: selectedStartSet)
                }
            }

            Text("채점 \(store.settings.strictness.title) · 힌트 \(store.settings.showHintOnFirstMiss ? "On" : "Off")")
                .font(.subheadline)
                .foregroundStyle(PeachTheme.softText)

            if !store.latestMistakes().isEmpty {
                Button("오답만 다시 시작") {
                    let cards = store.reviewCards()
                    quizRunner.startMistakeReview(
                        title: "전체 오답 재시험",
                        setID: nil,
                        cards: cards,
                        settings: store.settings
                    )
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("오답노트에 있는 카드만 다시 시험합니다.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .peachCard()
    }

    private func syncQuestionLimit() {
        guard let selectedStartSet else {
            useQuestionLimit = false
            limitedQuestionCount = 20
            return
        }

        guard selectedStartSet.cardCount > 0 else {
            useQuestionLimit = false
            limitedQuestionCount = 20
            return
        }

        limitedQuestionCount = min(max(limitedQuestionCount, 1), selectedStartSet.cardCount)
        if limitedQuestionCount >= selectedStartSet.cardCount {
            useQuestionLimit = false
        }
    }

    private func questionCountPicker(for set: StudySet) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("오늘은 몇 문제만 볼까요?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PeachTheme.text)

            HStack(spacing: 8) {
                ForEach(quickQuestionCounts.filter { $0 < set.cardCount }, id: \.self) { count in
                    questionCountButton(title: "\(count)", isSelected: useQuestionLimit && limitedQuestionCount == count) {
                        useQuestionLimit = true
                        limitedQuestionCount = count
                    }
                }

                questionCountButton(title: "전체", isSelected: !useQuestionLimit) {
                    useQuestionLimit = false
                    limitedQuestionCount = set.cardCount
                }
            }

            Text(useQuestionLimit ? "\(limitedQuestionCount)문제만 가볍게 시작해요." : "전체 \(set.cardCount)문제를 봅니다.")
                .font(.footnote)
                .foregroundStyle(PeachTheme.softText)
        }
    }

    @ViewBuilder
    private func questionCountButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        if isSelected {
            Button(title, action: action)
                .buttonStyle(PeachPrimaryButtonStyle())
        } else {
            Button(title, action: action)
                .buttonStyle(PeachSecondaryButtonStyle())
        }
    }

    private func activeQuizView(_ session: QuizRunner.Session) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text(session.setTitle)
                        .font(.title.weight(.bold))
                        .foregroundStyle(PeachTheme.text)
                    Text(session.sourceTitle)
                        .font(.subheadline)
                        .foregroundStyle(PeachTheme.softText)
                }

                Spacer()

                StatusBadge(
                    text: session.currentCard.progress.masteryBand.title,
                    tint: screenTheme.deepAccent
                )
            }

            ProgressView(
                value: Double(session.currentIndex + 1),
                total: Double(max(session.cards.count, 1))
            )
            .tint(screenTheme.deepAccent)

            HStack {
                Text("진행 \(session.progressText)")
                    .font(.headline)
                    .foregroundStyle(PeachTheme.text)
                Spacer()
                Text("현재 점수 \(session.results.reduce(0) { $0 + $1.scoreCredit }, specifier: "%.1f")")
                    .font(.headline)
                    .foregroundStyle(PeachTheme.text)
            }

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    StatusBadge(
                        text: session.currentCard.type.title,
                        tint: screenTheme.deepAccent
                    )
                    if !session.currentCard.tags.isEmpty {
                        Text(session.currentCard.tags.joined(separator: " · "))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(PeachTheme.softText)
                    }
                }

                Text(session.currentCard.prompt)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(PeachTheme.text)
                    .fixedSize(horizontal: false, vertical: true)

                TextEditor(text: answerBinding)
                    .font(.body)
                    .foregroundStyle(PeachTheme.text)
                    .tint(screenTheme.deepAccent)
                    .focused($answerIsFocused)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 150)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(screenTheme.secondaryButtonFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(screenTheme.cardStroke, lineWidth: 1)
                            )
                    )
                    .platformHelp("여기에 뜻이나 해석을 적습니다. 첫 제출 후 힌트를 본 뒤 다시 제출할 수 있어요.")

                feedbackPanel(
                    for: session.feedback,
                    note: session.currentCard.note,
                    submittedAnswer: session.answerText
                )

                quizActionButtons(for: session)
            }
            .peachCard()
        }
        .peachCard()
    }

    @ViewBuilder
    private func feedbackPanel(for feedback: QuizFeedback, note: String, submittedAnswer: String) -> some View {
        switch feedback {
        case .idle:
            EmptyView()
        case .hint(let hint):
            VStack(alignment: .leading, spacing: 8) {
                Text("힌트")
                    .font(.headline)
                    .foregroundStyle(screenTheme.deepAccent)
                Text(hint)
                    .foregroundStyle(PeachTheme.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(screenTheme.accentSoft.opacity(0.78))
            )
        case .correct(let usedHint, let matchedAnswer):
            VStack(alignment: .leading, spacing: 8) {
                Text(usedHint ? "정답 (힌트 사용)" : "정답")
                    .font(.headline)
                    .foregroundStyle(PeachTheme.success)
                Text("\(matchedAnswer)로 인정됐어요.")
                    .foregroundStyle(PeachTheme.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(PeachTheme.success.opacity(0.14))
            )
        case .reviewSuggested(let expectedAnswer, let reason, _, _):
            VStack(alignment: .leading, spacing: 8) {
                Text("거의 맞았어요")
                    .font(.headline)
                    .foregroundStyle(screenTheme.deepAccent)
                Text("\(reason) 정답으로 볼까요?")
                    .foregroundStyle(PeachTheme.text)
                Text("기준 답: \(expectedAnswer)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PeachTheme.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(screenTheme.accentSoft.opacity(0.72))
            )
        case .incorrect(let expectedAnswer):
            VStack(alignment: .leading, spacing: 8) {
                Text("오답")
                    .font(.headline)
                    .foregroundStyle(PeachTheme.danger)
                compactDiffBlock(
                    attributedText: AnswerDiff.submittedAttributedString(
                        submitted: submittedAnswer,
                        expected: expectedAnswer
                    )
                )
                Text("정답: \(expectedAnswer)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PeachTheme.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(PeachTheme.danger.opacity(0.14))
            )
        }
    }

    private func compactDiffBlock(attributedText: AttributedString) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("내 답")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PeachTheme.softText)
            Text(attributedText)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(screenTheme.secondaryButtonFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    private func summaryView(_ summary: QuizSummary) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text("시험 완료")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(PeachTheme.text)
                    Text(summary.setTitle)
                        .font(.title3)
                        .foregroundStyle(PeachTheme.softText)
                }
                Spacer()
                StatusBadge(
                    text: "점수 \(String(format: "%.1f", summary.totalScore)) / \(String(format: "%.1f", Double(summary.totalQuestions)))",
                    tint: screenTheme.deepAccent
                )
            }

            if isCompactLayout {
                compactSummaryMetrics(summary)
            } else {
                HStack(spacing: 16) {
                    summaryMetricCards(summary)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("문항별 결과")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(PeachTheme.text)
                    Spacer()
                    Button(showSummaryDetails ? "접기" : "결과 보기") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showSummaryDetails.toggle()
                        }
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                }

                if showSummaryDetails {
                    Picker("결과 필터", selection: $summaryResultFilter) {
                        ForEach(SummaryResultFilter.allCases) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                    .tint(screenTheme.deepAccent)

                    if filteredSummaryResults(for: summary).isEmpty {
                        Text("이번 시험은 모두 맞았어요.")
                            .font(.subheadline)
                            .foregroundStyle(PeachTheme.softText)
                    } else {
                        ForEach(filteredSummaryResults(for: summary)) { result in
                            HStack(alignment: .top, spacing: 12) {
                                Circle()
                                    .fill(result.isCorrect ? PeachTheme.success : PeachTheme.danger)
                                    .frame(width: 10, height: 10)
                                    .padding(.top, 7)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(result.card.prompt)
                                        .font(.headline)
                                        .foregroundStyle(PeachTheme.text)
                                    Text("입력: \(result.submittedAnswer.isEmpty ? "미입력" : result.submittedAnswer)")
                                        .font(.subheadline)
                                        .foregroundStyle(PeachTheme.softText)
                                    if !result.isCorrect {
                                        Text("정답: \(result.card.primaryAnswer)")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(PeachTheme.danger)
                                    }
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    }
                } else {
                    Text(summary.incorrectCount == 0 ? "이번 시험은 모두 맞았어요." : "기본은 요약만 보여 주고, 필요할 때만 문항별 결과를 펼칩니다.")
                        .font(.subheadline)
                        .foregroundStyle(PeachTheme.softText)
                }
            }
            .peachCard()

            if isCompactLayout {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        summaryActionButtons(summary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        summaryActionButtons(summary)
                    }
                }
            } else {
                HStack(spacing: 12) {
                    summaryActionButtons(summary)
                }
            }
        }
        .peachCard()
    }

    private var setPicker: some View {
        Picker("세트 선택", selection: $selectedSetID) {
            ForEach(store.studySets.filter { !$0.cards.isEmpty }) { set in
                Text("\(set.title) (\(set.cardCount)문항)")
                    .tag(Optional(set.id))
            }
        }
        .frame(maxWidth: 420)
        .tint(screenTheme.deepAccent)
    }

    private var startQuizButton: some View {
        Button("시험 시작") {
            guard let selectedSetID,
                  let set = store.studySets.first(where: { $0.id == selectedSetID }) else { return }
            let questionLimit = useQuestionLimit ? limitedQuestionCount : nil
            let sourceTitle = questionLimit.map { "선택 출제 · \($0)문항" }
            quizRunner.start(
                set: set,
                settings: store.settings,
                sourceTitle: sourceTitle,
                questionLimit: questionLimit
            )
        }
        .buttonStyle(PeachPrimaryButtonStyle())
        .disabled(selectedSetID == nil)
        .platformHelp("선택한 세트로 시험을 시작합니다.")
    }

    @ViewBuilder
    private func summaryMetricCards(_ summary: QuizSummary) -> some View {
        MetricCard(
            title: "정답",
            value: "\(summary.correctCount)",
            subtitle: "힌트 사용 정답도 포함"
        )
        MetricCard(
            title: "오답",
            value: "\(summary.incorrectCount)",
            subtitle: "오답노트에 자동 저장"
        )
        MetricCard(
            title: "정답률",
            value: "\(Int((Double(summary.correctCount) / Double(max(summary.totalQuestions, 1)) * 100).rounded()))%",
            subtitle: "설정한 채점 기준을 반영한 결과"
        )
    }

    private func compactSummaryMetrics(_ summary: QuizSummary) -> some View {
        HStack(spacing: 8) {
            compactSummaryMetric(title: "정답", value: "\(summary.correctCount)")
            compactSummaryMetric(title: "오답", value: "\(summary.incorrectCount)")
            compactSummaryMetric(
                title: "정답률",
                value: "\(Int((Double(summary.correctCount) / Double(max(summary.totalQuestions, 1)) * 100).rounded()))%"
            )
        }
    }

    private func compactSummaryMetric(title: String, value: String) -> some View {
        HStack(spacing: 7) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PeachTheme.softText)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(PeachTheme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(screenTheme.secondaryButtonFill)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    @ViewBuilder
    private func summaryActionButtons(_ summary: QuizSummary) -> some View {
        Button(isCompactLayout ? "다시 풀기" : "같은 세트 다시 풀기") {
            guard let setID = summary.setID,
                  let set = store.studySets.first(where: { $0.id == setID }) else { return }
            quizRunner.start(set: set, settings: store.settings)
        }
        .buttonStyle(PeachPrimaryButtonStyle())

        Button(isCompactLayout ? "오답만" : "이번 오답만 다시 풀기") {
            let missedCards = summary.results
                .filter { !$0.isCorrect }
                .map(\.card)
            guard !missedCards.isEmpty else { return }
            quizRunner.startMistakeReview(
                title: "\(summary.setTitle) 오답 재시험",
                setID: summary.setID,
                cards: missedCards,
                settings: store.settings
            )
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .disabled(summary.incorrectCount == 0)

        Button("끝내기") {
            quizRunner.endSession()
        }
        .buttonStyle(PeachSecondaryButtonStyle())
    }

    @ViewBuilder
    private func quizActionButtons(for session: QuizRunner.Session) -> some View {
        HStack(spacing: 12) {
            if case .reviewSuggested = session.feedback {
                Button("정답으로 볼게요") {
                    performPrimaryAction(for: session)
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .platformHelp("이 답안을 정답으로 인정합니다.")

                Button("오답으로 둘게요") {
                    performSecondaryAction(for: session)
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("이 답안을 오답으로 둡니다.")

                Button("세션 종료") {
                    performTertiaryAction(for: session)
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("현재 시험 세션을 종료하고 시작 화면으로 돌아갑니다.")
            } else {
                Button(buttonLabel(for: session.feedback)) {
                    performPrimaryAction(for: session)
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .disabled(submitDisabled(for: session))
                .platformHelp("현재 답안을 제출하거나, 결과를 본 뒤 다음 문제로 이동합니다.")

                Button("세션 종료") {
                    performSecondaryAction(for: session)
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("현재 시험 세션을 종료하고 시작 화면으로 돌아갑니다.")
            }
        }
    }

    private func performPrimaryAction(for session: QuizRunner.Session) {
        if case .reviewSuggested = session.feedback {
            quizRunner.acceptReviewSuggestion()
            return
        }

        if session.feedback.isFinal {
            quizRunner.advance()
            return
        }

        guard !submitDisabled(for: session) else { return }
        quizRunner.submitCurrentAnswer()
    }

    private func performSecondaryAction(for session: QuizRunner.Session) {
        if case .reviewSuggested = session.feedback {
            quizRunner.rejectReviewSuggestion()
            return
        }

        quizRunner.endSession()
    }

    private func performTertiaryAction(for session: QuizRunner.Session) {
        if case .reviewSuggested = session.feedback {
            quizRunner.endSession()
        }
    }

    private func dismissAnswerKeyboard() {
        answerIsFocused = false
    }

    private func installKeyboardMonitorIfNeeded() {
        #if os(macOS)
        guard keyMonitor == nil else { return }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyEvent(event)
        }
        #endif
    }

    private func removeKeyboardMonitor() {
        #if os(macOS)
        guard let keyMonitor else { return }
        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
        #else
        keyMonitor = nil
        #endif
    }

    #if os(macOS)
    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        guard let session = quizRunner.session, !session.isFinished else {
            return event
        }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if isPlainReturn(event, modifiers: modifiers) {
            if case .reviewSuggested = session.feedback {
                return event
            }

            performPrimaryAction(for: session)
            return nil
        }

        guard modifiers.isEmpty,
              let characters = event.charactersIgnoringModifiers else {
            return event
        }

        switch characters {
        case "1":
            guard session.feedback.isFinal || isReviewDecisionState(session.feedback) else {
                return event
            }
            performPrimaryAction(for: session)
            return nil
        case "2":
            guard session.feedback.isFinal || isReviewDecisionState(session.feedback) else {
                return event
            }
            performSecondaryAction(for: session)
            return nil
        case "3":
            guard isReviewDecisionState(session.feedback) else {
                return event
            }
            performTertiaryAction(for: session)
            return nil
        default:
            return event
        }
    }

    private func isPlainReturn(_ event: NSEvent, modifiers: NSEvent.ModifierFlags) -> Bool {
        let isReturnKey = event.keyCode == 36 || event.keyCode == 76
        let disallowedModifiers: NSEvent.ModifierFlags = [.shift, .option, .command, .control]
        return isReturnKey && modifiers.intersection(disallowedModifiers).isEmpty
    }
    #endif

    private func isReviewDecisionState(_ feedback: QuizFeedback) -> Bool {
        if case .reviewSuggested = feedback {
            return true
        }
        return false
    }

    private func filteredSummaryResults(for summary: QuizSummary) -> [QuizQuestionResult] {
        switch summaryResultFilter {
        case .incorrectOnly:
            return summary.results.filter { !$0.isCorrect }
        case .all:
            return summary.results
        }
    }

    private func submitDisabled(for session: QuizRunner.Session) -> Bool {
        if session.feedback.isFinal {
            return false
        }
        return session.answerText.trimmed.isEmpty
    }

    private func buttonLabel(for feedback: QuizFeedback) -> String {
        switch feedback {
        case .idle:
            return "제출"
        case .hint:
            return "다시 제출"
        case .reviewSuggested:
            return "검토 중"
        case .correct, .incorrect:
            return "다음 문제"
        }
    }

    private func emptyState(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)
            Text(subtitle)
                .foregroundStyle(PeachTheme.softText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .peachCard()
    }
}
