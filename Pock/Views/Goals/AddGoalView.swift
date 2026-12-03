//
//  AddGoalView.swift
//  Pock
//

import SwiftUI

struct AddGoalView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    var goal: FinancialGoal?

    @State private var name: String
    @State private var kind: GoalKind
    @State private var digits: AmountDigits
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    @State private var showDatePicker = false
    @State private var showKindPicker = false
    @State private var showUpgrade = false
    @FocusState private var isNameFocused: Bool

    init(goal: FinancialGoal? = nil) {
        self.goal = goal
        _name = State(initialValue: goal?.name ?? "")
        _kind = State(initialValue: goal?.kind ?? .emergency)
        var amount = AmountDigits()
        if let goal {
            amount.text = AmountDigits.text(from: goal.targetAmount)
        }
        _digits = State(initialValue: amount)
        _hasDeadline = State(initialValue: goal?.deadline != nil)
        _deadline = State(
            initialValue: goal?.deadline
                ?? Calendar.current.date(byAdding: .month, value: 3, to: .now)
                ?? .now
        )
    }

    private var isEditing: Bool { goal != nil }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && digits.value > 0
    }

    private var deadlineDisplayText: String {
        guard hasDeadline else { return "None" }
        let calendar = Calendar.current
        if calendar.component(.year, from: deadline) == calendar.component(.year, from: .now) {
            return deadline.formatted(.dateTime.day().month(.abbreviated))
        }
        return deadline.formatted(.dateTime.day().month(.abbreviated).year())
    }

    var body: some View {
        NavigationStack {
                VStack(spacing: 0) {
                    AmountEntry(
                        digits: $digits,
                        amount: store.format(digits.value),
                        currencyCode: store.currencyCode,
                        showsKeypad: !isNameFocused
                    ) {
                        VStack(spacing: 0) {
                            Spacer(minLength: isNameFocused ? 0 : 12)

                            metaFields
                        }
                    }

                    SlideToSave(
                        enabled: canSave,
                        title: isEditing ? "Slide to update" : "Slide to save",
                        hint: saveHint,
                        onSave: save
                    )
                    .padding(.top, 10)
                }
                .sheetContentPadding()
                .sheetNavigationTitle(isEditing ? "Edit goal" : "New goal")
                .toolbarBackground(AppTheme.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .sheetCloseButton { dismiss() }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { isNameFocused = false }
                    }
                }
                .upgradeProSheet($showUpgrade)
                .sheet(isPresented: $showKindPicker) {
                    GoalKindPickerSheet(selection: $kind)
                }
                .sheet(isPresented: $showDatePicker) {
                    datePickerSheet
                }
        }
        .composerScreenChrome()
    }

    private var saveHint: String {
        if digits.value <= 0 && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a name and target amount"
        }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a goal name"
        }
        if digits.value <= 0 {
            return "Enter a target amount"
        }
        return isEditing ? "Saves changes to this goal" : "Saves this goal"
    }

    private var metaFields: some View {
        VStack(spacing: 0) {
            nameRow
            Divider()
                .padding(.leading, 40)
            kindRow
            Divider()
                .padding(.leading, 40)
            deadlineRow
        }
        .appOutlined()
    }

    private var nameRow: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField("Goal name", text: $name)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .submitLabel(.done)
                .focused($isNameFocused)
                .onSubmit { isNameFocused = false }
        }
        .padding(.horizontal, 14)
        .frame(height: Layout.fieldHeight)
    }

    private var kindRow: some View {
        Button {
            isNameFocused = false
            showKindPicker = true
        } label: {
            HStack(spacing: 10) {
                AppIcon(.layoutGrid)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Type")
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 8)
                GoalKindIcon(kind: kind, size: 22)
                Text(kind.title)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                AppIcon(.selector)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
            .padding(.horizontal, 14)
            .frame(height: Layout.fieldHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Type")
        .accessibilityValue(kind.title)
    }

    private var deadlineRow: some View {
        HStack(spacing: 8) {
            Button {
                isNameFocused = false
                if !hasDeadline { hasDeadline = true }
                showDatePicker = true
            } label: {
                HStack(spacing: 10) {
                    AppIcon(.calendar)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("Deadline")
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer(minLength: 0)
                    Text(deadlineDisplayText)
                        .font(.app(size: 15, weight: .semibold))
                        .foregroundStyle(hasDeadline ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .lineLimit(1)
                    AppIcon(.selector)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Deadline")
            .accessibilityValue(deadlineDisplayText)

            if hasDeadline {
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        hasDeadline = false
                    }
                } label: {
                    Text("Clear")
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AppTheme.accentSoft, in: Capsule())
                }
                .buttonStyle(.plain)
                .layoutPriority(1)
                .accessibilityLabel("Clear deadline")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: Layout.fieldHeight)
        .animation(.snappy(duration: 0.22), value: hasDeadline)
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                "Deadline",
                selection: $deadline,
                in: Date.now...,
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

    private func save() {
        guard canSave else { return }
        if !isEditing,
           !proStore.allows(.goals, used: store.goals.count, demo: store.isDemoMode) {
            showUpgrade = true
            return
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = store.currencyCode == "IDR" ? digits.value.rounded() : digits.value

        if var existing = goal {
            existing.name = trimmed
            existing.targetAmount = target
            existing.kind = kind
            existing.deadline = hasDeadline ? deadline : nil
            store.updateGoal(existing)
        } else {
            store.addGoal(
                FinancialGoal(
                    name: trimmed,
                    targetAmount: target,
                    kind: kind,
                    deadline: hasDeadline ? deadline : nil
                )
            )
        }
        isNameFocused = false
        dismiss()
    }
}

private enum Layout {
    static let fieldHeight: CGFloat = 44
}

private struct GoalKindPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: GoalKind

    private let kinds = Array(GoalKind.allCases)

    private var style: AppSheetStyle {
        kinds.count <= 5 ? .compactPicker : .picker
    }

    var body: some View {
        AppBottomSheet(title: "Type", style: style) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(kinds) { kind in
                        Button {
                            selection = kind
                            dismiss()
                        } label: {
                            HStack(spacing: AppLayout.rowIconSpacing) {
                                GoalKindIcon(kind: kind, size: AppLayout.rowIcon)
                                Text(kind.title)
                                    .font(.app(size: AppType.headline, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                if selection == kind {
                                    AppIcon(.check)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                            .appRow()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == kind ? .isSelected : [])
                        .appRowSeparator(visible: !kinds.isLast(kind))
                    }
                }
                .appGrouped()
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
            }
        }
    }
}

#Preview {
    AddGoalView()
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
