//
//  AddTransactionView.swift
//  Pock
//

import SwiftUI

struct AddTransactionView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    @State private var type: TransactionType
    @State private var category: SpendCategory?
    @State private var date = Date.now
    @State private var note = ""
    @State private var digits = AmountDigits()
    @State private var showDatePicker = false
    @State private var showCategoryPicker = false
    @State private var showRepeatPicker = false
    @State private var frequency: RecurringFrequency?
    @State private var hasEndDate = false
    @State private var endDate = Calendar.current.date(byAdding: .month, value: 12, to: .now) ?? .now
    @State private var merchantPulse = 0
    @State private var showScan = false
    @State private var dismissAfterScanSave = false
    @State private var showUpgrade = false
    @State private var categoryNudge = 0
    @State private var accountID: UUID?
    @State private var showAccountPicker = false
    @FocusState private var isNoteFocused: Bool

    private let existing: Transaction?

    init(
        initialType: TransactionType = .expense,
        initialDate: Date = .now,
        initialCategory: SpendCategory? = nil,
        initialFrequency: RecurringFrequency? = nil
    ) {
        existing = nil
        _type = State(initialValue: initialType)
        _date = State(initialValue: initialDate)
        _category = State(initialValue: initialCategory)
        _frequency = State(initialValue: initialFrequency)
    }

    init(existing transaction: Transaction) {
        existing = transaction
        _type = State(initialValue: transaction.type)
        _category = State(initialValue: transaction.category)
        _date = State(initialValue: transaction.date)
        _note = State(initialValue: Self.noteDraft(for: transaction))
        _digits = State(initialValue: AmountDigits(text: AmountDigits.text(from: transaction.amount)))
        _accountID = State(initialValue: transaction.accountID)
    }

    private var isEditing: Bool { existing != nil }

    private var currentValue: Double {
        digits.value
    }

    private var canSave: Bool {
        category != nil && currentValue > 0
    }

    private var categories: [SpendCategory] {
        store.pickerCategories(for: type, including: category)
    }

    private var merchantSuggestions: [RecentMerchant] {
        guard !isEditing, let category else { return [] }
        return store.recentMerchants(type: type, category: category)
    }

    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    private var dateDisplayText: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.component(.year, from: date) == calendar.component(.year, from: .now) {
            return date.formatted(.dateTime.day().month(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    private var saveTint: Color {
        type.saveTint
    }

    var body: some View {
        NavigationStack {
                VStack(spacing: 0) {
                    AmountEntry(
                        digits: $digits,
                        amount: store.format(currentValue),
                        currencyCode: store.currencyCode,
                        showsKeypad: !isNoteFocused
                    ) {
                        VStack(spacing: 0) {
                            Spacer(minLength: isNoteFocused ? 0 : (merchantSuggestions.isEmpty ? 12 : 8))

                            VStack(alignment: .leading, spacing: 8) {
                                metaFields
                                if !merchantSuggestions.isEmpty {
                                    merchantRow
                                }
                            }
                        }
                    }
                    .simultaneousGesture(typeSwipeGesture)

                    HStack(spacing: 10) {
                        if !isEditing {
                            scanButton
                        }

                        SaveButton(
                            title: saveTitle,
                            enabled: canSave,
                            tint: saveTint,
                            hint: saveHint,
                            onSave: confirmSave,
                            onBlocked: handleBlockedSave
                        )
                    }
                    .padding(.top, 10)
                }
                .sheetContentPadding()
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(AppTheme.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .sheetCloseButton { dismiss() }
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        TransactionTypePicker(selection: $type)
                            .frame(width: 248)
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { isNoteFocused = false }
                    }
                }
                .onChange(of: type) { _, newValue in
                    if frequency == nil, date > .now {
                        date = .now
                    }
                    if let category, !store.visibleCategories(for: newValue).contains(category) {
                        self.category = isEditing ? nil : store.lastCategory(for: newValue)
                    }
                }
                .animation(.snappy(duration: 0.22), value: merchantSuggestions.map(\.id))
                .animation(.snappy(duration: 0.22), value: type)
                .sensoryFeedback(.selection, trigger: type)
                .sensoryFeedback(.selection, trigger: merchantPulse)
                .sheet(isPresented: $showDatePicker) {
                    datePickerSheet
                }
                .sheet(isPresented: $showCategoryPicker) {
                    CategoryPickerSheet(categories: categories, selection: $category, tint: saveTint)
                }
                .sheet(isPresented: $showRepeatPicker) {
                    RepeatPickerSheet(
                        frequency: $frequency,
                        hasEndDate: $hasEndDate,
                        endDate: $endDate,
                        startDate: date
                    )
                }
                .sheet(isPresented: $showAccountPicker) {
                    AccountPickerSheet(
                        title: accountPickerLabel,
                        selection: $accountID
                    )
                }
                .sheet(isPresented: $showScan, onDismiss: {
                    guard dismissAfterScanSave else { return }
                    dismissAfterScanSave = false
                    dismiss()
                }) {
                    ScanTransactionsView(onSaveComplete: {
                        dismissAfterScanSave = true
                    })
                }
                .onChange(of: frequency) { _, newValue in
                    if newValue == nil, date > .now {
                        date = .now
                    }
                }
                .upgradeProSheet($showUpgrade)
                .onAppear {
                    if !isEditing {
                        if accountID == nil {
                            accountID = store.mainAccount?.id
                        }
                        if category == nil {
                            category = store.lastCategory(for: type)
                        }
                    }
                }
        }
        .composerScreenChrome()
    }

    private var needsCategory: Bool {
        category == nil && currentValue > 0
    }

    private var categoryRow: some View {
        Button {
            isNoteFocused = false
            showCategoryPicker = true
        } label: {
            HStack(spacing: 10) {
                AppIcon(.layoutGrid)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(needsCategory ? saveTint : AppTheme.textSecondary)
                Text("Category")
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                if let category {
                    CategoryIcon(category: category, size: 22)
                    Text(category.title)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                } else {
                    Text("Choose a category")
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(needsCategory ? saveTint : AppTheme.textSecondary)
                        .lineLimit(1)
                }
                AppIcon(.selector)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .frame(height: Layout.fieldHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Category")
        .accessibilityValue(category?.title ?? "Not selected")
        .accessibilityHint(needsCategory ? "Required. Choose a category to save." : "Choose a category")
        .modifier(NudgeShake(trigger: categoryNudge))
        .animation(.snappy(duration: 0.22), value: needsCategory)
    }

    private var merchantRow: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("Recent")
                .font(.app(size: AppType.caption, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .fixedSize()

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(merchantSuggestions) { merchant in
                        merchantChip(merchant)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent")
        .accessibilityHint("Recent names for this category")
    }

    private func merchantChip(_ merchant: RecentMerchant) -> some View {
        let selected = note.localizedCaseInsensitiveCompare(merchant.title) == .orderedSame

        return Button {
            apply(merchant)
        } label: {
            Text(merchant.title)
                .font(.app(size: AppType.caption, weight: .semibold))
                .foregroundStyle(selected ? saveTint : AppTheme.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(
                    selected ? saveTint.opacity(0.14) : AppTheme.inputSurface,
                    in: Capsule()
                )
                .overlay {
                    Capsule()
                        .strokeBorder(selected ? saveTint : .clear, lineWidth: 1.5)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(merchant.title)
        .accessibilityValue(store.format(merchant.amount))
        .accessibilityHint("Fills this name and last amount")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func apply(_ merchant: RecentMerchant) {
        withAnimation(.snappy(duration: 0.22)) {
            note = merchant.title
            digits.text = AmountDigits.text(from: merchant.amount)
        }
        merchantPulse += 1
    }

    private var dateRow: some View {
        HStack(spacing: 8) {
            Button {
                showDatePicker = true
            } label: {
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

            if !isEditing {
                Button {
                    requestRepeat()
                } label: {
                    HStack(spacing: 5) {
                        AppIcon(.repeat)
                            .font(.system(size: 13, weight: .semibold))
                        if let frequency {
                            Text(frequency.title)
                                .font(.app(size: AppType.footnote, weight: .semibold))
                        }
                    }
                    .foregroundStyle(frequency == nil ? AppTheme.textSecondary : AppTheme.accent)
                    .padding(.horizontal, frequency == nil ? 0 : 10)
                    .frame(width: frequency == nil ? 28 : nil, height: 28)
                    .background(
                        (frequency == nil ? AppTheme.divider : AppTheme.accentSoft),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .layoutPriority(1)
                .accessibilityLabel(frequency == nil ? "Does not repeat" : "Repeats \(frequency!.title.lowercased())")
                .accessibilityHint("Choose how often this transaction repeats")
            }

            Button {
                if isToday {
                    date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? date
                } else {
                    date = .now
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
        .frame(height: Layout.fieldHeight)
        .animation(.snappy(duration: 0.22), value: frequency)
    }

    private var accountPickerLabel: String {
        switch type {
        case .expense: "Paid from"
        case .income: "Received to"
        }
    }

    private var selectedAccount: Account? {
        store.account(id: accountID)
    }

    private var metaFields: some View {
        VStack(spacing: 0) {
            categoryRow
            Divider()
                .padding(.leading, 40)
            dateRow
            Divider()
                .padding(.leading, 40)
            if !store.accounts.isEmpty {
                accountRow
                Divider()
                    .padding(.leading, 40)
            }
            notesRow
        }
        .appOutlined()
    }

    private var accountRow: some View {
        Button {
            showAccountPicker = true
        } label: {
            HStack(spacing: 10) {
                AppIcon(.wallet)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Text(accountPickerLabel)
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                if let selectedAccount {
                    AccountIconBadge(account: selectedAccount, size: 22)
                    Text(selectedAccount.displayName)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                } else {
                    Text("Not selected")
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                AppIcon(.selector)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .frame(height: Layout.fieldHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accountPickerLabel)
        .accessibilityValue(selectedAccount?.displayName ?? "Not selected")
        .accessibilityHint("Account selection is optional")
    }

    private var notesRow: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Notes...", text: $note)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .submitLabel(.done)
                .focused($isNoteFocused)
                .onSubmit { isNoteFocused = false }
        }
        .padding(.horizontal, 14)
        .frame(height: Layout.fieldHeight)
    }

    private var typeSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 28)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy), abs(dx) > 56 else { return }
                // Swipe left → Income, swipe right → Expense (matches segment order).
                if dx < 0, type == .expense {
                    type = .income
                } else if dx > 0, type == .income {
                    type = .expense
                }
            }
    }

    private var saveTitle: LocalizedStringKey {
        if category == nil, currentValue > 0 { return "Choose a category" }
        return "Save"
    }

    private var saveHint: String {
        if currentValue <= 0 && category == nil {
            return "Enter an amount and choose a category"
        }
        if currentValue <= 0 {
            return "Enter an amount"
        }
        if category == nil {
            return "Choose a category"
        }
        if isEditing {
            return "Saves changes to this transaction"
        }
        if let frequency {
            return "Saves and repeats \(frequency.title.lowercased())"
        }
        return "Saves this transaction"
    }

    private func handleBlockedSave() {
        guard category == nil, currentValue > 0 else { return }
        categoryNudge += 1
    }

    private static func noteDraft(for transaction: Transaction) -> String {
        if !transaction.note.isEmpty { return transaction.note }
        if transaction.title != transaction.category.title { return transaction.title }
        return ""
    }

    private var datePickerUpperBound: Date {
        if frequency != nil {
            return Calendar.current.date(byAdding: .year, value: 5, to: .now) ?? .now
        }
        return .now
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                "Date",
                selection: $date,
                in: ...datePickerUpperBound,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(SheetLayout.horizontal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDatePicker = false }
                }
            }
        }
        .sheetPresentation(detents: [.medium])
    }

    private func confirmSave() {
        guard canSave else { return }
        save()
    }

    private func save() {
        guard let category, currentValue > 0 else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmedNote.isEmpty ? category.title : trimmedNote

        if let existing {
            var updated = existing
            updated.title = title
            updated.amount = currentValue
            updated.type = type
            updated.category = category
            updated.date = date
            updated.note = trimmedNote
            updated.accountID = accountID
            store.update(updated)
        } else if let frequency {
            if !proStore.allows(.recurring, used: store.recurrings.count, demo: store.isDemoMode) {
                showUpgrade = true
                return
            }
            let ends = hasEndDate ? max(Calendar.current.startOfDay(for: endDate), Calendar.current.startOfDay(for: date)) : nil
            store.addRecurring(
                RecurringTransaction(
                    title: title,
                    amount: currentValue,
                    type: type,
                    category: category,
                    note: trimmedNote,
                    frequency: frequency,
                    startDate: date,
                    endDate: ends
                )
            )
        } else {
            store.add(
                Transaction(
                    title: title,
                    amount: currentValue,
                    type: type,
                    category: category,
                    date: date,
                    note: trimmedNote,
                    accountID: accountID
                )
            )
        }

        if !isEditing {
            store.rememberLastCategory(category, for: type)
            AppReviewPrompt.recordSuccessfulCreates(demoMode: store.isDemoMode)
        }

        PockSiri.donate(amount: currentValue, type: type, category: category, note: trimmedNote)

        isNoteFocused = false
        dismiss()
        AppReviewPrompt.presentIfPending()
    }

    private var scanButton: some View {
        Button(action: requestScan) {
            AppIcon(.scan, size: 20)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 56, height: 56)
                .background(AppTheme.accentSoft, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Scan receipt or sheet")
        .accessibilityHint("Scan a receipt, photo, or file")
    }

    private func requestScan() {
        guard proStore.allowsScan(demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        showScan = true
    }

    private func requestRepeat() {
        if frequency == nil,
           !proStore.allows(.recurring, used: store.recurrings.count, demo: store.isDemoMode) {
            showUpgrade = true
            return
        }
        showRepeatPicker = true
    }
}

private enum Layout {
    static let fieldHeight: CGFloat = 44
}

private struct NudgeShake: ViewModifier {
    var trigger: Int

    func body(content: Content) -> some View {
        content
            .phaseAnimator([0, -7, 7, -5, 5, 0], trigger: trigger) { view, offset in
                view.offset(x: offset)
            } animation: { _ in
                .easeInOut(duration: 0.045)
            }
    }
}

#Preview {
    AddTransactionView()
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
