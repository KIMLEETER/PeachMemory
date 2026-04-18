import Foundation

enum AnswerGrader {
    static func evaluate(
        input: String,
        against card: StudyCard,
        settings: QuizSettings
    ) -> GradingOutcome {
        let effectiveStrictness = effectiveStrictness(for: card, requested: settings.strictness)
        let trimmedInput = input.trimmed

        for answer in card.normalizedAnswers {
            if matches(
                input: trimmedInput,
                answer: answer,
                strictness: effectiveStrictness,
                settings: settings
            ) {
                return GradingOutcome(
                    verdict: .correct,
                    matchedAnswer: answer,
                    effectiveStrictness: effectiveStrictness
                )
            }
        }

        let keywordResult = evaluateKeywords(input: trimmedInput, card: card)
        if keywordResult.isStrongMatch {
            return GradingOutcome(
                verdict: .correct,
                matchedAnswer: card.primaryAnswer,
                effectiveStrictness: effectiveStrictness,
                matchedKeywords: keywordResult.matched,
                missingKeywords: keywordResult.missing
            )
        }

        let similarity = bestSimilarityScore(input: trimmedInput, answers: card.normalizedAnswers)
        if shouldSuggestReview(similarity: similarity, keywordResult: keywordResult) {
            return GradingOutcome(
                verdict: .reviewSuggested,
                matchedAnswer: card.primaryAnswer,
                effectiveStrictness: effectiveStrictness,
                matchedKeywords: keywordResult.matched,
                missingKeywords: keywordResult.missing,
                reviewReason: reviewReason(similarity: similarity, keywordResult: keywordResult)
            )
        }

        return GradingOutcome(
            verdict: .incorrect,
            matchedAnswer: nil,
            effectiveStrictness: effectiveStrictness,
            matchedKeywords: keywordResult.matched,
            missingKeywords: keywordResult.missing
        )
    }

    static func effectiveStrictness(for card: StudyCard, requested: MatchStrictness) -> MatchStrictness {
        guard requested == .adaptive else {
            return requested
        }

        switch card.progress.masteryBand {
        case .beginner:
            return .forgiving
        case .developing:
            return .standard
        case .mastered:
            return .exact
        }
    }

    private static func matches(
        input: String,
        answer: String,
        strictness: MatchStrictness,
        settings: QuizSettings
    ) -> Bool {
        let usesCaseFold = settings.ignoreCase || strictness != .exact
        let usesWhitespaceFold = settings.ignoreWhitespace || strictness != .exact
        let usesPunctuationFold = settings.ignorePunctuation || strictness == .forgiving

        let normalizedInput = normalize(
            input,
            ignoreCase: usesCaseFold,
            ignoreWhitespace: usesWhitespaceFold,
            ignorePunctuation: usesPunctuationFold
        )
        let normalizedAnswer = normalize(
            answer,
            ignoreCase: usesCaseFold,
            ignoreWhitespace: usesWhitespaceFold,
            ignorePunctuation: usesPunctuationFold
        )

        if normalizedInput == normalizedAnswer {
            return true
        }

        guard strictness == .forgiving else {
            return false
        }

        let similarity = similarityScore(between: normalizedInput, and: normalizedAnswer)
        return similarity >= forgivingThreshold(for: normalizedAnswer.count)
    }

    private static func evaluateKeywords(input: String, card: StudyCard) -> KeywordResult {
        let keywords = card.normalizedKeywords
        guard !keywords.isEmpty else {
            return KeywordResult(matched: [], missing: [], total: 0)
        }

        let normalizedInput = normalize(
            input,
            ignoreCase: true,
            ignoreWhitespace: false,
            ignorePunctuation: true
        )
        let inputTokens = Set(normalizedInput.split(whereSeparator: \.isWhitespace).map(String.init))

        var matched: [String] = []
        var missing: [String] = []

        for keyword in keywords {
            let normalizedKeyword = normalize(
                keyword,
                ignoreCase: true,
                ignoreWhitespace: false,
                ignorePunctuation: true
            )
            let keywordTokens = normalizedKeyword.split(whereSeparator: \.isWhitespace).map(String.init)

            let containsPhrase = normalizedInput.contains(normalizedKeyword)
            let containsAllTokens = keywordTokens.allSatisfy { inputTokens.contains($0) }

            if containsPhrase || containsAllTokens {
                matched.append(keyword)
            } else {
                missing.append(keyword)
            }
        }

        return KeywordResult(matched: matched, missing: missing, total: keywords.count)
    }

    private static func shouldSuggestReview(similarity: Double, keywordResult: KeywordResult) -> Bool {
        if keywordResult.total > 0 && keywordResult.matched.count > 0 {
            return true
        }

        return similarity >= 0.62
    }

    private static func reviewReason(similarity: Double, keywordResult: KeywordResult) -> String {
        if keywordResult.total > 0 && keywordResult.matched.count == keywordResult.total {
            return "핵심 키워드는 모두 맞았어요."
        }

        if keywordResult.total > 0 && keywordResult.matched.count > 0 {
            return "핵심 키워드는 일부 맞았어요."
        }

        if similarity >= 0.72 {
            return "정답 표현과 꽤 비슷해 보여요."
        }

        return "표현은 다르지만 유사 답안일 수 있어요."
    }

    private static func bestSimilarityScore(input: String, answers: [String]) -> Double {
        answers
            .map { answer in
                similarityScore(
                    between: normalize(input, ignoreCase: true, ignoreWhitespace: false, ignorePunctuation: true),
                    and: normalize(answer, ignoreCase: true, ignoreWhitespace: false, ignorePunctuation: true)
                )
            }
            .max() ?? 0
    }

    private static func similarityScore(between lhs: String, and rhs: String) -> Double {
        let lhsCollapsed = lhs.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        let rhsCollapsed = rhs.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)

        let charDistance = levenshtein(lhsCollapsed, rhsCollapsed)
        let charLength = max(lhsCollapsed.count, rhsCollapsed.count)
        let charSimilarity = charLength > 0 ? 1 - (Double(charDistance) / Double(charLength)) : 0

        let lhsWords = lhs.split(whereSeparator: \.isWhitespace).map(String.init)
        let rhsWords = rhs.split(whereSeparator: \.isWhitespace).map(String.init)
        let wordSimilarity: Double

        if !lhsWords.isEmpty, !rhsWords.isEmpty, (lhsWords.count > 1 || rhsWords.count > 1) {
            let lhsSet = Set(lhsWords)
            let rhsSet = Set(rhsWords)
            let overlap = lhsSet.intersection(rhsSet).count
            wordSimilarity = Double(overlap) / Double(max(lhsSet.count, rhsSet.count))
        } else {
            wordSimilarity = charSimilarity
        }

        return max(charSimilarity, (charSimilarity + wordSimilarity) / 2)
    }

    private static func forgivingThreshold(for length: Int) -> Double {
        if length <= 4 {
            return 0.75
        }
        if length <= 12 {
            return 0.84
        }
        return 0.88
    }

    private static func normalize(
        _ text: String,
        ignoreCase: Bool,
        ignoreWhitespace: Bool,
        ignorePunctuation: Bool
    ) -> String {
        var value = text.trimmed

        if ignoreCase {
            value = value.lowercased()
        }

        if ignorePunctuation {
            value = String(value.unicodeScalars.filter { scalar in
                CharacterSet.alphanumerics.contains(scalar) || CharacterSet.whitespacesAndNewlines.contains(scalar)
            })
        }

        if ignoreWhitespace {
            value = value.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        } else {
            value = value.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        }

        return value.trimmed
    }

    private static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let lhsChars = Array(lhs)
        let rhsChars = Array(rhs)

        if lhsChars.isEmpty { return rhsChars.count }
        if rhsChars.isEmpty { return lhsChars.count }

        var previous = Array(0...rhsChars.count)

        for (leftIndex, leftChar) in lhsChars.enumerated() {
            var current = [leftIndex + 1]

            for (rightIndex, rightChar) in rhsChars.enumerated() {
                let insertion = current[rightIndex] + 1
                let deletion = previous[rightIndex + 1] + 1
                let substitution = previous[rightIndex] + (leftChar == rightChar ? 0 : 1)
                current.append(min(insertion, deletion, substitution))
            }

            previous = current
        }

        return previous[rhsChars.count]
    }
}

private struct KeywordResult: Equatable {
    var matched: [String]
    var missing: [String]
    var total: Int

    var isStrongMatch: Bool {
        total > 0 && matched.count == total
    }
}
