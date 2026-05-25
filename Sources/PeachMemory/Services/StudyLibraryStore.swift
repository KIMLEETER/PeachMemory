import Combine
import Foundation

enum ImportIssueSeverity: String, Codable, Hashable {
    case warning
    case error
}

struct ImportIssue: Identifiable, Hashable {
    var id = UUID()
    var rowNumber: Int?
    var message: String
    var rawValues: [String]
    var severity: ImportIssueSeverity = .warning
}

struct ImportPreview: Hashable {
    var sourceName: String?
    var sets: [StudySet]
    var issues: [ImportIssue]

    var totalCardCount: Int {
        sets.reduce(0) { $0 + $1.cardCount }
    }

    var hasImportableContent: Bool {
        totalCardCount > 0
    }
}

private struct ImportColumnMap {
    var setTitle: Int?
    var cardType: Int?
    var prompt: Int?
    var acceptedAnswers: Int?
    var gradingKeywords: Int?
    var hint: Int?
    var note: Int?
    var tags: Int?
    var duplicates: [String] = []
    var usesHeader: Bool = true
}

@MainActor
final class StudyLibraryStore: ObservableObject {
    enum ImportError: LocalizedError {
        case emptyFile
        case missingHeader
        case missingRequiredColumns
        case duplicateColumns([String])
        case unreadableText
        case noImportableRows([ImportIssue])

        var errorDescription: String? {
            switch self {
            case .emptyFile:
                return "CSV 파일에 데이터가 없어요."
            case .missingHeader:
                return "CSV 첫 줄에 헤더가 필요해요."
            case .missingRequiredColumns:
                return "필수 컬럼은 set_title, card_type, prompt, accepted_answers 입니다."
            case .duplicateColumns(let columns):
                return "중복된 CSV 컬럼이 있어요: \(columns.joined(separator: ", "))"
            case .unreadableText:
                return "CSV 파일을 읽을 수 없어요. UTF-8 또는 UTF-16 형식인지 확인해 주세요."
            case .noImportableRows(let issues):
                if let firstIssue = issues.first {
                    return firstIssue.message
                }
                return "가져올 수 있는 문항이 없어요."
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

    @Published private(set) var storageRecoveryNotice: String?

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var isReadyToPersist = false
    private let storageURL: URL

    init(storageURL: URL? = nil) {
        self.storageURL = storageURL ?? Self.defaultStorageURL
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

    func splitSet(id: UUID, chunkSize: Int) -> [StudySet] {
        guard let setIndex = studySets.firstIndex(where: { $0.id == id }) else { return [] }

        let sourceSet = studySets[setIndex]
        let safeChunkSize = max(1, min(chunkSize, sourceSet.cards.count))
        guard sourceSet.cards.count > safeChunkSize else { return [] }

        let chunkCount = Int(ceil(Double(sourceSet.cards.count) / Double(safeChunkSize)))
        var newSets: [StudySet] = []

        for (offset, startIndex) in stride(from: 0, to: sourceSet.cards.count, by: safeChunkSize).enumerated() {
            let endIndex = min(startIndex + safeChunkSize, sourceSet.cards.count)
            let cards = sourceSet.cards[startIndex..<endIndex].map(clonedCardForDerivedSet)
            let title = uniqueTitle(basedOn: "\(sourceSet.title) \(offset + 1)/\(chunkCount)")
            let overview = sourceSet.overview.trimmed.isEmpty
                ? "원본 세트를 \(safeChunkSize)문항씩 나눈 분할 세트입니다."
                : "\(sourceSet.overview.trimmed)\n분할 세트 \(offset + 1)/\(chunkCount)"

            newSets.append(
                StudySet(
                    title: title,
                    overview: overview,
                    cards: cards
                )
            )
        }

        studySets.insert(contentsOf: newSets, at: min(setIndex + 1, studySets.count))
        return newSets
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
        let preview = try previewImport(from: url)
        return try commitImportPreview(preview)
    }

    func importSets(fromText text: String, sourceName: String? = nil) throws -> [StudySet] {
        let preview = try previewImport(fromText: text, sourceName: sourceName)
        return try commitImportPreview(preview)
    }

    func previewImport(from url: URL) throws -> ImportPreview {
        let text = try readImportText(from: url)
        return try previewImport(fromText: text, sourceName: url.deletingPathExtension().lastPathComponent)
    }

    func previewImport(fromText text: String, sourceName: String? = nil) throws -> ImportPreview {
        let rows = CSVCodec.decode(text)

        guard !rows.isEmpty else {
            throw ImportError.emptyFile
        }

        guard rows.contains(where: { row in row.contains { !$0.trimmed.isEmpty } }) else {
            throw ImportError.missingHeader
        }

        let columnMap = resolveImportColumns(for: rows)
        let dataRows = columnMap.usesHeader ? Array(rows.dropFirst()) : rows
        var issues = columnMap.duplicates.map {
            ImportIssue(rowNumber: 1, message: "같은 의미의 열이 중복되어 있어요: \($0)", rawValues: rows.first ?? [], severity: .error)
        }
        var grouped: [String: [StudyCard]] = [:]

        for (offset, row) in dataRows.enumerated() {
            let rowNumber = offset + (columnMap.usesHeader ? 2 : 1)
            guard row.contains(where: { !$0.trimmed.isEmpty }) else {
                continue
            }

            let fallbackSetTitle = sourceName?.trimmed.isEmpty == false ? sourceName!.trimmed : "가져온 세트"
            let title = value(at: columnMap.setTitle, in: row)?.trimmed
            let setTitle = title?.isEmpty == false ? title! : fallbackSetTitle
            let type = cardType(from: value(at: columnMap.cardType, in: row))
            let prompt = value(at: columnMap.prompt, in: row)?.trimmed ?? ""
            let answersText = value(at: columnMap.acceptedAnswers, in: row) ?? ""
            let keywordsText = value(at: columnMap.gradingKeywords, in: row) ?? ""
            let hint = value(at: columnMap.hint, in: row)?.trimmed ?? ""
            let note = value(at: columnMap.note, in: row)?.trimmed ?? ""
            let tagsText = value(at: columnMap.tags, in: row) ?? ""

            let card = StudyCard(
                type: type,
                prompt: prompt,
                acceptedAnswers: splitMultiValue(answersText),
                gradingKeywords: splitMultiValue(keywordsText),
                hint: hint,
                note: note,
                tags: splitMultiValue(tagsText)
            )

            guard card.isValid else {
                let missing = prompt.isEmpty ? "문항" : "정답"
                issues.append(
                    ImportIssue(
                        rowNumber: rowNumber,
                        message: "\(missing)이 비어 있어 건너뛰었어요.",
                        rawValues: row
                    )
                )
                continue
            }

            grouped[setTitle, default: []].append(card)
        }

        let previewSets = grouped
            .sorted { $0.key < $1.key }
            .map { title, cards in
                StudySet(
                    title: uniqueTitle(basedOn: title),
                    overview: sourceName.map { "가져오기 미리보기 · \($0)" } ?? "가져오기 미리보기",
                    cards: cards
                )
            }

        return ImportPreview(sourceName: sourceName, sets: previewSets, issues: issues)
    }

    func commitImportPreview(_ preview: ImportPreview) throws -> [StudySet] {
        guard preview.hasImportableContent else {
            throw ImportError.noImportableRows(preview.issues)
        }

        let importedSets = preview.sets.map { previewSet in
            StudySet(
                title: uniqueTitle(basedOn: previewSet.title),
                overview: preview.sourceName.map { "가져온 세트 · \($0)" } ?? "가져온 세트",
                cards: previewSet.cards.map(clonedCardForDerivedSet)
            )
        }

        studySets.insert(contentsOf: importedSets, at: 0)
        return importedSets
    }

    func templateCSVText() -> String {
        let rows = [templateHeaderRow, templateWordExampleRow, templateParsingExampleRow]

        return CSVCodec.encode(rows)
    }

    func emptyTemplateCSVText() -> String {
        CSVCodec.encode([templateHeaderRow])
    }

    private var templateHeaderRow: [String] {
        ["set_title", "card_type", "prompt", "accepted_answers", "grading_keywords", "hint", "note", "tags"]
    }

    private var templateWordExampleRow: [String] {
        [
            "영단어 기본",
            CardType.wordMeaning.rawValue,
            CardType.wordMeaning.examplePrompt,
            CardType.wordMeaning.exampleAnswer,
            "버리다|포기",
            CardType.wordMeaning.exampleHint,
            CardType.wordMeaning.exampleNote,
            "수능|빈출"
        ]
    }

    private var templateParsingExampleRow: [String] {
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
    }

    func csvText(for set: StudySet) -> String {
        csvText(for: [set])
    }

    func csvText(for sets: [StudySet]) -> String {
        let header = [templateHeaderRow]
        let rows = sets.flatMap { set in
            set.cards.map { card in
                csvRow(for: card, in: set)
            }
        }

        return CSVCodec.encode(header + rows)
    }

    private func csvRow(for card: StudyCard, in set: StudySet) -> [String] {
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
            recoverFromStorageLoadFailure(error)
            storageRecoveryNotice = "저장 파일을 읽지 못해 백업을 만들고 새로 시작했어요."
            studySets = StudySet.samples
            settings = QuizSettings()
            mistakes = []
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

    private func normalizedHeader(_ header: String) -> String {
        header
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .trimmed
            .lowercased()
    }

    private func resolveImportColumns(for rows: [[String]]) -> ImportColumnMap {
        let headers = rows.first?.map(normalizedHeader) ?? []
        let headerMap = headerColumnMap(from: headers)
        let hasUsefulHeader = headerMap.prompt != nil || headerMap.acceptedAnswers != nil || headerMap.setTitle != nil

        if hasUsefulHeader {
            return headerMap
        }

        let widestRowCount = rows.map(\.count).max() ?? 0
        if widestRowCount <= 2 {
            return ImportColumnMap(prompt: 0, acceptedAnswers: 1, usesHeader: false)
        }
        if widestRowCount == 3 {
            return ImportColumnMap(setTitle: 0, prompt: 1, acceptedAnswers: 2, usesHeader: false)
        }
        return ImportColumnMap(setTitle: 0, cardType: 1, prompt: 2, acceptedAnswers: 3, gradingKeywords: 4, hint: 5, note: 6, tags: 7, usesHeader: false)
    }

    private func headerColumnMap(from headers: [String]) -> ImportColumnMap {
        var columnMap = ImportColumnMap()
        var seenCanonicalNames: [String: String] = [:]

        for (index, header) in headers.enumerated() {
            guard let canonicalName = canonicalImportColumnName(for: header) else { continue }

            if let originalName = seenCanonicalNames[canonicalName] {
                columnMap.duplicates.append(originalName)
                continue
            }

            seenCanonicalNames[canonicalName] = header
            switch canonicalName {
            case "set_title":
                columnMap.setTitle = index
            case "card_type":
                columnMap.cardType = index
            case "prompt":
                columnMap.prompt = index
            case "accepted_answers":
                columnMap.acceptedAnswers = index
            case "grading_keywords":
                columnMap.gradingKeywords = index
            case "hint":
                columnMap.hint = index
            case "note":
                columnMap.note = index
            case "tags":
                columnMap.tags = index
            default:
                break
            }
        }

        return columnMap
    }

    private func canonicalImportColumnName(for header: String) -> String? {
        switch header {
        case "set_title", "set", "set name", "title", "세트", "세트명", "묶음":
            return "set_title"
        case "card_type", "type", "유형", "문항 유형", "카드 유형":
            return "card_type"
        case "prompt", "question", "word", "sentence", "문항", "문제", "단어", "원어", "문장":
            return "prompt"
        case "accepted_answers", "answer", "answers", "meaning", "translation", "뜻", "정답", "해석", "대표 해석":
            return "accepted_answers"
        case "grading_keywords", "keywords", "keyword", "키워드", "핵심 키워드", "채점 키워드":
            return "grading_keywords"
        case "hint", "힌트":
            return "hint"
        case "note", "memo", "메모", "보충", "설명":
            return "note"
        case "tags", "tag", "태그":
            return "tags"
        default:
            return nil
        }
    }

    private func value(at index: Int?, in row: [String]) -> String? {
        guard let index, index < row.count else {
            return nil
        }
        return row[index]
    }

    private func cardType(from rawValue: String?) -> CardType {
        let normalized = rawValue?.trimmed.lowercased() ?? ""
        switch normalized {
        case CardType.parsing.rawValue.lowercased(), "parse", "parsing", "sentence", "문장", "파싱", "구문":
            return .parsing
        default:
            return .wordMeaning
        }
    }

    private func splitMultiValue(_ text: String) -> [String] {
        text
            .split(whereSeparator: { character in
                character == "|" || character == "\n" || character == ";"
            })
            .map { String($0).trimmed }
            .filter { !$0.isEmpty }
    }

    private func buildColumnIndex(from headers: [String]) -> (map: [String: Int], duplicates: [String]) {
        var indexMap: [String: Int] = [:]
        var duplicates: Set<String> = []

        for (index, header) in headers.enumerated() {
            guard !header.isEmpty else { continue }

            if indexMap[header] != nil {
                duplicates.insert(header)
                continue
            }

            indexMap[header] = index
        }

        return (indexMap, duplicates.sorted())
    }

    private func clonedCardForDerivedSet(from card: StudyCard) -> StudyCard {
        var cloned = card
        cloned.id = UUID()
        cloned.createdAt = .now
        cloned.updatedAt = .now
        return cloned
    }

    private func readImportText(from url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let encodings: [String.Encoding] = [
            .utf8,
            .unicode,
            .utf16,
            .utf16LittleEndian,
            .utf16BigEndian,
            .utf32,
            .utf32LittleEndian,
            .utf32BigEndian
        ]

        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }

        throw ImportError.unreadableText
    }

    private func recoverFromStorageLoadFailure(_ error: Error) {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }

        let backupURL = storageURL
            .deletingLastPathComponent()
            .appendingPathComponent("library.failed-\(Self.backupTimestamp()).json")

        do {
            try FileManager.default.moveItem(at: storageURL, to: backupURL)
        } catch {
            // If backup fails, keep the original file untouched rather than deleting user data.
        }
    }

    private static func backupTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: .now)
    }

    private static var defaultStorageURL: URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return baseURL
            .appendingPathComponent("PeachMemory", isDirectory: true)
            .appendingPathComponent("library.json")
    }
}
