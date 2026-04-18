import SwiftUI
import UniformTypeIdentifiers

struct StudySetsView: View {
    @Environment(\.screenTheme) private var screenTheme
    @EnvironmentObject private var store: StudyLibraryStore
    @EnvironmentObject private var quizRunner: QuizRunner

    let onStartQuiz: () -> Void

    @State private var selectedSetID: UUID?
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

    private var selectedSet: StudySet? {
        store.studySets.first(where: { $0.id == selectedSetID })
    }

    var body: some View {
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
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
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
            "현재 세트를 삭제할까요?",
            isPresented: $showDeleteSetConfirmation,
            titleVisibility: .visible
        ) {
            Button("세트 삭제", role: .destructive) {
                guard let selectedSetID else { return }
                store.deleteSet(id: selectedSetID)
                self.selectedSetID = store.studySets.first?.id
                setNotice("세트를 삭제했어요.")
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("세트와 해당 세트의 오답 기록이 함께 삭제됩니다.")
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
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("세트 관리")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(PeachTheme.text)
                Text("직접 입력 또는 CSV 가져오기")
                    .foregroundStyle(PeachTheme.softText)
            }

            HStack(spacing: 10) {
                Button("새 세트") {
                    let newSet = store.createSet()
                    selectedSetID = newSet.id
                    selectedCardID = nil
                    beginNewCard(emphasize: true)
                    setNotice("새 세트를 만들었어요.")
                }
                .buttonStyle(PeachPrimaryButtonStyle())
                .help("비어 있는 새 암기 세트를 만들고 바로 편집을 시작합니다.")

                Button("CSV 가져오기") {
                    isImporting = true
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .help("양식에 맞춘 CSV 파일에서 문제를 한 번에 가져옵니다.")
            }

            HStack(spacing: 10) {
                Button("템플릿 내보내기") {
                    exportFilename = "peach-memory-template.csv"
                    exportDocument = PlainTextDocument(text: store.templateCSVText())
                    isExporting = true
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .help("배포용 CSV 양식 파일을 저장합니다.")

                Button("세트 삭제") {
                    showDeleteSetConfirmation = true
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .disabled(selectedSetID == nil)
                .help("현재 선택한 세트와 해당 세트의 오답 기록을 삭제합니다.")
            }

            Text(notice)
                .font(.footnote)
                .foregroundStyle(noticeIsError ? PeachTheme.danger : PeachTheme.softText)
                .padding(.top, 2)

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(store.studySets) { set in
                        Button {
                            selectedSetID = set.id
                        } label: {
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
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(selectedSetID == set.id ? screenTheme.accentSoft : screenTheme.secondaryButtonFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .stroke(
                                                selectedSetID == set.id ? screenTheme.deepAccent.opacity(0.42) : screenTheme.cardStroke,
                                                lineWidth: 1
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .help("\(set.title) 세트를 선택합니다.")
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
        if let set = selectedSet {
            VStack(alignment: .leading, spacing: 18) {
                header(for: set)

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

    private func header(for set: StudySet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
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
                    Button("시험 시작") {
                        guard let currentSet = selectedSet, !currentSet.cards.isEmpty else { return }
                        quizRunner.start(set: currentSet, settings: store.settings)
                        onStartQuiz()
                    }
                    .buttonStyle(PeachPrimaryButtonStyle())
                    .disabled(set.cards.isEmpty)
                    .help("현재 세트로 바로 시험 화면으로 이동합니다.")

                    Button("세트 CSV 내보내기") {
                        exportFilename = "\(set.title)-export.csv"
                        exportDocument = PlainTextDocument(text: store.csvText(for: set))
                        isExporting = true
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                    .help("현재 세트의 문항을 CSV 파일로 저장합니다.")
                }
                .frame(width: 170)
            }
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
                .help("새 단어/문장 카드를 입력할 준비 상태로 전환합니다.")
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
                            .help("이 카드를 선택해 편집합니다.")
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
                .help(simpleEntryMode ? "키워드, 힌트, 메모, 태그 입력란을 엽니다." : "문항과 정답만 보이는 간단 입력 모드로 돌아갑니다.")

                if selectedCardID != nil {
                    Button("삭제") {
                        showDeleteCardConfirmation = true
                    }
                    .buttonStyle(PeachSecondaryButtonStyle())
                    .help("현재 선택한 카드를 삭제합니다.")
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
                .help(selectedCardID == nil ? "입력한 문항을 현재 세트에 새 카드로 추가합니다." : "현재 카드의 내용을 저장합니다.")

                Button("입력 초기화") {
                    beginNewCard()
                }
                .buttonStyle(PeachSecondaryButtonStyle())
                .help("입력 중인 카드 내용을 비우고 새 카드 입력 상태로 돌아갑니다.")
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
        if selectedSetID == nil {
            selectedSetID = store.studySets.first?.id
        }
        syncCardSelection()
    }

    private func syncCardSelection() {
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
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let imported = try store.importSets(from: url)
                selectedSetID = imported.first?.id
                setNotice("\(imported.count)개 세트를 가져왔어요.")
                syncCardSelection()
            } catch {
                setNotice(error.localizedDescription, isError: true)
            }
        case .failure(let error):
            setNotice(error.localizedDescription, isError: true)
        }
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
