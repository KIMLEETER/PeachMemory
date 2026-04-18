import Foundation
import SwiftUI

enum MatchStrictness: String, Codable, CaseIterable, Identifiable {
    case exact
    case standard
    case forgiving
    case adaptive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .exact:
            return "엄격"
        case .standard:
            return "기본"
        case .forgiving:
            return "유연"
        case .adaptive:
            return "적응형"
        }
    }

    var summary: String {
        switch self {
        case .exact:
            return "설정한 규칙만 적용해 거의 그대로 채점"
        case .standard:
            return "대소문자/공백 위주의 기본 보정"
        case .forgiving:
            return "구두점과 가벼운 오타까지 넉넉하게 허용"
        case .adaptive:
            return "학습 정도에 따라 기준을 자동으로 조절"
        }
    }
}

struct QuizSettings: Codable, Hashable {
    var appearance: AppAppearance = .light
    var strictness: MatchStrictness = .adaptive
    var ignoreCase: Bool = true
    var ignoreWhitespace: Bool = true
    var ignorePunctuation: Bool = false
    var showHintOnFirstMiss: Bool = true
    var hintedAnswerCredit: Double = 0.7
    var randomizeQuestions: Bool = true
    var recordMistakes: Bool = true
}

extension QuizSettings {
    static let recommended = QuizSettings()
}

enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            return "시스템"
        case .light:
            return "라이트"
        case .dark:
            return "다크"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

enum GradingVerdict: Equatable {
    case correct
    case reviewSuggested
    case incorrect
}

struct GradingOutcome: Equatable {
    var verdict: GradingVerdict
    var matchedAnswer: String?
    var effectiveStrictness: MatchStrictness
    var matchedKeywords: [String] = []
    var missingKeywords: [String] = []
    var reviewReason: String?
}

enum QuizFeedback: Equatable {
    case idle
    case hint(String)
    case correct(usedHint: Bool, matchedAnswer: String)
    case reviewSuggested(expectedAnswer: String, reason: String, matchedKeywords: [String], missingKeywords: [String])
    case incorrect(expectedAnswer: String)

    var isFinal: Bool {
        switch self {
        case .correct, .incorrect:
            return true
        case .idle, .hint, .reviewSuggested:
            return false
        }
    }
}

struct QuizQuestionResult: Identifiable, Hashable {
    var id: UUID = UUID()
    var setID: UUID?
    var setTitle: String
    var card: StudyCard
    var submittedAnswer: String
    var isCorrect: Bool
    var usedHint: Bool
    var scoreCredit: Double
    var answeredAt: Date = .now
}

struct QuizSummary: Hashable {
    var sessionID: UUID
    var setID: UUID?
    var setTitle: String
    var results: [QuizQuestionResult]

    var totalQuestions: Int {
        results.count
    }

    var correctCount: Int {
        results.filter(\.isCorrect).count
    }

    var incorrectCount: Int {
        results.count - correctCount
    }

    var totalScore: Double {
        results.reduce(0) { partial, result in
            partial + result.scoreCredit
        }
    }
}
