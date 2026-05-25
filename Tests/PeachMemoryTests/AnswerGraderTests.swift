#if canImport(Testing)
import Testing
@testable import PeachMemory

@Test
func exactAcceptedAnswerIsCorrect() {
    let card = StudyCard(
        type: .wordMeaning,
        prompt: "amo",
        acceptedAnswers: ["사랑하다"]
    )

    let outcome = AnswerGrader.evaluate(input: "사랑하다", against: card, settings: .recommended)

    #expect(outcome.verdict == .correct)
    #expect(outcome.matchedAnswer == "사랑하다")
}

@Test
func partialKeywordMatchAsksUserToReview() {
    let card = StudyCard(
        type: .wordMeaning,
        prompt: "amo",
        acceptedAnswers: ["사랑하다"],
        gradingKeywords: ["사랑", "동사"]
    )

    let outcome = AnswerGrader.evaluate(input: "사랑", against: card, settings: .recommended)

    #expect(outcome.verdict == .reviewSuggested)
    #expect(outcome.matchedKeywords == ["사랑"])
    #expect(outcome.missingKeywords == ["동사"])
}
#endif
