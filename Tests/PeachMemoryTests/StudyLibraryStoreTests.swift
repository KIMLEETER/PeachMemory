#if canImport(Testing)
import Foundation
import Testing
@testable import PeachMemory

@MainActor
@Test
func smartPreviewAcceptsKoreanHeadersAndReportsSkippedRows() throws {
    let store = StudyLibraryStore(storageURL: temporaryStorageURL())
    let text = """
    세트명,단어,뜻,힌트
    라틴어,amo,사랑하다,동사
    라틴어,video,,보다 계열
    """

    let preview = try store.previewImport(fromText: text, sourceName: "붙여넣기")

    #expect(preview.sets.count == 1)
    #expect(preview.totalCardCount == 1)
    #expect(preview.sets.first?.title == "라틴어")
    #expect(preview.issues.count == 1)
    #expect(preview.issues.first?.rowNumber == 3)
}

@MainActor
@Test
func commitPreviewAddsImportedSet() throws {
    let store = StudyLibraryStore(storageURL: temporaryStorageURL())
    let preview = try store.previewImport(
        fromText: """
        라틴어,amo,사랑하다
        라틴어,video,보다
        """,
        sourceName: "붙여넣기"
    )

    let imported = try store.commitImportPreview(preview)

    #expect(imported.count == 1)
    #expect(imported.first?.cardCount == 2)
    #expect(store.studySets.first?.title == "라틴어")
}

@MainActor
@Test
func corruptStorageIsMovedAside() {
    let url = temporaryStorageURL()
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data("not json".utf8).write(to: url)

    let store = StudyLibraryStore(storageURL: url)

    #expect(store.storageRecoveryNotice != nil)
    #expect(!FileManager.default.fileExists(atPath: url.path))
}

private func temporaryStorageURL() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
        .appendingPathComponent("library.json")
}
#endif
