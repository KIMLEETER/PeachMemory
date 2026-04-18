import Foundation

enum CardType: String, Codable, CaseIterable, Identifiable {
    case wordMeaning
    case parsing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wordMeaning:
            return "단어 -> 뜻"
        case .parsing:
            return "파싱"
        }
    }

    var shortTitle: String {
        switch self {
        case .wordMeaning:
            return "단어"
        case .parsing:
            return "파싱"
        }
    }

    var examplePrompt: String {
        switch self {
        case .wordMeaning:
            return "abandon"
        case .parsing:
            return "No sooner had I arrived than it began to rain."
        }
    }

    var exampleAnswer: String {
        switch self {
        case .wordMeaning:
            return "버리다|포기하다"
        case .parsing:
            return "도착하자마자 비가 오기 시작했다"
        }
    }

    var exampleHint: String {
        switch self {
        case .wordMeaning:
            return "a로 시작, '포기하다' 계열"
        case .parsing:
            return "no sooner A than B = A하자마자 B하다"
        }
    }

    var exampleNote: String {
        switch self {
        case .wordMeaning:
            return "유의어 give up"
        case .parsing:
            return "도치구문"
        }
    }
}

enum MasteryBand: String, Codable, CaseIterable, Identifiable {
    case beginner
    case developing
    case mastered

    var id: String { rawValue }

    var title: String {
        switch self {
        case .beginner:
            return "초기 학습"
        case .developing:
            return "안정화 중"
        case .mastered:
            return "숙달"
        }
    }
}

struct CardProgress: Codable, Hashable {
    var attempts: Int = 0
    var correctCount: Int = 0
    var currentStreak: Int = 0
    var hintUses: Int = 0
    var lastPracticedAt: Date?

    var correctRate: Double {
        guard attempts > 0 else { return 0 }
        return Double(correctCount) / Double(attempts)
    }

    var masteryBand: MasteryBand {
        if attempts < 3 || correctRate < 0.45 {
            return .beginner
        }
        if correctRate < 0.8 {
            return .developing
        }
        return .mastered
    }

    mutating func registerAttempt(correct: Bool, usedHint: Bool) {
        attempts += 1
        if correct {
            correctCount += 1
            currentStreak += 1
        } else {
            currentStreak = 0
        }
        if usedHint {
            hintUses += 1
        }
        lastPracticedAt = .now
    }
}

struct StudyCard: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var type: CardType = .wordMeaning
    var prompt: String = ""
    var acceptedAnswers: [String] = []
    var gradingKeywords: [String] = []
    var hint: String = ""
    var note: String = ""
    var tags: [String] = []
    var progress: CardProgress = .init()
    var createdAt: Date = .now
    var updatedAt: Date = .now

    var primaryAnswer: String {
        normalizedAnswers.first ?? ""
    }

    var normalizedAnswers: [String] {
        acceptedAnswers
            .map(\.trimmed)
            .filter { !$0.isEmpty }
    }

    var normalizedKeywords: [String] {
        gradingKeywords
            .map(\.trimmed)
            .filter { !$0.isEmpty }
    }

    var isValid: Bool {
        !prompt.trimmed.isEmpty && !normalizedAnswers.isEmpty
    }

    mutating func touch() {
        updatedAt = .now
    }

    static var empty: StudyCard {
        StudyCard(
            id: UUID(),
            type: .wordMeaning,
            prompt: "",
            acceptedAnswers: [],
            gradingKeywords: [],
            hint: "",
            note: "",
            tags: [],
            progress: .init(),
            createdAt: .now,
            updatedAt: .now
        )
    }
}

struct StudySet: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var overview: String
    var cards: [StudyCard]
    var createdAt: Date = .now
    var updatedAt: Date = .now
    var lastPracticedAt: Date?

    var cardCount: Int {
        cards.count
    }

    var averageCorrectRate: Double {
        guard !cards.isEmpty else { return 0 }
        let total = cards.reduce(0) { partial, card in
            partial + card.progress.correctRate
        }
        return total / Double(cards.count)
    }

    var masteredCardCount: Int {
        cards.filter { $0.progress.masteryBand == .mastered }.count
    }

    mutating func touch() {
        updatedAt = .now
    }

    static var samples: [StudySet] {
        [
            StudySet(
                title: "영단어 기본 예시",
                overview: "단어를 보고 뜻을 쓰는 기본 세트입니다.",
                cards: [
                    StudyCard(
                        type: .wordMeaning,
                        prompt: "abandon",
                        acceptedAnswers: ["버리다", "포기하다"],
                        gradingKeywords: ["버리다", "포기"],
                        hint: "a로 시작, '포기하다' 계열",
                        note: "문맥에 따라 버리다/포기하다 둘 다 가능",
                        tags: ["수능", "빈출"]
                    ),
                    StudyCard(
                        type: .wordMeaning,
                        prompt: "brief",
                        acceptedAnswers: ["짧은", "간단한"],
                        gradingKeywords: ["짧", "간단"],
                        hint: "b로 시작, 길지 않은 상태",
                        note: "a brief summary = 간단한 요약",
                        tags: ["형용사"]
                    )
                ]
            ),
            StudySet(
                title: "구문 파싱 예시",
                overview: "파싱/해석 중심으로 답을 적는 연습 세트입니다.",
                cards: [
                    StudyCard(
                        type: .parsing,
                        prompt: "No sooner had I arrived than it began to rain.",
                        acceptedAnswers: ["도착하자마자 비가 오기 시작했다"],
                        gradingKeywords: ["도착하자마자", "비", "시작"],
                        hint: "A하자마자 B하다 형태의 도치 구문",
                        note: "no sooner A than B",
                        tags: ["도치", "구문"]
                    )
                ]
            )
        ]
    }
}

struct MistakeEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var setID: UUID?
    var setTitle: String
    var cardSnapshot: StudyCard
    var submittedAnswer: String
    var createdAt: Date = .now
}

struct AppSnapshot: Codable {
    var studySets: [StudySet]
    var settings: QuizSettings
    var mistakes: [MistakeEntry]
}
