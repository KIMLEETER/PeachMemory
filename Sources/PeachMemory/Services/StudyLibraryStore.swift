import Combine
import Foundation

@MainActor
final class StudyLibraryStore: ObservableObject {
    enum ImportError: LocalizedError {
        case emptyFile
        case missingHeader
        case missingRequiredColumns

        var errorDescription: String? {
            switch self {
            case .emptyFile:
                return "CSV 파일에 데이터가 없어요."
            case .missingHeader:
                return "CSV 첫 줄에 헤더가 필요해요."
            case .missingRequiredColumns:
                return "필수 컬럼은 set_title, card_type, prompt, accepted_answers 입니다."
            }
        }
    }

    @Published var studySets: [StudySet] = [] {
        didSet { persistIfReady() }
    }

    @Published var settings: QuizSettings = .init() {
        didSet { persistIfReady() }
    }

    @Published var mistakes: [MistakeEntry] = [] {
        didSet { persistIfReady() }
    }

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var isReadyToPersist = false

    init() {
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        load()
    }

    var storagePath: String {
        storageURL.path
    }

    func createSet() -> StudySet {
        let candidateTitle = uniqueTitle(basedOn: "새 암기 세트")
        let newSet = StudySet(
            title: candidateTitle,
            overview: "앱 안에서 직접 입력하거나 CSV로 가져온 문제를 담아두는 세트입니다.",
            cards: []
        )
        studySets.insert(newSet, at: 0)
        return newSet
    }

    func deleteSet(id: UUID) {
        studySets.removeAll { $0.id == id }
        mistakes.removeAll { $0.setID == id }
    }

    func addCard(_ card: StudyCard, to setID: UUID) {
        guard let index = studySets.firstIndex(where: { $0.id == setID }) else { return }

        var newCard = card
        newCard.touch()
        studySets[index].cards.append(newCard)
        studySets[index].touch()
    }

    func updateCard(_ card: StudyCard, in setID: UUID) {
        guard let setIndex = studySets.firstIndex(where: { $0.id == setID }) else { return }
        guard let cardIndex = studySets[setIndex].cards.firstIndex(where: { $0.id == card.id }) else { return }

        var updated = card
        updated.touch()
        studySets[setIndex].cards[cardIndex] = updated
        studySets[setIndex].touch()
    }

    func deleteCard(cardID: UUID, from setID: UUID) {
        guard let setIndex = studySets.firstIndex(where: { $0.id == setID }) else { return }
        studySets[setIndex].cards.removeAll { $0.id == cardID }
        studySets[setIndex].touch()
        mistakes.removeAll { mistake in
            mistake.setID == setID && mistake.cardSnapshot.id == cardID
        }
    }

    func importSets(from url: URL) throws -> [StudySet] {
        let text = try String(contentsOf: url, encoding: .utf8)
        let rows = CSVCodec.decode(text)

        guard !rows.isEmpty else {
            throw ImportError.emptyFile
        }

        let headers = rows[0].map { $0.trimmed.lowercased() }
        guard !headers.isEmpty else {
            throw ImportError.missingHeader
        }

        let required = ["set_title", "card_type", "prompt", "accepted_answers"]
        guard required.allSatisfy(headers.contains) else {
            throw ImportError.missingRequiredColumns
        }

        let columnIndex = Dictionary(uniqueKeysWithValues: headers.enumerated().map { ($0.element, $0.offset) })
        var grouped: [String: [StudyCard]] = [:]

        for row in rows.dropFirst() {
            guard let title = value(for: "set_title", in: row, with: columnIndex)?.trimmed, !title.isEmpty else {
                continue
            }

            let typeValue = value(for: "card_type", in: row, with: columnIndex)?.trimmed.lowercased() ?? CardType.wordMeaning.rawValue
            let type = CardType(rawValue: typeValue) ?? .wordMeaning
            let prompt = value(for: "prompt", in: row, with: columnIndex)?.trimmed ?? ""
            let answersText = value(for: "accepted_answers", in: row, with: columnIndex) ?? ""
            let keywordsText = value(for: "grading_keywords", in: row, with: columnIndex) ?? ""
            let hint = value(for: "hint", in: row, with: columnIndex)?.trimmed ?? ""
            let note = value(for: "note", in: row, with: columnIndex)?.trimmed ?? ""
            let tagsText = value(for: "tags", in: row, with: columnIndex) ?? ""

            let card = StudyCard(
                type: type,
                prompt: prompt,
                acceptedAnswers: answersText
                    .split(separator: "|")
                    .map { String($0).trimmed }
                    .filter { !$0.isEmpty },
                gradingKeywords: keywordsText
                    .split(separator: "|")
                    .map { String($0).trimmed }
                    .filter { !$0.isEmpty },
                hint: hint,
                note: note,
                tags: tagsText
                    .split(separator: "|")
                    .map { String($0).trimmed }
                    .filter { !$0.isEmpty }
            )

            guard card.isValid else {
                continue
            }

            grouped[title, default: []].append(card)
        }

        let importedSets = grouped
            .sorted { $0.key < $1.key }
            .map { title, cards in
                StudySet(
                    title: uniqueTitle(basedOn: title),
                    overview: "CSV로 가져온 세트",
                    cards: cards
                )
            }

        guard !importedSets.isEmpty else {
            throw ImportError.emptyFile
        }

        studySets.insert(contentsOf: importedSets, at: 0)
        return importedSets
    }

    func templateCSVText() -> String {
        let rows = [
            ["set_title", "card_type", "prompt", "accepted_answers", "grading_keywords", "hint", "note", "tags"],
            [
                "영단어 기본",
                CardType.wordMeaning.rawValue,
                CardType.wordMeaning.examplePrompt,
                CardType.wordMeaning.exampleAnswer,
                "버리다|포기",
                CardType.wordMeaning.exampleHint,
                CardType.wordMeaning.exampleNote,
                "수능|빈출"
            ],
            [
                "구문 파싱",
                CardType.parsing.rawValue,
                CardType.parsing.examplePrompt,
                CardType.parsing.exampleAnswer,
                "도착하자마자|비|시작",
                CardType.parsing.exampleHint,
                CardType.parsing.exampleNote,
                "구문|도치"
            ]
        ]

        return CSVCodec.encode(rows)
    }

    func csvText(for set: StudySet) -> String {
        let header = [["set_title", "card_type", "prompt", "accepted_answers", "grading_keywords", "hint", "note", "tags"]]
        let rows = set.cards.map { card in
            [
                set.title,
                card.type.rawValue,
                card.prompt,
                card.normalizedAnswers.joined(separator: "|"),
                card.normalizedKeywords.joined(separator: "|"),
                card.hint,
                card.note,
                card.tags.joined(separator: "|")
            ]
        }

        return CSVCodec.encode(header + rows)
    }

    func latestMistakes(for setID: UUID? = nil) -> [MistakeEntry] {
        var seenCardIDs: Set<UUID> = []
        var uniqueEntries: [MistakeEntry] = []

        for entry in mistakes {
            if let setID, entry.setID != setID {
                continue
            }
            if seenCardIDs.contains(entry.cardSnapshot.id) {
                continue
            }
            seenCardIDs.insert(entry.cardSnapshot.id)
            uniqueEntries.append(entry)
        }

        return uniqueEntries
    }

    func reviewCards(for setID: UUID? = nil) -> [StudyCard] {
        latestMistakes(for: setID).map(\.cardSnapshot)
    }

    func clearMistakes(for setID: UUID? = nil) {
        if let setID {
            mistakes.removeAll { $0.setID == setID }
        } else {
            mistakes.removeAll()
        }
    }

    func deleteMistake(id: UUID) {
        mistakes.removeAll { $0.id == id }
    }

    func apply(summary: QuizSummary) {
        guard let setID = summary.setID,
              let setIndex = studySets.firstIndex(where: { $0.id == setID }) else {
            return
        }

        for result in summary.results {
            if let cardIndex = studySets[setIndex].cards.firstIndex(where: { $0.id == result.card.id }) {
                studySets[setIndex].cards[cardIndex].progress.registerAttempt(
                    correct: result.isCorrect,
                    usedHint: result.usedHint
                )
                studySets[setIndex].cards[cardIndex].touch()
            }

            if result.isCorrect {
                mistakes.removeAll { mistake in
                    mistake.setID == setID && mistake.cardSnapshot.id == result.card.id
                }
            } else if settings.recordMistakes {
                mistakes.insert(
                    MistakeEntry(
                        setID: setID,
                        setTitle: summary.setTitle,
                        cardSnapshot: result.card,
                        submittedAnswer: result.submittedAnswer
                    ),
                    at: 0
                )
            }
        }

        studySets[setIndex].lastPracticedAt = .now
        studySets[setIndex].touch()
    }

    private func load() {
        defer { isReadyToPersist = true }

        do {
            let url = storageURL
            guard FileManager.default.fileExists(atPath: url.path) else {
                studySets = StudySet.samples
                settings = QuizSettings()
                mistakes = []
                persist()
                return
            }

            let data = try Data(contentsOf: url)
            let snapshot = try decoder.decode(AppSnapshot.self, from: data)
            studySets = snapshot.studySets
            settings = snapshot.settings
            mistakes = snapshot.mistakes
        } catch {
            studySets = StudySet.samples
            settings = QuizSettings()
            mistakes = []
            persist()
        }
    }

    private func persistIfReady() {
        guard isReadyToPersist else { return }
        persist()
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: storageURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let snapshot = AppSnapshot(
                studySets: studySets,
                settings: settings,
                mistakes: mistakes
            )
            let data = try encoder.encode(snapshot)
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            // Persistence failures should not crash the study session.
        }
    }

    private func uniqueTitle(basedOn base: String) -> String {
        let existing = Set(studySets.map(\.title))
        guard existing.contains(base) else {
            return base
        }

        var index = 2
        while existing.contains("\(base) \(index)") {
            index += 1
        }
        return "\(base) \(index)"
    }

    private func value(
        for key: String,
        in row: [String],
        with indexMap: [String: Int]
    ) -> String? {
        guard let index = indexMap[key], index < row.count else {
            return nil
        }
        return row[index]
    }

    private var storageURL: URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return baseURL
            .appendingPathComponent("PeachMemory", isDirectory: true)
            .appendingPathComponent("library.json")
    }
}
