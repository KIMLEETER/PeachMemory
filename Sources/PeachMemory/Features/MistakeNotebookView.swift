import SwiftUI

struct MistakeNotebookView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.usesNarrowLayout) private var usesNarrowLayout
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var quizRunner: QuizRunner

    let onStartQuiz: () -> Void

    @State private var selectedSetFilter: UUID?
    @State private var selectedEntryID: UUID?
    @State private var showClearConfirmation = false
    @State private var showDeleteEntryConfirmation = false

    private var filteredEntries: [MistakeEntry] {
        store.latestMistakes(for: selectedSetFilter)
    }

    private var selectedEntry: MistakeEntry? {
        filteredEntries.first(where: { $0.id == selectedEntryID })
    }

    private var isCompactLayout: Bool {
        horizontalSizeClass == .compact || usesNarrowLayout
    }

    private var compactBottomPadding: CGFloat {
        PlatformSupport.isTouchPlatform ? 96 : 20
    }

    var body: some View {
        Group {
            if isCompactLayout {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        sidebar
                        detailPanel
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.top, 18)
                    .padding(.bottom, compactBottomPadding)
                }
            } else {
                HStack(alignment: .top, spacing: 20) {
                    sidebar
                        .frame(minWidth: 320, maxWidth: 360)

                    detailPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(screenTheme.backgroundGradient.ignoresSafeArea())
        .onAppear {
            if selectedEntryID == nil {
                selectedEntryID = filteredEntries.first?.id
            }
        }
        .onChange(of: filteredEntries.map(\.id)) { _ in
            if !filteredEntries.contains(where: { $0.id == selectedEntryID }) {
                selectedEntryID = filteredEntries.first?.id
            }
        }
        .confirmationDialog(
            "오답 기록을 비울까요?",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("비우기", role: .destructive) {
                store.clearMistakes(for: selectedSetFilter)
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text(selectedSetFilter == nil ? "현재 보이는 전체 오답 기록이 삭제됩니다." : "현재 세트의 오답 기록이 삭제됩니다.")
        }
        .confirmationDialog(
            "이 오답 항목을 삭제할까요?",
            isPresented: $showDeleteEntryConfirmation,
            titleVisibility: .visible
        ) {
            Button("삭제", role: .destructive) {
                guard let selectedEntry else { return }
                store.deleteMistake(id: selectedEntry.id)
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("현재 선택한 오답 항목만 노트에서 제거합니다.")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("오답노트")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(PeachTheme.text)

            Picker("세트", selection: $selectedSetFilter) {
                Text("전체").tag(Optional<UUID>.none)
                ForEach(store.studySets.filter { !store.latestMistakes(for: $0.id).isEmpty }) { set in
                    Text(set.title).tag(Optional(set.id))
                }
            }

            if isCompactLayout {
                HStack(spacing: 10) {
                    mistakeSidebarActions
                }
            } else {
                HStack(spacing: 10) {
                    mistakeSidebarActions
                }
            }

            if filteredEntries.isEmpty {
                Text("아직 기록된 오답이 없어요.")
                    .foregroundStyle(PeachTheme.softText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                List(selection: $selectedEntryID) {
                    ForEach(filteredEntries) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.cardSnapshot.prompt)
                                .font(.headline)
                                .foregroundStyle(PeachTheme.text)
                                .lineLimit(2)
                            Text(entry.setTitle)
                                .font(.caption)
                                .foregroundStyle(PeachTheme.softText)
                        }
                        .padding(.vertical, 6)
                        .tag(entry.id)
                    }
                }
                .listStyle(.plain)
                .tint(screenTheme.deepAccent)
                .scrollContentBackground(.hidden)
                .background(screenTheme.cardFill)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .peachCard()
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let entry = selectedEntry {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(entry.cardSnapshot.prompt)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(PeachTheme.text)
                        Text(entry.setTitle)
                            .foregroundStyle(PeachTheme.softText)
                    }
                    Spacer()
                    StatusBadge(text: entry.cardSnapshot.type.title, tint: screenTheme.deepAccent)
                }

                VStack(alignment: .leading, spacing: 12) {
                    detailRow(title: "내가 적은 답", value: entry.submittedAnswer.isEmpty ? "미입력" : entry.submittedAnswer)
                    detailRow(title: "정답", value: entry.cardSnapshot.primaryAnswer)
                    detailRow(title: "힌트", value: entry.cardSnapshot.hint.isEmpty ? "등록된 힌트 없음" : entry.cardSnapshot.hint)
                    detailRow(title: "메모", value: entry.cardSnapshot.note.isEmpty ? "등록된 메모 없음" : entry.cardSnapshot.note)
                }
                .peachCard()

                if isCompactLayout {
                    HStack(spacing: 10) {
                        entryActionButtons
                    }
                } else {
                    HStack(spacing: 12) {
                        entryActionButtons
                    }
                }
            }
            .peachCard()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("오답노트가 비어 있어요.")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Text("시험을 마친 뒤 틀린 문제가 여기에 쌓입니다.")
                    .foregroundStyle(PeachTheme.softText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .peachCard()
        }
    }

    @ViewBuilder
    private var mistakeSidebarActions: some View {
        Button(isCompactLayout ? "오답 재시험" : "오답만 재시험") {
            startMistakeQuiz()
        }
        .buttonStyle(PeachPrimaryButtonStyle())
        .disabled(filteredEntries.isEmpty)
        .platformHelp("현재 필터에 맞는 오답 카드만 다시 시험합니다.")

        Button("비우기") {
            showClearConfirmation = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .disabled(filteredEntries.isEmpty)
        .platformHelp("현재 보이는 오답 기록을 삭제합니다.")
    }

    @ViewBuilder
    private var entryActionButtons: some View {
        Button(isCompactLayout ? "이 카드 재시험" : "이 카드 포함 오답 재시험") {
            startMistakeQuiz()
        }
        .buttonStyle(PeachPrimaryButtonStyle())
        .platformHelp("현재 카드가 포함된 오답 묶음으로 다시 시험합니다.")

        Button(isCompactLayout ? "삭제" : "이 항목 삭제") {
            showDeleteEntryConfirmation = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .platformHelp("현재 오답 항목을 노트에서 제거합니다.")
    }

    private func detailRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PeachTheme.softText)
            Text(value)
                .font(.body)
                .foregroundStyle(PeachTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func startMistakeQuiz() {
        let cards = store.reviewCards(for: selectedSetFilter)
        guard !cards.isEmpty else { return }

        let title: String
        if let setID = selectedSetFilter,
           let set = store.studySets.first(where: { $0.id == setID }) {
            title = "\(set.title) 오답 재시험"
        } else {
            title = "전체 오답 재시험"
        }

        quizRunner.startMistakeReview(
            title: title,
            setID: selectedSetFilter,
            cards: cards,
            settings: store.settings
        )
        onStartQuiz()
    }
}
