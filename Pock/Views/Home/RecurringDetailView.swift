//
//  RecurringDetailView.swift
//  Pock
//

import SwiftUI

struct RecurringDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let recurringID: UUID

    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var item: RecurringTransaction? {
        store.recurring(id: recurringID)
    }

    private var posted: [Transaction] {
        store.transactions(forRecurring: recurringID)
    }

    var body: some View {
        Group {
            if let item {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        amountHeader(item)
                        details(item)
                        actions(item)
                        if !posted.isEmpty {
                            activity
                        }
                        AppDestructiveActionButton("Delete recurring") {
                            showDeleteConfirm = true
                        }
                        .disabled(item == nil)
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.screenTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
            } else {
                FullPageEmptyState(icon: .repeat, title: "Recurring transaction not found")
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Recurring")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showEdit = true }
                    .disabled(item == nil)
            }
        }
        .sheet(isPresented: $showEdit) {
            if let item {
                EditRecurringView(item: item)
            }
        }
        .deleteConfirmSheet(
            "Delete this repeat?",
            isPresented: $showDeleteConfirm,
            message: "Past entries stay. Repeats stop."
        ) {
            if let item {
                store.deleteRecurring(item)
                dismiss()
            }
        }
    }

    private func amountHeader(_ item: RecurringTransaction) -> some View {
        VStack(spacing: 10) {
            CategoryIcon(category: item.category, size: AppLayout.heroIcon)

            VStack(spacing: 6) {
                Text(signedText(for: item))
                    .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                    .foregroundStyle(item.type == .income ? AppTheme.income : AppTheme.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Text(item.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(item.statusLabel())
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(item.isActive ? AppTheme.textSecondary : AppTheme.caution)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func details(_ item: RecurringTransaction) -> some View {
        AppMetricGroup {
            AppMetricRow(title: "Category", value: item.category.title) {
                CategoryIcon(category: item.category, size: 22)
            }
            AppMetricDivider()
            AppMetricRow(title: "Type", value: item.type.title)
            AppMetricDivider()
            AppMetricRow(title: "Repeats", value: item.frequency.summary)
            AppMetricDivider()
            AppMetricRow(
                title: "Starts",
                value: item.startDate.formatted(.dateTime.day().month(.wide).year())
            )

            if let next = item.nextDueDate() {
                AppMetricDivider()
                AppMetricRow(
                    title: "Next",
                    value: next.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).year())
                )
            }

            if let end = item.endDate {
                AppMetricDivider()
                AppMetricRow(
                    title: "Ends",
                    value: end.formatted(.dateTime.day().month(.wide).year())
                )
            }

            AppMetricDivider()
            AppMetricRow(title: "Logged", value: posted.count == 1 ? "1 time" : "\(posted.count) times")
        }
    }

    private func actions(_ item: RecurringTransaction) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            AppDetailActionButton(
                item.isActive ? "Pause" : "Resume",
                icon: item.isActive ? .playerPause : .playerPlay
            ) {
                store.setRecurringActive(item, isActive: !item.isActive)
            }
            AppDetailActionButton(
                "Skip next",
                icon: .playerTrackNext,
                isEnabled: item.isActive && item.nextDueDate() != nil
            ) {
                store.skipNextOccurrence(item)
            }
        }
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Logged")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            GroupedTransactionList(transactions: Array(posted.prefix(8)))
        }
    }

    private func signedText(for item: RecurringTransaction) -> String {
        let value = store.display(item.amount)
        return item.type == .income ? "+\(value)" : "−\(value)"
    }
}

struct EditRecurringView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let item: RecurringTransaction

    @State private var title: String
    @State private var type: TransactionType
    @State private var category: SpendCategory
    @State private var frequency: RecurringFrequency
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var digits: AmountDigits
    @State private var showRepeatPicker = false
    @FocusState private var isTitleFocused: Bool

    init(item: RecurringTransaction) {
        self.item = item
        _title = State(initialValue: item.title)
        _type = State(initialValue: item.type)
        _category = State(initialValue: item.category)
        _frequency = State(initialValue: item.frequency)
        _hasEndDate = State(initialValue: item.endDate != nil)
        _endDate = State(
            initialValue: item.endDate
                ?? Calendar.current.date(byAdding: .month, value: 12, to: item.startDate)
                ?? item.startDate
        )
        var amount = AmountDigits()
        amount.text = AmountDigits.text(from: item.amount)
        _digits = State(initialValue: amount)
    }

    private var categories: [SpendCategory] {
        store.pickerCategories(for: type, including: category)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && digits.value > 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                AmountEntry(
                    digits: $digits,
                    amount: store.format(digits.value),
                    currencyCode: store.currencyCode,
                    label: "Amount",
                    showsKeypad: !isTitleFocused,
                    showsConfirm: true,
                    confirmEnabled: canSave,
                    onConfirm: save
                ) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            titleField
                            typeToggle
                            categoryPicker
                            repeatRow
                        }
                        .padding(.top, 8)
                    }
                }
            }
            .sheetContentPadding()
            .sheetNavigationTitle("Edit recurring")
            .sheetCloseButton { dismiss() }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTitleFocused = false }
                }
            }
            .onChange(of: type) { _, newValue in
                let visible = store.visibleCategories(for: newValue)
                if !visible.contains(category) {
                    category = visible.first ?? SpendCategory.defaults(for: newValue)[0]
                }
            }
            .sheet(isPresented: $showRepeatPicker) {
                RepeatPickerSheet(
                    frequency: frequencyBinding,
                    hasEndDate: $hasEndDate,
                    endDate: $endDate,
                    startDate: item.startDate,
                    includeNever: false
                )
            }
        }
        .sheetPresentation()
    }

    private var frequencyBinding: Binding<RecurringFrequency?> {
        Binding(
            get: { frequency },
            set: { newValue in
                if let newValue {
                    frequency = newValue
                }
            }
        )
    }

    private var titleField: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Name", text: $title)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .submitLabel(.done)
                .focused($isTitleFocused)
                .onSubmit { isTitleFocused = false }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(AppTheme.inputSurface, in: Capsule())
    }

    private var typeToggle: some View {
        TransactionTypePicker(selection: $type)
    }

    private var categoryPicker: some View {
        CategoryChipPicker(
            categories: categories,
            selected: category,
            tint: type.saveTint,
            onSelect: { category = $0 }
        )
    }

    private var repeatRow: some View {
        Button {
            showRepeatPicker = true
        } label: {
            HStack(spacing: 10) {
                AppIcon(.repeat)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                Text(frequency.title)
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("·")
                    .foregroundStyle(AppTheme.textSecondary)
                Text(repeatCaption)
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(AppTheme.inputSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Repeat")
        .accessibilityValue("\(frequency.title), \(repeatCaption)")
    }

    private var repeatCaption: String {
        if hasEndDate {
            return "Until \(endDate.formatted(.dateTime.day().month(.abbreviated).year()))"
        }
        return "No end date"
    }

    private func save() {
        guard canSave else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = item
        updated.title = trimmed
        updated.note = item.note == item.title ? trimmed : item.note
        updated.amount = store.currencyCode == "IDR" ? digits.value.rounded() : digits.value
        updated.type = type
        updated.category = category
        updated.frequency = frequency
        updated.endDate = hasEndDate ? Calendar.current.startOfDay(for: endDate) : nil
        store.updateRecurring(updated)
        dismiss()
    }
}

#Preview {
    NavigationStack {
        RecurringDetailView(recurringID: UUID())
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
