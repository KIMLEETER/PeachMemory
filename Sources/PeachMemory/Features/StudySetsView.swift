#if os(macOS)
import AppKit
#endif
import SwiftUI
import UniformTypeIdentifiers

struct StudySetsView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.usesNarrowLayout) private var usesNarrowLayout
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var quizRunner: QuizRunner

    let onStartQuiz: () -> Void

    @State private var selectedSetID: UUID?
    @State private var selectedSetIDs: Set<UUID> = []
    @State private var setSelectionAnchorID: UUID?
    @State private var selectedCardID: UUID?
    @State private var draftCard: StudyCard = .empty
    @State private var draftAnswers: String = ""
    @State private var draftKeywords: String = ""
    @State private var draftTags: String = ""
    @State private var notice: String = "세트를 선택하세요."
    @State private var noticeIsError = false
    @State private var isImporting = false
    @State private var isExporting = false
    @State private var exportDocument = PlainTextDocument(text: "")
    @State private var exportFilename = "peach-memory-template.csv"
    @State private var emphasizeEditor = false
    @State private var attemptedSave = false
    @State private var simpleEntryMode = true
    @State private var showDeleteSetConfirmation = false
    @State private var showDeleteCardConfirmation = false
    @State private var showCSVTemplateEditor = false
    @State private var showSplitSetSheet = false
    @State private var csvDraftText = ""
    @State private var csvDraftNotice = "표를 붙여넣거나 파일을 골라 미리 확인하세요."
    @State private var csvDraftNoticeIsError = false
    @State private var importPreview: ImportPreview?
    @State private var splitChunkSize = 20
    @State private var isTouchSelectionMode = false
    @State private var showAdvancedSetTools = false
    @State private var showSetDetailTools = false

    private var selectedSet: StudySet? {
        store.studySets.first(where: { $0.id == selectedSetID })
    }

    private var isCompactLayout: Bool {
        horizontalSizeClass == .compact || usesNarrowLayout
    }

    private var compactBottomPadding: CGFloat {
        PlatformSupport.isTouchPlatform ? 96 : 20
    }

    private var hasMultipleSetSelection: Bool {
        selectedSetIDs.count > 1
    }

    private var orderedSelectedSetIDs: [UUID] {
        store.studySets.map(\.id).filter { selectedSetIDs.contains($0) }
    }

    private var setIDsPendingDeletion: [UUID] {
        if !orderedSelectedSetIDs.isEmpty {
            return orderedSelectedSetIDs
        }
        if let selectedSetID {
            return [selectedSetID]
        }
        return []
    }

    private var setDeletionTitle: String {
        setIDsPendingDeletion.count > 1 ? "\(setIDsPendingDeletion.count)개 세트를 삭제할까요?" : "현재 세트를 삭제할까요?"
    }

    private var setDeletionMessage: String {
        setIDsPendingDeletion.count > 1
            ? "선택한 세트들과 해당 오답 기록이 함께 삭제됩니다."
            : "세트와 해당 세트의 오답 기록이 함께 삭제됩니다."
    }

    var body: some View {
        Group {
            if isCompactLayout {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 20) {
                        sidebar
                        detailPanel
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .padding(.top, 18)
                    .padding(.bottom, compactBottomPadding)
                }
            } else {
                HStack(alignment: .top, spacing: 20) {
                    sidebar
                        .frame(minWidth: 300, maxWidth: 340)

                    ScrollView(.vertical, showsIndicators: true) {
                        detailPanel
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            .padding(.bottom, 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            screenTheme.backgroundGradient
                .ignoresSafeArea()
                .onTapGesture {
                    PlatformSupport.dismissKeyboard()
                }
        )
        .onAppear {
            syncInitialSelection()
        }
        .onChange(of: store.studySets.count) { _ in
            syncInitialSelection()
        }
        .onChange(of: selectedSetID) { _ in
            syncCardSelection()
        }
        .onChange(of: selectedCardID) { _ in
            loadSelectedCard()
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .commaSeparatedText,
            defaultFilename: exportFilename
        ) { result in
            switch result {
            case .success:
                setNotice("CSV 파일을 저장했어요.")
            case .failure(let error):
                setNotice(error.localizedDescription, isError: true)
            }
        }
        .confirmationDialog(
            setDeletionTitle,
            isPresented: $showDeleteSetConfirmation,
            titleVisibility: .visible
        ) {
            Button("세트 삭제", role: .destructive) {
                deleteSelectedSets()
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text(setDeletionMessage)
        }
        .confirmationDialog(
            "현재 카드를 삭제할까요?",
            isPresented: $showDeleteCardConfirmation,
            titleVisibility: .visible
        ) {
            Button("카드 삭제", role: .destructive) {
                guard let selectedCardID, let set = selectedSet else { return }
                store.deleteCard(cardID: selectedCardID, from: set.id)
                self.selectedCardID = set.cards.first(where: { $0.id != selectedCardID })?.id
                setNotice("카드를 삭제했어요.")
                syncCardSelection()
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("현재 선택한 카드만 삭제됩니다.")
        }
        .sheet(isPresented: $showCSVTemplateEditor) {
            csvTemplateEditorSheet
        }
        .sheet(isPresented: $showSplitSetSheet) {
            splitSetSheet
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("세트 관리")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(PeachTheme.text)
                Text("자료를 넣고 바로 공부해요")
                    .foregroundStyle(PeachTheme.softText)
            }

            HStack(spacing: 10) {
                Button("새 세트") {
                    let newSet = store.createSet()
                    selectedSetID = newSet.id
                    selectedSetIDs = [newSet.id]
                    setSelectionAnchorID = newSet.id
                    selectedCardID = nil
                    beginNewCard(emphasize: true)
                    setNotice("새 세트를 만들었어요.")
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .platformHelp("비어 있는 새 암기 세트를 만들고 바로 편집을 시작합니다.")

                Button("가져오기") {
                    prepareCSVTemplateEditor()
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("표를 붙여넣거나 파일을 골라 미리본 뒤 가져옵니다.")
            }

            Button(showAdvancedSetTools ? "도구 숨기기" : "도구 더 보기") {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showAdvancedSetTools.toggle()
                }
            }
            .buttonStyle(PeachSecondaryButtonStyle())
            .platformHelp("양식 받기, 여러 세트 삭제 같은 보조 도구를 엽니다.")

            if showAdvancedSetTools {
                advancedSetTools
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Text(notice)
                .font(.footnote)
                .foregroundStyle(noticeIsError ? PeachTheme.danger : PeachTheme.softText)
                .padding(.top, 2)

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(store.studySets) { set in
                        Button {
                            handleSetSelection(set.id)
                        } label: {
                            HStack(spacing: 10) {
                                if PlatformSupport.isTouchPlatform {
                                    Image(systemName: selectedSetIDs.contains(set.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedSetIDs.contains(set.id) ? screenTheme.deepAccent : PeachTheme.softText)
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text(set.title)
                                        .font(.headline)
                                        .foregroundStyle(PeachTheme.text)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Text("\(set.cardCount)문항 · 숙달 \(set.masteredCardCount)개")
                                        .font(.caption)
                                        .foregroundStyle(PeachTheme.softText)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(selectedSetIDs.contains(set.id) ? screenTheme.accentSoft : screenTheme.secondaryButtonFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .stroke(
                                                selectedSetIDs.contains(set.id) ? screenTheme.deepAccent.opacity(0.52) : screenTheme.cardStroke,
                                                lineWidth: selectedSetID == set.id ? 1.5 : 1
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .platformHelp("\(set.title) 세트를 선택합니다. Shift로 범위 선택, Command로 추가 선택이 가능합니다.")
                    }
                }
            }
            .padding(10)
            .background(screenTheme.cardFill)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .peachCard()
    }

    @ViewBuilder
    private var detailPanel: some View {
        if hasMultipleSetSelection {
            multiSelectionPanel
        } else if let set = selectedSet {
            VStack(alignment: .leading, spacing: 18) {
                header(for: set)

                if isCompactLayout {
                    VStack(spacing: 16) {
                        MetricCard(
                            title: "문항 수",
                            value: "\(set.cardCount)",
                            subtitle: "단어/파싱 문제를 섞어 구성 가능"
                        )
                        MetricCard(
                            title: "평균 정확도",
                            value: "\(Int((set.averageCorrectRate * 100).rounded()))%",
                            subtitle: "학습 정도에 따라 적응형 채점이 더 엄격해져요"
                        )
                        MetricCard(
                            title: "숙달 카드",
                            value: "\(set.masteredCardCount)",
                            subtitle: "연속 정답이 쌓인 카드 수"
                        )
                    }

                    VStack(spacing: 20) {
                        cardsPanel(for: set)
                        editorPanel(for: set)
                    }
                } else {
                    HStack(spacing: 16) {
                        MetricCard(
                            title: "문항 수",
                            value: "\(set.cardCount)",
                            subtitle: "단어/파싱 문제를 섞어 구성 가능"
                        )
                        MetricCard(
                            title: "평균 정확도",
                            value: "\(Int((set.averageCorrectRate * 100).rounded()))%",
                            subtitle: "학습 정도에 따라 적응형 채점이 더 엄격해져요"
                        )
                        MetricCard(
                            title: "숙달 카드",
                            value: "\(set.masteredCardCount)",
                            subtitle: "연속 정답이 쌓인 카드 수"
                        )
                    }

                    HStack(alignment: .top, spacing: 20) {
                        cardsPanel(for: set)
                            .frame(maxWidth: .infinity)

                        editorPanel(for: set)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .peachCard()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Text("세트를 먼저 선택해 주세요.")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Text("왼쪽에서 세트를 만들거나 가져오면 바로 편집할 수 있어요.")
                    .foregroundStyle(PeachTheme.softText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .peachCard()
        }
    }

    private var multiSelectionPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("\(selectedSetIDs.count)개 세트 선택됨")
                .font(.title2.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            Text("Shift로 범위를, Command로 개별 세트를 더 고를 수 있어요.")
                .foregroundStyle(PeachTheme.softText)

            HStack(spacing: 10) {
                Button("선택 세트 삭제") {
                    showDeleteSetConfirmation = true
                }
                .buttonStyle(PeachPrimaryButtonStyle())

                Button("선택 해제") {
                    if let selectedSetID {
                        selectedSetIDs = [selectedSetID]
                    } else {
                        selectedSetIDs.removeAll()
                    }
                }
                .buttonStyle(PeachSecondaryButtonStyle())
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(store.studySets.filter { selectedSetIDs.contains($0.id) }) { set in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(set.title)
                                    .font(.headline)
                                    .foregroundStyle(PeachTheme.text)
                                Text("\(set.cardCount)문항")
                                    .font(.caption)
                                    .foregroundStyle(PeachTheme.softText)
                            }
                            Spacer()
                            StatusBadge(text: "선택됨", tint: screenTheme.deepAccent)
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(screenTheme.secondaryButtonFill)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                                )
                        )
                    }
                }
                .padding(10)
            }
            .background(screenTheme.cardFill)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .peachCard()
    }

    private var csvTemplateEditorSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("자료 가져오기")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(PeachTheme.text)
                    Text("표를 붙여넣거나 파일을 고르면 저장 전에 먼저 보여드릴게요.")
                        .foregroundStyle(PeachTheme.softText)
                }
                Spacer()
                Button("닫기") {
                    showCSVTemplateEditor = false
                }
                .buttonStyle(PeachSecondaryButtonStyle())
            }

            importActionButtons

            Text(csvDraftNotice)
                .font(.footnote)
                .foregroundStyle(csvDraftNoticeIsError ? PeachTheme.danger : PeachTheme.softText)

            if isCompactLayout {
                VStack(spacing: 14) {
                    importTextEditor
                    importPreviewPanel
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    importTextEditor
                    importPreviewPanel
                        .frame(width: 300)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, isCompactLayout ? 48 : 24)
        .padding(.bottom, 24)
        .frame(minWidth: isCompactLayout ? 0 : 820, minHeight: isCompactLayout ? 0 : 620)
        .background(screenTheme.backgroundGradient.ignoresSafeArea())
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: true
        ) { result in
            handleImport(result)
        }
    }

    @ViewBuilder
    private var advancedSetTools: some View {
        if isCompactLayout {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                advancedSetToolButtons
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                advancedSetToolButtons
            }
        }
    }

    @ViewBuilder
    private var advancedSetToolButtons: some View {
        Button("양식 받기") {
            exportFilename = "peach-memory-template.csv"
            exportDocument = PlainTextDocument(text: store.templateCSVText())
            isExporting = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .platformHelp("엑셀이나 Numbers에서 열 수 있는 입력 양식을 저장합니다.")

        Button("전체 내보내기") {
            exportFilename = "PeachMemory-all-sets.csv"
            exportDocument = PlainTextDocument(text: store.csvText(for: store.studySets))
            isExporting = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .disabled(store.studySets.allSatisfy { $0.cards.isEmpty })
        .platformHelp("모든 세트를 CSV 하나로 저장합니다. iCloud Drive에 저장하면 iPhone에서 가져올 수 있어요.")

        Button(setIDsPendingDeletion.count > 1 ? "선택 삭제" : "세트 삭제") {
            showDeleteSetConfirmation = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .disabled(setIDsPendingDeletion.isEmpty)
        .platformHelp("Shift로 범위를 선택하거나 Command로 여러 세트를 골라 한 번에 삭제합니다.")

        if PlatformSupport.isTouchPlatform {
            Button(isTouchSelectionMode ? "선택 끝내기" : "여러 개 선택") {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isTouchSelectionMode.toggle()
                    if !isTouchSelectionMode, let selectedSetID {
                        selectedSetIDs = [selectedSetID]
                    }
                }
            }
            .buttonStyle(PeachSecondaryButtonStyle())
        }
    }

    @ViewBuilder
    private var importActionButtons: some View {
        if isCompactLayout {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        primaryImportButtons
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        primaryImportButtons
                    }
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        compactImportButton("빈 양식") {
                            csvDraftText = store.emptyTemplateCSVText() + "\n"
                            importPreview = nil
                            csvDraftNotice = "빈 양식으로 바꿨어요."
                            csvDraftNoticeIsError = false
                        }

                        compactImportButton("예시 채우기") {
                            csvDraftText = store.templateCSVText()
                            refreshImportPreview()
                            csvDraftNotice = "예시를 불러왔어요."
                            csvDraftNoticeIsError = false
                        }

                        compactImportButton("미리보기") {
                            refreshImportPreview()
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        compactImportButton("빈 양식") {
                            csvDraftText = store.emptyTemplateCSVText() + "\n"
                            importPreview = nil
                            csvDraftNotice = "빈 양식으로 바꿨어요."
                            csvDraftNoticeIsError = false
                        }

                        compactImportButton("예시 채우기") {
                            csvDraftText = store.templateCSVText()
                            refreshImportPreview()
                            csvDraftNotice = "예시를 불러왔어요."
                            csvDraftNoticeIsError = false
                        }

                        compactImportButton("미리보기") {
                            refreshImportPreview()
                        }
                    }
                }
            }
        } else {
            HStack(spacing: 10) {
                Button("파일 선택") {
                    isImporting = true
                }
                .buttonStyle(PeachSecondaryButtonStyle())

                Button("붙여넣기") {
                    pasteCSVFromClipboard()
                }
                .buttonStyle(PeachSecondaryButtonStyle())

                Button("빈 양식") {
                    csvDraftText = store.emptyTemplateCSVText() + "\n"
                    importPreview = nil
                    csvDraftNotice = "빈 양식으로 바꿨어요."
                    csvDraftNoticeIsError = false
                }
                .buttonStyle(PeachSecondaryButtonStyle())

                Button("예시 채우기") {
                    csvDraftText = store.templateCSVText()
                    refreshImportPreview()
                    csvDraftNotice = "예시를 불러왔어요."
                    csvDraftNoticeIsError = false
                }
                .buttonStyle(PeachSecondaryButtonStyle())

                Button("미리보기") {
                    refreshImportPreview()
                }
                .buttonStyle(PeachSecondaryButtonStyle())

                Button("가져오기") {
                    importCSVText()
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .disabled(!(importPreview?.hasImportableContent ?? false) && csvDraftText.trimmed.isEmpty)
            }
        }
    }

    @ViewBuilder
    private var primaryImportButtons: some View {
        Button("파일 선택") {
            isImporting = true
        }
        .buttonStyle(PeachSecondaryButtonStyle())

        Button("붙여넣기") {
            pasteCSVFromClipboard()
        }
        .buttonStyle(PeachSecondaryButtonStyle())

        Button("가져오기") {
            importCSVText()
        }
        .buttonStyle(PeachPrimaryButtonStyle())
        .disabled(!(importPreview?.hasImportableContent ?? false) && csvDraftText.trimmed.isEmpty)
    }

    private func compactImportButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(screenTheme.secondaryButtonText)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(screenTheme.secondaryButtonFill.opacity(0.82))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
            .buttonStyle(.plain)
    }

    private func pasteCSVFromClipboard() {
        guard let pastedText = PlatformSupport.clipboardString?.trimmed, !pastedText.isEmpty else {
            csvDraftNotice = "붙여넣을 내용이 없어요."
            csvDraftNoticeIsError = true
            return
        }

        csvDraftText = pastedText
        refreshImportPreview()
        csvDraftNotice = "붙여넣었어요. 확인 후 가져오세요."
        csvDraftNoticeIsError = importPreview?.issues.isEmpty == false
    }

    private var importTextEditor: some View {
        TextEditor(text: $csvDraftText)
            .font(.system(.body, design: .monospaced))
            .foregroundStyle(PeachTheme.text)
            .tint(screenTheme.deepAccent)
            .scrollContentBackground(.hidden)
            .frame(minHeight: isCompactLayout ? 240 : 440)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(screenTheme.secondaryButtonFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(screenTheme.cardStroke, lineWidth: 1)
                    )
            )
    }

    private var importPreviewPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("미리보기")
                .font(.headline.weight(.bold))
                .foregroundStyle(PeachTheme.text)

            if let importPreview {
                Text("\(importPreview.sets.count)개 세트 · \(importPreview.totalCardCount)문항")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(screenTheme.deepAccent)

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(importPreview.sets.prefix(5))) { set in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(set.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(PeachTheme.text)
                                Text("\(set.cardCount)문항")
                                    .font(.caption)
                                    .foregroundStyle(PeachTheme.softText)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(screenTheme.secondaryButtonFill)
                            )
                        }

                        if !importPreview.issues.isEmpty {
                            Text("확인할 행")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(PeachTheme.danger)
                                .padding(.top, 4)

                            ForEach(Array(importPreview.issues.prefix(6))) { issue in
                                Text(issue.rowNumber.map { "\($0)행 · \(issue.message)" } ?? issue.message)
                                    .font(.caption)
                                    .foregroundStyle(issue.severity == .error ? PeachTheme.danger : PeachTheme.softText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if importPreview.issues.count > 6 {
                                Text("외 \(importPreview.issues.count - 6)개")
                                    .font(.caption)
                                    .foregroundStyle(PeachTheme.softText)
                            }
                        }
                    }
                }
            } else {
                Text("미리보기를 누르면 들어갈 세트와 빠진 행을 보여드려요.")
                    .font(.subheadline)
                    .foregroundStyle(PeachTheme.softText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(screenTheme.cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(screenTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    private var splitSetSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let selectedSet {
                Text("세트 분할")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(PeachTheme.text)

                Text("원본 세트는 그대로 두고, 선택한 문항 수 기준으로 분할 세트를 새로 만듭니다.")
                    .foregroundStyle(PeachTheme.softText)

                Stepper(value: $splitChunkSize, in: 1...max(selectedSet.cardCount, 1)) {
                    Text("\(splitChunkSize)문항씩 나누기")
                        .foregroundStyle(PeachTheme.text)
                }

                Text("총 \(selectedSet.cardCount)문항 -> \(splitSetCountPreview(for: selectedSet))개 세트 생성")
                    .font(.footnote)
                    .foregroundStyle(PeachTheme.softText)

                HStack(spacing: 10) {
                    Button("분할 만들기") {
                        splitSelectedSet()
                    }
                    .buttonStyle(PeachPrimaryButtonStyle())

                    Button("닫기") {
                        showSplitSetSheet = false
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                }
            }
        }
        .padding(24)
        .frame(minWidth: 420, minHeight: 220)
        .background(screenTheme.backgroundGradient.ignoresSafeArea())
    }

    private func header(for set: StudySet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if isCompactLayout {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("세트 이름", text: titleBinding(for: set.id))
                                .textFieldStyle(.plain)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(PeachTheme.text)
                                .tint(screenTheme.deepAccent)
                                .peachInputSurface()

                            TextEditor(text: overviewBinding(for: set.id))
                                .foregroundStyle(PeachTheme.text)
                                .tint(screenTheme.deepAccent)
                                .scrollContentBackground(.hidden)
                                .frame(height: 72)
                                .peachInputSurface()
                        }

                        VStack(spacing: 10) {
                            headerActionButtons(for: set)
                        }
                    }
                } else {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("세트 이름", text: titleBinding(for: set.id))
                                .textFieldStyle(.plain)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(PeachTheme.text)
                                .tint(screenTheme.deepAccent)
                                .peachInputSurface()

                            TextEditor(text: overviewBinding(for: set.id))
                                .foregroundStyle(PeachTheme.text)
                                .tint(screenTheme.deepAccent)
                                .scrollContentBackground(.hidden)
                                .frame(height: 72)
                                .peachInputSurface()
                        }

                        VStack(spacing: 10) {
                            headerActionButtons(for: set)
                        }
                        .frame(width: 170)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func headerActionButtons(for set: StudySet) -> some View {
        Button("시험 시작") {
            guard let currentSet = selectedSet, !currentSet.cards.isEmpty else { return }
            quizRunner.start(set: currentSet, settings: store.settings)
            onStartQuiz()
        }
        .buttonStyle(PeachPrimaryButtonStyle())
        .disabled(set.cards.isEmpty)
        .platformHelp("현재 세트로 바로 시험 화면으로 이동합니다.")

        Button(showSetDetailTools ? "도구 숨기기" : "세트 도구") {
            withAnimation(.easeInOut(duration: 0.18)) {
                showSetDetailTools.toggle()
            }
        }
        .buttonStyle(PeachSecondaryButtonStyle())
        .platformHelp("내보내기와 세트 분할 같은 보조 도구를 엽니다.")

        if showSetDetailTools {
            Button("내보내기") {
                exportFilename = "\(set.title)-export.csv"
                exportDocument = PlainTextDocument(text: store.csvText(for: set))
                isExporting = true
            }
            .buttonStyle(PeachSecondaryButtonStyle())
            .platformHelp("현재 세트의 문항을 파일로 저장합니다.")

            Button("나누기") {
                prepareSplitSetSheet(for: set)
            }
            .buttonStyle(PeachSecondaryButtonStyle())
            .disabled(set.cardCount < 2)
            .platformHelp("큰 세트를 작은 세트들로 나눠 시험하기 쉽게 만듭니다.")
        }
    }

    private func cardsPanel(for set: StudySet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("문항 목록")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(PeachTheme.text)
                Spacer()
                Button("새 카드") {
                    beginNewCard(emphasize: true)
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("새 단어/문장 카드를 입력할 준비 상태로 전환합니다.")
            }

            if set.cards.isEmpty {
                Text("아직 카드가 없어요. 직접 입력하거나 CSV로 가져와 보세요.")
                    .foregroundStyle(PeachTheme.softText)
                    .frame(maxWidth: .infinity, minHeight: 260, alignment: .topLeading)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(screenTheme.secondaryButtonFill)
                    )
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(set.cards) { card in
                            Button {
                                selectedCardID = card.id
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(card.prompt)
                                            .font(.headline)
                                            .foregroundStyle(PeachTheme.text)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        StatusBadge(
                                            text: card.type.shortTitle,
                                            tint: screenTheme.deepAccent
                                        )
                                    }
                                    Text(card.primaryAnswer)
                                        .font(.subheadline)
                                        .foregroundStyle(PeachTheme.softText)
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(selectedCardID == card.id ? screenTheme.accentSoft : screenTheme.secondaryButtonFill)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .stroke(
                                                    selectedCardID == card.id ? screenTheme.deepAccent.opacity(0.42) : screenTheme.cardStroke,
                                                    lineWidth: 1
                                                )
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .platformHelp("이 카드를 선택해 편집합니다.")
                        }
                    }
                }
                .padding(10)
                .background(screenTheme.cardFill)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
    }

    private func editorPanel(for set: StudySet) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    Text(selectedCardID == nil ? "새 카드 입력" : "카드 편집")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(PeachTheme.text)
                    if selectedCardID == nil {
                        StatusBadge(text: "새 카드", tint: screenTheme.deepAccent)
                    }
                }
                Spacer()
                Button(simpleEntryMode ? "더 보기" : "간단 입력") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        simpleEntryMode.toggle()
                    }
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp(simpleEntryMode ? "키워드, 힌트, 메모, 태그 입력란을 엽니다." : "문항과 정답만 보이는 간단 입력 모드로 돌아갑니다.")

                if selectedCardID != nil {
                    Button("삭제") {
                        showDeleteCardConfirmation = true
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                    .platformHelp("현재 선택한 카드를 삭제합니다.")
                }
            }

            Picker("문항 유형", selection: $draftCard.type) {
                ForEach(CardType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .tint(screenTheme.deepAccent)

            if draftCard.type == .wordMeaning {
                singleLineField(title: "단어", placeholder: draftCard.type.examplePrompt, text: $draftCard.prompt, isRequired: true, highlight: shouldHighlightPrompt)
                singleLineField(title: "뜻", placeholder: draftCard.type.exampleAnswer, text: $draftAnswers, isRequired: true, highlight: shouldHighlightAnswer)
            } else {
                multiLineField(title: "문장", example: draftCard.type.examplePrompt, text: $draftCard.prompt, height: 84, isRequired: true, highlight: shouldHighlightPrompt)
                multiLineField(title: "대표 해석", example: draftCard.type.exampleAnswer, text: $draftAnswers, height: 84, isRequired: true, highlight: shouldHighlightAnswer)
            }

            if simpleEntryMode {
                HStack(spacing: 10) {
                    Text("문항과 정답만 먼저 입력해도 됩니다.")
                        .font(.footnote)
                        .foregroundStyle(PeachTheme.softText)
                    if hasAdvancedDraftContent {
                        StatusBadge(text: "추가 정보 입력됨", tint: screenTheme.deepAccent)
                    }
                }
            } else {
                if draftCard.type == .wordMeaning {
                    singleLineField(title: "뜻 키워드", placeholder: "예: 버리다|포기", text: $draftKeywords)
                    singleLineField(title: "힌트", placeholder: draftCard.type.exampleHint, text: $draftCard.hint)
                    multiLineField(title: "메모", example: draftCard.type.exampleNote, text: $draftCard.note, height: 76)
                } else {
                    singleLineField(title: "핵심 키워드", placeholder: "예: 도착하자마자|비|시작", text: $draftKeywords)
                    singleLineField(title: "힌트", placeholder: draftCard.type.exampleHint, text: $draftCard.hint)
                    multiLineField(title: "구문 메모", example: draftCard.type.exampleNote, text: $draftCard.note, height: 92)
                }

                singleLineField(
                    title: "태그",
                    placeholder: draftCard.type == .wordMeaning ? "예: 수능|빈출|동사" : "예: 도치구문|수능",
                    text: $draftTags
                )
            }

            HStack(spacing: 10) {
                Button(selectedCardID == nil ? "카드 추가" : "수정 저장") {
                    saveDraft(in: set.id)
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .platformHelp(selectedCardID == nil ? "입력한 문항을 현재 세트에 새 카드로 추가합니다." : "현재 카드의 내용을 저장합니다.")

                Button("입력 초기화") {
                    beginNewCard()
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .platformHelp("입력 중인 카드 내용을 비우고 새 카드 입력 상태로 돌아갑니다.")
            }

            Text(draftCard.type == .wordMeaning ? "뜻 여러 개는 `|` 로 구분" : "대표 해석과 키워드는 `|` 로 구분")
                .font(.footnote)
                .foregroundStyle(PeachTheme.softText)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(editorNeedsEmphasis ? screenTheme.accentSoft.opacity(0.82) : screenTheme.cardFill)
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(
                            editorNeedsEmphasis ? screenTheme.deepAccent.opacity(0.52) : screenTheme.cardStroke,
                            lineWidth: editorNeedsEmphasis ? 1.6 : 1
                        )
                )
        )
        .shadow(color: editorNeedsEmphasis ? screenTheme.deepAccent.opacity(0.16) : .clear, radius: 18, x: 0, y: 8)
        .animation(.easeInOut(duration: 0.22), value: editorNeedsEmphasis)
    }

    private func syncInitialSelection() {
        guard !store.studySets.isEmpty else {
            selectedSetID = nil
            selectedSetIDs.removeAll()
            setSelectionAnchorID = nil
            selectedCardID = nil
            beginNewCard()
            return
        }

        if let selectedSetID,
           store.studySets.contains(where: { $0.id == selectedSetID }) {
            if selectedSetIDs.isEmpty {
                selectedSetIDs = [selectedSetID]
            }
        } else {
            selectedSetID = store.studySets.first?.id
            if let selectedSetID {
                selectedSetIDs = [selectedSetID]
                setSelectionAnchorID = selectedSetID
            }
        }
        syncCardSelection()
    }

    private func syncCardSelection() {
        guard !hasMultipleSetSelection else {
            selectedCardID = nil
            beginNewCard()
            return
        }

        guard let set = selectedSet else {
            selectedCardID = nil
            beginNewCard()
            return
        }

        if let selectedCardID,
           set.cards.contains(where: { $0.id == selectedCardID }) {
            loadSelectedCard()
            return
        }

        selectedCardID = set.cards.first?.id
        if selectedCardID == nil {
            beginNewCard()
        }
    }

    private func loadSelectedCard() {
        guard let set = selectedSet,
              let selectedCardID,
              let card = set.cards.first(where: { $0.id == selectedCardID }) else {
            return
        }

        draftCard = card
        draftAnswers = card.normalizedAnswers.joined(separator: "|")
        draftKeywords = card.normalizedKeywords.joined(separator: "|")
        draftTags = card.tags.joined(separator: "|")
        emphasizeEditor = false
        attemptedSave = false
    }

    private func beginNewCard(emphasize: Bool = false) {
        let fallbackType = draftCard.type
        selectedCardID = nil
        draftCard = .empty
        draftCard.type = preferredCardType(in: selectedSet, fallback: fallbackType)
        draftAnswers = ""
        draftKeywords = ""
        draftTags = ""
        attemptedSave = false
        simpleEntryMode = true
        if emphasize {
            triggerEditorEmphasis()
        } else {
            emphasizeEditor = false
        }
    }

    private func saveDraft(in setID: UUID) {
        var card = draftCard
        card.prompt = draftCard.prompt.trimmed
        card.acceptedAnswers = draftAnswers
            .split(separator: "|")
            .map { String($0).trimmed }
            .filter { !$0.isEmpty }
        card.gradingKeywords = draftKeywords
            .split(separator: "|")
            .map { String($0).trimmed }
            .filter { !$0.isEmpty }
        card.hint = draftCard.hint.trimmed
        card.note = draftCard.note.trimmed
        card.tags = draftTags
            .split(separator: "|")
            .map { String($0).trimmed }
            .filter { !$0.isEmpty }

        attemptedSave = true

        guard card.isValid else {
            setNotice("빨간 칸을 먼저 채워 주세요.", isError: true)
            return
        }

        if let set = selectedSet,
           set.cards.contains(where: { $0.id == card.id }) {
            store.updateCard(card, in: setID)
            setNotice("카드를 수정했어요.")
        } else {
            store.addCard(card, to: setID)
            selectedCardID = card.id
            setNotice("카드를 추가했어요.")
        }

        attemptedSave = false
        syncCardSelection()
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            importCSVFiles(urls)
        case .failure(let error):
            csvDraftNotice = error.localizedDescription
            csvDraftNoticeIsError = true
        }
    }

    private func importCSVFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }

        var previews: [ImportPreview] = []
        var issues: [ImportIssue] = []

        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                previews.append(try store.previewImport(from: url))
            } catch {
                issues.append(
                    ImportIssue(
                        rowNumber: nil,
                        message: "\(url.lastPathComponent): \(error.localizedDescription)",
                        rawValues: [],
                        severity: .error
                    )
                )
            }
        }

        let mergedPreview = mergeImportPreviews(previews, extraIssues: issues, sourceName: urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count)개 파일")
        importPreview = mergedPreview
        csvDraftText = ""
        showCSVTemplateEditor = true

        if mergedPreview.hasImportableContent {
            csvDraftNotice = "\(mergedPreview.totalCardCount)문항을 찾았어요. 확인 후 가져오세요."
            csvDraftNoticeIsError = !mergedPreview.issues.isEmpty
        } else {
            csvDraftNotice = mergedPreview.issues.first?.message ?? "가져올 문항을 찾지 못했어요."
            csvDraftNoticeIsError = true
        }
    }

    private func importCSVText() {
        do {
            if importPreview == nil || !csvDraftText.trimmed.isEmpty {
                refreshImportPreview()
            }
            guard let importPreview else { return }

            let imported = try store.commitImportPreview(importPreview)
            if let firstImported = imported.first {
                selectedSetID = firstImported.id
                selectedSetIDs = [firstImported.id]
                setSelectionAnchorID = firstImported.id
            }
            syncCardSelection()
            showCSVTemplateEditor = false
            self.importPreview = nil
            setNotice("\(imported.count)개 세트를 가져왔어요.")
        } catch {
            csvDraftNotice = error.localizedDescription
            csvDraftNoticeIsError = true
        }
    }

    private func refreshImportPreview() {
        do {
            let preview = try store.previewImport(fromText: csvDraftText, sourceName: "붙여넣은 자료")
            importPreview = preview
            if preview.hasImportableContent {
                csvDraftNotice = "\(preview.totalCardCount)문항을 찾았어요."
                csvDraftNoticeIsError = !preview.issues.isEmpty
            } else {
                csvDraftNotice = preview.issues.first?.message ?? "가져올 문항을 찾지 못했어요."
                csvDraftNoticeIsError = true
            }
        } catch {
            importPreview = nil
            csvDraftNotice = error.localizedDescription
            csvDraftNoticeIsError = true
        }
    }

    private func mergeImportPreviews(_ previews: [ImportPreview], extraIssues: [ImportIssue], sourceName: String) -> ImportPreview {
        ImportPreview(
            sourceName: sourceName,
            sets: previews.flatMap(\.sets),
            issues: previews.flatMap(\.issues) + extraIssues
        )
    }

    private func prepareCSVTemplateEditor() {
        if csvDraftText.trimmed.isEmpty {
            csvDraftText = store.emptyTemplateCSVText() + "\n"
        }
        csvDraftNotice = "표를 붙여넣거나 파일을 골라 미리 확인하세요."
        csvDraftNoticeIsError = false
        showCSVTemplateEditor = true
    }

    private func prepareSplitSetSheet(for set: StudySet) {
        splitChunkSize = min(max(10, splitChunkSize), max(set.cardCount, 1))
        if splitChunkSize >= set.cardCount {
            splitChunkSize = max(1, min(20, set.cardCount - 1))
        }
        showSplitSetSheet = true
    }

    private func splitSelectedSet() {
        guard let sourceSetID = selectedSetID,
              let set = selectedSet else { return }

        let createdSets = store.splitSet(id: sourceSetID, chunkSize: splitChunkSize)
        guard let firstCreated = createdSets.first else {
            setNotice("분할할 만큼 충분히 큰 세트가 아니에요.", isError: true)
            showSplitSetSheet = false
            return
        }

        selectedSetID = firstCreated.id
        selectedSetIDs = [firstCreated.id]
        setSelectionAnchorID = firstCreated.id
        syncCardSelection()
        showSplitSetSheet = false
        setNotice("\(set.title)을 \(createdSets.count)개 세트로 나눴어요.")
    }

    private func splitSetCountPreview(for set: StudySet) -> Int {
        let safeChunkSize = max(1, min(splitChunkSize, set.cardCount))
        return Int(ceil(Double(set.cardCount) / Double(safeChunkSize)))
    }

    private func handleSetSelection(_ id: UUID) {
        let orderedIDs = store.studySets.map(\.id)
        let anchor = setSelectionAnchorID ?? selectedSetID ?? id

        if PlatformSupport.isTouchPlatform && isTouchSelectionMode {
            if selectedSetIDs.contains(id), selectedSetIDs.count > 1 {
                selectedSetIDs.remove(id)
                selectedSetID = selectedSetIDs.first
            } else {
                selectedSetIDs.insert(id)
                selectedSetID = id
            }
            setSelectionAnchorID = id
            return
        }

        #if os(macOS)
        let flags = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.shift),
           let anchorIndex = orderedIDs.firstIndex(of: anchor),
           let selectedIndex = orderedIDs.firstIndex(of: id) {
            let lower = min(anchorIndex, selectedIndex)
            let upper = max(anchorIndex, selectedIndex)
            selectedSetIDs = Set(orderedIDs[lower...upper])
            selectedSetID = id
        } else if flags.contains(.command) {
            if selectedSetIDs.contains(id), selectedSetIDs.count > 1 {
                selectedSetIDs.remove(id)
                selectedSetID = selectedSetIDs.first
            } else {
                selectedSetIDs.insert(id)
                selectedSetID = id
            }
            setSelectionAnchorID = id
        } else {
            selectedSetID = id
            selectedSetIDs = [id]
            setSelectionAnchorID = id
        }
        #else
        selectedSetID = id
        selectedSetIDs = [id]
        setSelectionAnchorID = id
        #endif

        if !hasMultipleSetSelection {
            syncCardSelection()
        }
    }

    private func deleteSelectedSets() {
        let ids = setIDsPendingDeletion
        guard !ids.isEmpty else { return }

        ids.forEach { store.deleteSet(id: $0) }

        selectedSetID = store.studySets.first?.id
        if let selectedSetID {
            selectedSetIDs = [selectedSetID]
            setSelectionAnchorID = selectedSetID
        } else {
            selectedSetIDs.removeAll()
            setSelectionAnchorID = nil
        }
        syncCardSelection()
        setNotice(ids.count > 1 ? "\(ids.count)개 세트를 삭제했어요." : "세트를 삭제했어요.")
    }

    private func summarizedImportErrors(_ errors: [String]) -> String {
        guard !errors.isEmpty else { return "CSV를 읽지 못했어요." }
        if errors.count == 1 {
            return errors[0]
        }
        let preview = errors.prefix(2).joined(separator: " / ")
        return "\(preview) 외 \(errors.count - 2)건"
    }

    private func titleBinding(for setID: UUID) -> Binding<String> {
        Binding(
            get: {
                store.studySets.first(where: { $0.id == setID })?.title ?? ""
            },
            set: { newValue in
                guard let index = store.studySets.firstIndex(where: { $0.id == setID }) else { return }
                store.studySets[index].title = newValue
                store.studySets[index].touch()
            }
        )
    }

    private func overviewBinding(for setID: UUID) -> Binding<String> {
        Binding(
            get: {
                store.studySets.first(where: { $0.id == setID })?.overview ?? ""
            },
            set: { newValue in
                guard let index = store.studySets.firstIndex(where: { $0.id == setID }) else { return }
                store.studySets[index].overview = newValue
                store.studySets[index].touch()
            }
        )
    }

    private var editorNeedsEmphasis: Bool {
        selectedCardID == nil || emphasizeEditor
    }

    private var shouldHighlightPrompt: Bool {
        attemptedSave && draftCard.prompt.trimmed.isEmpty
    }

    private var shouldHighlightAnswer: Bool {
        attemptedSave && draftAnswers.trimmed.isEmpty
    }

    private var hasAdvancedDraftContent: Bool {
        !draftKeywords.trimmed.isEmpty ||
        !draftCard.hint.trimmed.isEmpty ||
        !draftCard.note.trimmed.isEmpty ||
        !draftTags.trimmed.isEmpty
    }

    private func preferredCardType(in set: StudySet?, fallback: CardType) -> CardType {
        guard let set else { return .wordMeaning }
        guard !set.cards.isEmpty else { return .wordMeaning }
        let uniqueTypes = Set(set.cards.map(\.type))
        if uniqueTypes.count == 1, let onlyType = uniqueTypes.first {
            return onlyType
        }
        return fallback
    }

    private func triggerEditorEmphasis() {
        withAnimation(.easeInOut(duration: 0.16)) {
            emphasizeEditor = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation(.easeOut(duration: 0.3)) {
                emphasizeEditor = false
            }
        }
    }

    private func setNotice(_ message: String, isError: Bool = false) {
        notice = message
        noticeIsError = isError
    }

    private func singleLineField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        isRequired: Bool = false,
        highlight: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldLabel(title: title, isRequired: isRequired, highlight: highlight)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .foregroundStyle(PeachTheme.text)
                .tint(screenTheme.deepAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(fieldBackground(highlight: highlight))
        }
    }

    private func multiLineField(
        title: String,
        example: String,
        text: Binding<String>,
        height: CGFloat,
        isRequired: Bool = false,
        highlight: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldLabel(title: title, isRequired: isRequired, highlight: highlight)
            Text("예: \(example)")
                .font(.caption)
                .foregroundStyle(PeachTheme.softText)
            TextEditor(text: text)
                .foregroundStyle(PeachTheme.text)
                .tint(screenTheme.deepAccent)
                .scrollContentBackground(.hidden)
                .frame(height: height)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(fieldBackground(highlight: highlight))
        }
    }

    private func fieldLabel(title: String, isRequired: Bool, highlight: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PeachTheme.text)
            if isRequired {
                Text("필수")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(highlight ? PeachTheme.danger : screenTheme.deepAccent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill((highlight ? PeachTheme.danger : screenTheme.deepAccent).opacity(0.12))
                    )
            }
        }
    }

    private func fieldBackground(highlight: Bool) -> some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(screenTheme.secondaryButtonFill)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(highlight ? PeachTheme.danger.opacity(0.85) : screenTheme.cardStroke, lineWidth: highlight ? 1.8 : 1)
            )
    }
}
