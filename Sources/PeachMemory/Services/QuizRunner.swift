import Combine
import Foundation

@MainActor
final class QuizRunner: ObservableObject {
    struct Session {
        var id: UUID = UUID()
        var setID: UUID?
        var setTitle: String
        var cards: [StudyCard]
        var settings: QuizSettings
        var currentIndex: Int = 0
        var answerText: String = ""
        var feedback: QuizFeedback = .idle
        var usedHintForCurrentCard: Bool = false
        var results: [QuizQuestionResult] = []
        var sourceTitle: String
        var isFinished: Bool = false

        var currentCard: StudyCard {
            cards[currentIndex]
        }

        var progressText: String {
            "\(min(currentIndex + 1, cards.count)) / \(cards.count)"
        }
    }

    @Published private(set) var session: Session?
    @Published private(set) var completedSummary: QuizSummary?

    func start(
        set: StudySet,
        settings: QuizSettings,
        cards overrideCards: [StudyCard]? = nil,
        sourceTitle: String? = nil,
        questionLimit: Int? = nil
    ) {
        var cards = overrideCards ?? set.cards
        if settings.randomizeQuestions {
            cards.shuffle()
        }
        if let questionLimit {
            cards = Array(cards.prefix(max(1, min(questionLimit, cards.count))))
        }

        session = Session(
            setID: set.id,
            setTitle: set.title,
            cards: cards,
            settings: settings,
            sourceTitle: sourceTitle ?? set.title
        )
        completedSummary = nil
    }

    func startMistakeReview(title: String, setID: UUID?, cards: [StudyCard], settings: QuizSettings) {
        var reviewCards = cards
        if settings.randomizeQuestions {
            reviewCards.shuffle()
        }

        session = Session(
            setID: setID,
            setTitle: title,
            cards: reviewCards,
            settings: settings,
            sourceTitle: "오답 재시험"
        )
        completedSummary = nil
    }

    func updateAnswer(_ newValue: String) {
        guard var session else { return }
        session.answerText = newValue
        self.session = session
    }

    func submitCurrentAnswer() {
        guard var session, !session.isFinished else { return }
        guard !session.feedback.isFinal else { return }

        let outcome = AnswerGrader.evaluate(
            input: session.answerText,
            against: session.currentCard,
            settings: session.settings
        )

        if outcome.verdict == .correct {
            finalizeCurrentQuestion(
                session: &session,
                isCorrect: true,
                matchedAnswer: outcome.matchedAnswer ?? session.currentCard.primaryAnswer
            )
            self.session = session
            return
        }

        if session.settings.showHintOnFirstMiss && !session.usedHintForCurrentCard {
            session.usedHintForCurrentCard = true
            session.feedback = .hint(makeHint(for: session.currentCard))
            self.session = session
            return
        }

        if outcome.verdict == .reviewSuggested {
            session.feedback = .reviewSuggested(
                expectedAnswer: outcome.matchedAnswer ?? session.currentCard.primaryAnswer,
                reason: outcome.reviewReason ?? "유사 답안일 수 있어요.",
                matchedKeywords: outcome.matchedKeywords,
                missingKeywords: outcome.missingKeywords
            )
            self.session = session
            return
        }

        finalizeCurrentQuestion(
            session: &session,
            isCorrect: false,
            matchedAnswer: session.currentCard.primaryAnswer
        )
        self.session = session
    }

    func acceptReviewSuggestion() {
        guard var session else { return }
        guard case .reviewSuggested(let expectedAnswer, _, _, _) = session.feedback else { return }

        finalizeCurrentQuestion(
            session: &session,
            isCorrect: true,
            matchedAnswer: expectedAnswer
        )
        self.session = session
    }

    func rejectReviewSuggestion() {
        guard var session else { return }
        guard case .reviewSuggested(let expectedAnswer, _, _, _) = session.feedback else { return }

        finalizeCurrentQuestion(
            session: &session,
            isCorrect: false,
            matchedAnswer: expectedAnswer
        )
        self.session = session
    }

    func advance() {
        guard var session else { return }
        guard session.feedback.isFinal else { return }
        guard !session.isFinished else { return }

        session.currentIndex += 1
        session.answerText = ""
        session.feedback = .idle
        session.usedHintForCurrentCard = false
        self.session = session
    }

    func endSession() {
        session = nil
        completedSummary = nil
    }

    private func finalizeCurrentQuestion(
        session: inout Session,
        isCorrect: Bool,
        matchedAnswer: String
    ) {
        let scoreCredit = isCorrect
            ? (session.usedHintForCurrentCard ? session.settings.hintedAnswerCredit : 1)
            : 0

        if isCorrect {
            session.feedback = .correct(
                usedHint: session.usedHintForCurrentCard,
                matchedAnswer: matchedAnswer
            )
        } else {
            session.feedback = .incorrect(expectedAnswer: matchedAnswer)
        }

        session.results.append(
            QuizQuestionResult(
                setID: session.setID,
                setTitle: session.setTitle,
                card: session.currentCard,
                submittedAnswer: session.answerText.trimmed,
                isCorrect: isCorrect,
                usedHint: session.usedHintForCurrentCard,
                scoreCredit: scoreCredit
            )
        )

        if session.currentIndex == session.cards.count - 1 {
            session.isFinished = true
            completedSummary = QuizSummary(
                sessionID: session.id,
                setID: session.setID,
                setTitle: session.setTitle,
                results: session.results
            )
        }
    }

    private func makeHint(for card: StudyCard) -> String {
        let explicitHint = card.hint.trimmed
        if !explicitHint.isEmpty {
            return explicitHint
        }

        let answer = card.primaryAnswer
        guard !answer.isEmpty else {
            return "힌트가 아직 등록되지 않았어요."
        }

        let firstLetter = String(answer.prefix(1))
        return "\(firstLetter)로 시작 · 총 \(answer.count)글자"
    }
}
