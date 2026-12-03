//
//  AddAccountView.swift
//  Pock
//

import SwiftUI

struct AddAccountView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var type: AccountType = .bank
    @State private var name = ""
    @State private var balanceDigits = AmountDigits()
    @State private var isEditingBalance = false
    @FocusState private var isNameFocused: Bool

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        fieldGroup {
                            labeledField("Name") {
                                TextField("e.g. Everyday", text: $name)
                                    .font(.app(size: 15, weight: .medium))
                                    .submitLabel(.done)
                                    .focused($isNameFocused)
                                    .onSubmit { isNameFocused = false }
                            }
                            Divider().padding(.leading, 14)
                            Button {
                                isNameFocused = false
                                withAnimation(.snappy(duration: 0.22)) {
                                    isEditingBalance.toggle()
                                }
                            } label: {
                                labeledField("Opening balance") {
                                    Text(store.format(balanceDigits.value))
                                        .font(.app(size: 15, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Opening balance")
                            .accessibilityValue(store.format(balanceDigits.value))
                            .accessibilityHint(
                                isEditingBalance
                                    ? "Hides the keypad"
                                    : "Shows the keypad to set balance"
                            )
                        }

                        if isEditingBalance {
                            AmountKeypad(
                                confirmEnabled: false,
                                showsConfirm: false,
                                showsDecimal: store.currencyCode.uppercased() != "IDR",
                                onDigit: { balanceDigits.inputDigit($0) },
                                on000: { balanceDigits.input000() },
                                onDecimal: { balanceDigits.inputDecimal() },
                                onBackspace: { balanceDigits.backspace() },
                                onClear: { balanceDigits.clear() }
                            )
                            .frame(maxHeight: 220)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        typeOptions
                    }
                    .padding(.top, SheetLayout.header)
                }

                Button(action: save) {
                    Text("Add account")
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            canSave ? AppTheme.accent : AppTheme.accent.opacity(0.4),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
                .padding(.top, 12)
            }
            .sheetContentPadding()
            .sheetNavigationTitle("Add account")
            .sheetCloseButton { dismiss() }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isNameFocused = false }
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isNameFocused = true
                }
            }
        }
        .sheetPresentation(.picker)
    }

    private var typeOptions: some View {
        let cases = AccountType.addFlowCases
        return AppGrouped {
            ForEach(cases) { item in
                typeRow(item)
                    .appRowSeparator(visible: !cases.isLast(item), inset: AppLayout.rowH)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Account type")
        .sensoryFeedback(.selection, trigger: type)
    }

    private func typeRow(_ item: AccountType) -> some View {
        let selected = type == item
        return Button {
            type = item
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                AppIcon(item.icon, size: 18)
                    .foregroundStyle(selected ? AppTheme.accent : AppTheme.textSecondary)
                Text(item.title)
                    .font(.app(size: 15, weight: selected ? .semibold : .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                if selected {
                    AppIcon(.check)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func fieldGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func labeledField<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .font(.app(size: AppType.footnote, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            Spacer(minLength: 12)
            content()
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
    }

    private func save() {
        // First account becomes main in the store; Net Worth defaults on — edit on detail.
        let account = Account(
            name: trimmedName,
            type: type,
            currencyCode: store.currencyCode,
            balance: balanceDigits.value,
            isMain: false,
            includeInNetWorth: true
        )
        store.addAccount(account)
        dismiss()
    }
}
