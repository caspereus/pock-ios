//
//  ScanTransactionsView.swift
//  Pock
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

struct ScanTransactionsView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    /// Called after a successful save, before this sheet dismisses.
    /// Use to also dismiss a host composer (e.g. Add Transaction → Home).
    var onSaveComplete: (() -> Void)? = nil

    @State private var drafts: [ScanDraft] = []
    @State private var phase: Phase = .pick
    @State private var errorMessage: String?
    @State private var showCamera = false
    @State private var showPhotos = false
    @State private var showImporter = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var editingID: ScanDraft.ID?
    @State private var activeAmountID: ScanDraft.ID?
    @State private var amountDigits = AmountDigits()
    @State private var showUpgrade = false
    @State private var datePickerDraftID: ScanDraft.ID?
    @State private var pickSheetHeight: CGFloat = 320
    @State private var sheetDetent: PresentationDetent = .height(320)
    @FocusState private var focusedDraftField: ScanDraftField?

    private enum Phase: Equatable {
        case pick
        case working(ScanProcessingStage)
        case review

        /// Coarse kind for sheet transitions — ignore stage changes so the
        /// centered loading hero does not animate on every progress tick.
        var kind: Int {
            switch self {
            case .pick: 0
            case .working: 1
            case .review: 2
            }
        }
    }

    private var selectedDrafts: [ScanDraft] {
        drafts.filter(\.isSelected).filter(\.canSave)
    }

    private var service: TransactionScanService {
        TransactionScanService(
            currencyCode: store.currencyCode,
            transactions: store.transactions,
            // Cloud assist UI is hidden; prefer on-device Apple Intelligence for now.
            cloudAssist: .disabled
        )
    }

    private var phaseTitle: String {
        switch phase {
        case .pick, .working:
            "Scan"
        case .review:
            "Review"
        }
    }

    /// Inline nav chrome inside a height detent.
    private static let pickNavChrome: CGFloat = 56

    private var pickDetent: PresentationDetent { .height(pickSheetHeight) }

    var body: some View {
        // One NavigationStack for every phase. Photos/Files used to swap a
        // fit-height shell for a separate form shell; the loading hero laid out
        // during that rebuild and drifted off-center.
        NavigationStack {
            phaseContent
                .frame(
                    maxWidth: .infinity,
                    maxHeight: phase.kind == 0 ? nil : .infinity,
                    alignment: .top
                )
                .background(AppTheme.background)
                .sheetNavigationTitle(phaseTitle)
                .sheetCloseButton { dismiss() }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { focusedDraftField = nil }
                    }
                }
                .onChange(of: focusedDraftField) { _, newValue in
                    if newValue != nil { activeAmountID = nil }
                }
        }
        .appReadableWidth()
        .frame(maxWidth: .infinity)
        .presentationDetents([pickDetent, .large], selection: $sheetDetent)
        .presentationDragIndicator(.visible)
        .appSheetCornerRadius()
        .appSheetPresentationBackground()
        .containerBackground(.clear, for: .navigation)
        .presentationCompactAdaptation(.sheet)
        .presentationSizing(.page)
        .onChange(of: phase.kind) { _, kind in
            sheetDetent = kind == 0 ? pickDetent : .large
        }
        .onChange(of: pickSheetHeight) { _, _ in
            guard phase.kind == 0 else { return }
            sheetDetent = pickDetent
        }
        .onChange(of: sheetDetent) { _, detent in
            // Keep processing/review locked to large so a drag doesn't squash the hero.
            guard phase.kind != 0, detent != .large else { return }
            sheetDetent = .large
        }
        .upgradeProSheet($showUpgrade)
        .onAppear {
            proStore.refreshScanUsage()
            consumePendingScanIfNeeded()
        }
        .alert(
            "Couldn't scan",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .photosPicker(
            isPresented: $showPhotos,
            selection: $photoItems,
            maxSelectionCount: 8,
            matching: .images
        )
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await importPhotos(items) }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [
                .image,
                .pdf,
                .commaSeparatedText,
                .plainText,
            ],
            allowsMultipleSelection: false
        ) { result in
            Task { await importFile(result) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            DocumentCameraView(
                onScan: { images in
                    // Expand to the loading shell before the camera dismisses,
                    // so the hero is already centered when the cover goes away.
                    beginWorking(.readingPage)
                    showCamera = false
                    Task { await scanImages(images) }
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch phase {
        case .pick:
            sourceList
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
                .padding(.bottom, SheetLayout.bottom)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    guard newHeight > 0 else { return }
                    let next = newHeight + Self.pickNavChrome
                    guard abs(next - pickSheetHeight) > 1 else { return }
                    pickSheetHeight = next
                    if phase.kind == 0 {
                        sheetDetent = .height(next)
                    }
                }
        case .working(let stage):
            workingView(stage)
                .padding(.horizontal, SheetLayout.horizontal)
        case .review:
            reviewList
                .sheetContentPadding()
        }
    }

    private var canUseCamera: Bool {
        VNDocumentCameraViewController.isSupported
    }

    private var sourceList: some View {
        VStack(alignment: .leading, spacing: 12) {
            FreeLimitBanner(
                limit: .scans,
                used: proStore.scansUsedThisMonth,
                demo: store.isDemoMode,
                alwaysVisible: true
            ) {
                showUpgrade = true
            }

            AppGrouped {
                if canUseCamera {
                    sourceRow(
                        title: "Camera",
                        subtitle: "Snap a receipt or statement",
                        icon: .camera,
                        showsSeparator: true
                    ) {
                        requestScan { showCamera = true }
                    }
                }

                sourceRow(
                    title: "Photos",
                    subtitle: "Choose from your library",
                    icon: .photo,
                    showsSeparator: true
                ) {
                    requestScan { showPhotos = true }
                }

                sourceRow(
                    title: "Files",
                    subtitle: "PDF, image, or CSV",
                    icon: .file,
                    showsSeparator: false
                ) {
                    requestScan { showImporter = true }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func workingView(_ stage: ScanProcessingStage) -> some View {
        // Frame-center the intrinsic stack (no Spacers). Spacers redistribute
        // while the pick→form detent grows and make the hero drift; alignment
        // keeps the same center point as the sheet expands.
        VStack(spacing: 14) {
            PockScanLoadingIcon()
            PockScanLoadingText()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .transaction { $0.animation = nil }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(stage.title)
    }

    private var reviewSaveTitle: LocalizedStringKey {
        selectedDrafts.count <= 1 ? "Save" : "Save \(selectedDrafts.count)"
    }

    private var reviewSaveTint: Color {
        let types = Set(selectedDrafts.map(\.type))
        if types == [.income] { return AppTheme.income }
        return AppTheme.accent
    }

    /// Prefer cloud, then Apple Intelligence, when a batch mixed engines across pages.
    private var reviewLabelEngine: ScanLabelEngine {
        let engines = Set(drafts.map(\.labelEngine))
        if engines.contains(.cloud) { return .cloud }
        if engines.contains(.appleIntelligence) { return .appleIntelligence }
        return .onDevice
    }

    private var reviewList: some View {
        VStack(spacing: 0) {
            if drafts.count == 1, let index = drafts.indices.first {
                singleDraftReview(index: index)
            } else {
                multiDraftReview
            }

            SaveButton(
                title: reviewSaveTitle,
                enabled: !selectedDrafts.isEmpty,
                tint: reviewSaveTint,
                hint: selectedDrafts.isEmpty ? "Select at least one transaction" : "Saves selected transactions",
                onSave: saveSelected
            )
            .padding(.top, 10)
        }
        .sheet(isPresented: Binding(
            get: { datePickerDraftID != nil },
            set: { if !$0 { datePickerDraftID = nil } }
        )) {
            scanDatePickerSheet
        }
    }

    private var reviewLabelSourceCaption: some View {
        HStack(spacing: 6) {
            AppIcon(.sparkles, size: 12)
            Text(reviewLabelEngine.reviewCaption)
                .font(.app(size: AppType.caption, weight: .semibold))
        }
        .foregroundStyle(AppTheme.textSecondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(reviewLabelEngine.reviewCaption)
    }

    private var scanDatePickerSheet: some View {
        NavigationStack {
            Group {
                if let id = datePickerDraftID,
                   let index = drafts.firstIndex(where: { $0.id == id }) {
                    DatePicker(
                        "Date",
                        selection: $drafts[index].date,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(SheetLayout.horizontal)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { datePickerDraftID = nil }
                }
            }
        }
        .sheetPresentation(detents: [.medium])
    }

    private func singleDraftReview(index: Int) -> some View {
        let draft = drafts[index]
        let categories = store.pickerCategories(for: draft.type, including: draft.category)

        return AmountEntry(
            digits: amountDigitsBinding(for: index),
            amount: store.format(draft.amount),
            currencyCode: store.currencyCode,
            showsKeypad: focusedDraftField == nil
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    reviewLabelSourceCaption

                    TransactionTypePicker(selection: $drafts[index].type)
                        .onChange(of: drafts[index].type) { _, newValue in
                            if !SpendCategory.defaults(for: newValue).contains(drafts[index].category) {
                                drafts[index].category = SpendCategory.defaults(for: newValue).first ?? .other
                            }
                        }

                    ScanDraftMetaFields(
                        draft: $drafts[index],
                        formattedAmount: store.format(draft.amount),
                        showsAmount: false,
                        isEditingAmount: false,
                        focusedField: $focusedDraftField,
                        onEditAmount: {},
                        onEditDate: { datePickerDraftID = draft.id }
                    )

                    CategoryChipPicker(
                        categories: categories,
                        selected: draft.category,
                        tint: draft.type.saveTint,
                        onSelect: { drafts[index].category = $0 }
                    )
                }
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            syncAmountDigits(from: draft)
        }
    }

    private var multiDraftReview: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    reviewLabelSourceCaption
                    AppGroupedSectionLabel("\(selectedDrafts.count) of \(drafts.count) selected")

                    AppGrouped {
                        ForEach($drafts) { $draft in
                            ScanDraftRow(
                                draft: $draft,
                                formattedAmount: store.format(draft.amount),
                                categories: store.pickerCategories(for: draft.type, including: draft.category),
                                isExpanded: editingID == draft.id,
                                isEditingAmount: activeAmountID == draft.id,
                                focusedField: $focusedDraftField,
                                onToggleExpand: {
                                    focusedDraftField = nil
                                    activeAmountID = nil
                                    withAnimation(.snappy(duration: 0.22)) {
                                        editingID = editingID == draft.id ? nil : draft.id
                                    }
                                },
                                onEditAmount: { beginEditingAmount(draft.id) },
                                onEditDate: { datePickerDraftID = draft.id }
                            )
                            .appRowSeparator(visible: drafts.last?.id != draft.id, inset: 56)
                        }
                    }
                }
                .padding(.top, SheetLayout.header)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)

            if let activeAmountID {
                HStack {
                    Text("Amount")
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Button("Done") { self.activeAmountID = nil }
                        .font(.app(size: AppType.footnote, weight: .semibold))
                }
                .padding(.top, 4)

                AmountKeypad(
                    showsConfirm: false,
                    showsDecimal: store.currencyCode != "IDR",
                    onDigit: { digit in editAmount(activeAmountID) { $0.inputDigit(digit) } },
                    on000: { editAmount(activeAmountID) { $0.input000() } },
                    onDecimal: { editAmount(activeAmountID) { $0.inputDecimal() } },
                    onBackspace: { editAmount(activeAmountID) { $0.backspace() } },
                    onClear: { editAmount(activeAmountID) { $0.clear() } }
                )
            }
        }
    }

    private func amountDigitsBinding(for index: Int) -> Binding<AmountDigits> {
        Binding(
            get: { amountDigits },
            set: { next in
                amountDigits = next
                guard drafts.indices.contains(index) else { return }
                drafts[index].amount = next.value
            }
        )
    }

    private func syncAmountDigits(from draft: ScanDraft) {
        amountDigits.text = AmountDigits.text(from: draft.amount)
    }

    private func sourceRow(
        title: String,
        subtitle: String,
        icon: AppIconName,
        showsSeparator: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: AppLayout.rowIconSpacing) {
                AppIcon(icon, size: 18)
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                    .background(AppTheme.accentSoft, in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)

                    Text(subtitle)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.4))
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(subtitle)
        .appRowSeparator(visible: showsSeparator, inset: AppLayout.separatorInset)
    }

    private func requestScan(_ start: () -> Void) {
        proStore.refreshScanUsage()
        guard proStore.allowsScan(demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        start()
    }

    /// Runs when Shortcuts (or another App Intent) queued a screenshot/photo into the App Group.
    private func consumePendingScanIfNeeded() {
        let urls = PockPendingScan.pendingURLs()
        guard !urls.isEmpty else { return }

        var images: [UIImage] = []
        for url in urls {
            if let image = UIImage(contentsOfFile: url.path) {
                images.append(image)
            }
        }
        PockPendingScan.clear()

        guard !images.isEmpty else {
            errorMessage = ScanExtractError.unreadableFile.localizedDescription
            return
        }

        requestScan {
            Task { await scanImages(images) }
        }
    }

    private func scanImages(_ images: [UIImage]) async {
        guard !images.isEmpty else { return }
        await runScan(starting: .readingPage) { onProgress in
            try await service.drafts(fromImages: images, onProgress: onProgress)
        }
    }

    private func importPhotos(_ items: [PhotosPickerItem]) async {
        defer { photoItems = [] }
        // Enter loading before transferable load — Photos dismisses onto the
        // centered hero instead of flashing the compact picker again.
        beginWorking(.readingPage)
        showPhotos = false

        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                images.append(image)
            }
        }
        guard !images.isEmpty else {
            returnToPick(error: ScanExtractError.unreadableFile.localizedDescription)
            return
        }
        await scanImages(images)
    }

    private func importFile(_ result: Result<[URL], Error>) async {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            beginWorking(.readingFile)
            await runScan(starting: .readingFile) { onProgress in
                try await service.drafts(fromFile: url, onProgress: onProgress)
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func beginWorking(_ stage: ScanProcessingStage) {
        phase = .working(stage)
        sheetDetent = .large
    }

    private func returnToPick(error: String? = nil) {
        phase = .pick
        sheetDetent = pickDetent
        if let error {
            errorMessage = error
        }
    }

    private func runScan(
        starting: ScanProcessingStage,
        work: @escaping (@escaping ScanProgressHandler) async throws -> [ScanDraft]
    ) async {
        beginWorking(starting)
        do {
            let result = try await work { stage in
                guard case .working = phase else { return }
                // No animation: stage only feeds accessibility, and animating
                // `.working` rebuilds would nudge the centered loading hero.
                phase = .working(stage)
            }
            drafts = result
            editingID = result.count == 1 ? result[0].id : nil
            if let first = result.first {
                syncAmountDigits(from: first)
            }
            activeAmountID = nil
            focusedDraftField = nil
            phase = .review
            sheetDetent = .large
        } catch {
            returnToPick(error: error.localizedDescription)
        }
    }

    private func saveSelected() {
        let selected = selectedDrafts
        guard !selected.isEmpty else { return }
        store.add(selected.map(\.transaction))
        if !store.isDemoMode {
            proStore.recordSavedScan()
        }
        AppReviewPrompt.recordSuccessfulCreates(selected.count, demoMode: store.isDemoMode)
        onSaveComplete?()
        dismiss()
        AppReviewPrompt.presentIfPending()
    }

    private func beginEditingAmount(_ id: ScanDraft.ID) {
        guard let draft = drafts.first(where: { $0.id == id }) else { return }
        focusedDraftField = nil
        activeAmountID = id
        amountDigits.text = AmountDigits.text(from: draft.amount)
    }

    private func editAmount(_ id: ScanDraft.ID, _ change: (inout AmountDigits) -> Void) {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        change(&amountDigits)
        drafts[index].amount = amountDigits.value
    }
}

private struct ScanDraftField: Hashable {
    enum Kind: Hashable {
        case title
    }

    let id: ScanDraft.ID
    let kind: Kind
}

private struct ScanDraftRow: View {
    @Binding var draft: ScanDraft
    let formattedAmount: String
    let categories: [SpendCategory]
    var isExpanded: Bool
    var isEditingAmount: Bool
    var focusedField: FocusState<ScanDraftField?>.Binding
    var onToggleExpand: () -> Void
    var onEditAmount: () -> Void
    var onEditDate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Button {
                    draft.isSelected.toggle()
                } label: {
                    AppIcon(draft.isSelected ? .circleCheck : .circle)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(draft.isSelected ? AppTheme.accent : AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(draft.isSelected ? "Selected" : "Not selected")

                Button(action: onToggleExpand) {
                    HStack(spacing: AppLayout.rowIconSpacing) {
                        CategoryIcon(category: draft.category, size: AppLayout.rowIcon)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(draft.title)
                                .font(.app(size: AppType.headline, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)
                            Text(draft.category.title)
                                .font(.app(size: AppType.subhead, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Spacer(minLength: 8)

                        VStack(alignment: .trailing, spacing: 1) {
                            Text(formattedAmount)
                                .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                                .foregroundStyle(draft.type == .income ? AppTheme.income : AppTheme.textPrimary)
                            Text(ScanDraftDateFormatting.short(draft.date))
                                .font(.app(size: AppType.caption, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(isExpanded ? "Collapse editor" : "Edit this transaction")
            }

            if isExpanded {
                editor
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .appRow()
        .animation(.snappy(duration: 0.22), value: isExpanded)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            TransactionTypePicker(selection: $draft.type)
                .onChange(of: draft.type) { _, newValue in
                    if !SpendCategory.defaults(for: newValue).contains(draft.category) {
                        draft.category = SpendCategory.defaults(for: newValue).first ?? .other
                    }
                }

            ScanDraftMetaFields(
                draft: $draft,
                formattedAmount: formattedAmount,
                showsAmount: true,
                isEditingAmount: isEditingAmount,
                focusedField: focusedField,
                onEditAmount: onEditAmount,
                onEditDate: onEditDate
            )

            CategoryChipPicker(
                categories: categories,
                selected: draft.category,
                tint: draft.type.saveTint,
                onSelect: { draft.category = $0 }
            )
        }
        .padding(.leading, 32)
    }
}

private struct ScanDraftMetaFields: View {
    @Binding var draft: ScanDraft
    let formattedAmount: String
    var showsAmount: Bool = true
    var isEditingAmount: Bool
    var focusedField: FocusState<ScanDraftField?>.Binding
    var onEditAmount: () -> Void
    var onEditDate: () -> Void

    private var isToday: Bool {
        Calendar.current.isDateInToday(draft.date)
    }

    private var dateDisplayText: String {
        ScanDraftDateFormatting.display(draft.date)
    }

    var body: some View {
        VStack(spacing: 0) {
            titleRow
            if showsAmount {
                Divider().padding(.leading, 40)
                amountRow
            }
            Divider().padding(.leading, 40)
            dateRow
        }
        .appOutlined()
    }

    private var titleRow: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Merchant", text: $draft.title)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .submitLabel(.done)
                .focused(focusedField, equals: ScanDraftField(id: draft.id, kind: .title))
                .onSubmit { focusedField.wrappedValue = nil }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private var amountRow: some View {
        Button(action: onEditAmount) {
            HStack(spacing: 10) {
                Text("Amount")
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                Text(formattedAmount)
                    .font(.app(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(isEditingAmount ? AppTheme.accent : AppTheme.textPrimary)
                    .monospacedDigit()
                AppIcon(.selector)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(isEditingAmount ? AppTheme.accentSoft : Color.clear)
        .accessibilityLabel("Amount")
        .accessibilityValue(formattedAmount)
        .accessibilityHint(isEditingAmount ? "Editing amount" : "Edit amount")
    }

    private var dateRow: some View {
        HStack(spacing: 8) {
            Button(action: onEditDate) {
                HStack(spacing: 10) {
                    AppIcon(.calendar)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(dateDisplayText)
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Date")
            .accessibilityValue(dateDisplayText)

            Button {
                if isToday {
                    draft.date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? draft.date
                } else {
                    draft.date = .now
                }
            } label: {
                Text(isToday ? "Yesterday?" : "Today?")
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.accentSoft, in: Capsule())
            }
            .buttonStyle(.plain)
            .layoutPriority(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }
}

private enum ScanDraftDateFormatting {
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    static func display(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.component(.year, from: date) == calendar.component(.year, from: .now) {
            return date.formatted(.dateTime.day().month(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }
}

#Preview {
    ScanTransactionsView()
        .environment(TransactionStore())
}
