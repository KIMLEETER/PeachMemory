#if canImport(Testing)
import Testing
@testable import PeachMemory

@MainActor
@Test
func questionLimitCapsSessionCards() {
    let runner = QuizRunner()
    let set = StudySet(
        title: "테스트",
        overview: "",
        cards: [
            StudyCard(prompt: "a", acceptedAnswers: ["1"]),
            StudyCard(prompt: "b", acceptedAnswers: ["2"]),
            StudyCard(prompt: "c", acceptedAnswers: ["3"])
        ]
    )
    var settings = QuizSettings.recommended
    settings.randomizeQuestions = false

    runner.start(set: set, settings: settings, questionLimit: 2)

    #expect(runner.session?.cards.map(\.prompt) == ["a", "b"])
}

@MainActor
@Test
func firstMissShowsHintBeforeFinalIncorrect() {
    let runner = QuizRunner()
    let set = StudySet(
        title: "테스트",
        overview: "",
        cards: [
            StudyCard(prompt: "amo", acceptedAnswers: ["사랑하다"], hint: "사랑 계열")
        ]
    )
    var settings = QuizSettings.recommended
    settings.randomizeQuestions = false
    settings.showHintOnFirstMiss = true

    runner.start(set: set, settings: settings)
    runner.updateAnswer("모르겠음")
    runner.submitCurrentAnswer()

    guard case .hint(let hint) = runner.session?.feedback else {
        Issue.record("Expected a hint after the first miss.")
        return
    }
    #expect(hint == "사랑 계열")

    runner.submitCurrentAnswer()

    guard case .incorrect(let expectedAnswer) = runner.session?.feedback else {
        Issue.record("Expected final incorrect feedback after retry.")
        return
    }
    #expect(expectedAnswer == "사랑하다")
}
#endif
