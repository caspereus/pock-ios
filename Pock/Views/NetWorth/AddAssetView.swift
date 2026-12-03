//
//  AddAssetView.swift
//  Pock
//

import SwiftUI

private enum AssetInputField: String, Hashable, Identifiable {
    case quantity
    case price
    case value

    var id: String { rawValue }
}

struct AddAssetView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    var asset: NetWorthAsset?
    var prefillKind: AssetKind?
    var prefillName: String?
    var prefillValue: Double?

    @State private var name: String
    @State private var kind: AssetKind
    @State private var quantityDigits: AmountDigits
    @State private var priceDigits: AmountDigits
    @State private var valueDigits: AmountDigits
    @State private var activeField: AssetInputField
    @State private var showKindPicker = false
    @State private var showUpgrade = false
    @FocusState private var isNameFocused: Bool

    init(
        asset: NetWorthAsset? = nil,
        prefillKind: AssetKind? = nil,
        prefillName: String? = nil,
        prefillValue: Double? = nil
    ) {
        self.asset = asset
        self.prefillKind = prefillKind
        self.prefillName = prefillName
        self.prefillValue = prefillValue

        let resolvedKind = asset?.kind ?? prefillKind ?? .stock
        _name = State(initialValue: asset?.name ?? prefillName ?? "")
        _kind = State(initialValue: resolvedKind)

        var quantity = AmountDigits()
        var price = AmountDigits()
        var value = AmountDigits()

        if let asset {
            if asset.kind.usesUnits {
                quantity.text = AmountDigits.text(from: asset.quantity)
                price.text = AmountDigits.text(from: asset.pricePerUnit)
            } else {
                value.text = AmountDigits.text(from: asset.currentValue)
            }
        } else if let prefillValue, prefillValue > 0 {
            value.text = AmountDigits.text(from: prefillValue)
        }

        _quantityDigits = State(initialValue: quantity)
        _priceDigits = State(initialValue: price)
        _valueDigits = State(initialValue: value)
        _activeField = State(initialValue: resolvedKind.usesUnits ? .quantity : .value)
    }

    private var isEditing: Bool { asset != nil }

    private var usesUnits: Bool { kind.usesUnits }

    private var showsDecimal: Bool {
        if usesUnits && activeField == .quantity { return true }
        return store.currencyCode.uppercased() != "IDR"
    }

    private var computedValue: Double {
        if usesUnits {
            return quantityDigits.value * priceDigits.value
        }
        return valueDigits.value
    }

    private var canSave: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, computedValue > 0 else { return false }
        if usesUnits {
            return quantityDigits.value > 0 && priceDigits.value > 0
        }
        return true
    }

    private var activeDigits: Binding<AmountDigits> {
        Binding(
            get: {
                switch activeInput {
                case .quantity: quantityDigits
                case .price: priceDigits
                case .value: valueDigits
                }
            },
            set: { next in
                switch activeInput {
                case .quantity: quantityDigits = next
                case .price: priceDigits = next
                case .value: valueDigits = next
                }
            }
        )
    }

    private var activeInput: AssetInputField {
        usesUnits ? activeField : .value
    }

    private var saveTint: Color {
        kind.isLiability ? AppTheme.expense : AppTheme.accent
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                AmountEntry(
                    digits: activeDigits,
                    amount: primaryAmountText,
                    currencyCode: store.currencyCode,
                    label: amountCaption,
                    caption: usesUnits ? unitSummary : nil,
                    showsKeypad: !isNameFocused,
                    showsDecimal: showsDecimal
                ) {
                    VStack(spacing: 0) {
                        Spacer(minLength: isNameFocused ? 0 : 12)

                        VStack(alignment: .leading, spacing: 10) {
                            if usesUnits {
                                unitFieldPicker
                            }
                            metaFields
                        }
                    }
                }
                .animation(.snappy(duration: 0.2), value: activeField)
                .animation(.snappy(duration: 0.2), value: kind)

                SlideToSave(
                    enabled: canSave,
                    title: isEditing ? "Slide to update" : "Slide to save",
                    tint: saveTint,
                    hint: saveHint,
                    onSave: save
                )
                .padding(.top, 10)
            }
            .sheetContentPadding()
            .sheetNavigationTitle(isEditing ? "Edit asset" : "New asset")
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
                AssetKindPickerSheet(selection: $kind)
            }
            .onChange(of: kind) { _, newKind in
                activeField = newKind.usesUnits ? .quantity : .value
            }
        }
        .composerScreenChrome()
    }

    private var saveHint: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && computedValue <= 0 {
            return "Enter a name and value"
        }
        if trimmed.isEmpty {
            return "Enter an asset name"
        }
        if usesUnits {
            if quantityDigits.value <= 0 {
                return "Enter \(kind.quantityLabel.lowercased())"
            }
            if priceDigits.value <= 0 {
                return "Enter a price"
            }
        } else if computedValue <= 0 {
            return kind.isLiability ? "Enter amount owed" : "Enter a value"
        }
        return isEditing ? "Saves changes to this asset" : "Adds this to Net Worth"
    }

    private var metaFields: some View {
        VStack(spacing: 0) {
            nameRow
            Divider()
                .padding(.leading, 40)
            kindRow
        }
        .appOutlined()
    }

    private var nameRow: some View {
        HStack(spacing: 10) {
            AppIcon(.pencil)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)
            TextField(kind.namePlaceholder, text: $name)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .textInputAutocapitalization(kind == .stock ? .characters : .words)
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
                AssetKindIcon(kind: kind, size: 22)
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

    private var unitFieldPicker: some View {
        AppSegmentedPicker(
            options: [AssetInputField.quantity, .price],
            selection: $activeField,
            title: { field in
                switch field {
                case .quantity: kind.quantityLabel
                case .price: L10n.string("Price")
                case .value: L10n.string("Value")
                }
            },
            label: "Field"
        )
    }

    private var amountCaption: String {
        if usesUnits {
            return activeField == .quantity ? kind.quantityLabel : kind.priceLabel
        }
        return kind.isLiability ? "Amount owed" : "Value"
    }

    private var primaryAmountText: String {
        if usesUnits, activeField == .quantity {
            return store.formatQuantity(quantityDigits.value)
        }
        if usesUnits {
            return store.format(priceDigits.value)
        }
        return store.format(valueDigits.value)
    }

    private var unitSummary: String {
        let quantity = store.formatQuantity(quantityDigits.value)
        let price = store.format(priceDigits.value)
        let total = store.format(computedValue)
        return "\(quantity) × \(price) = \(total)"
    }

    private func roundedCurrency(_ value: Double) -> Double {
        store.currencyCode == "IDR" ? value.rounded() : (value * 100).rounded() / 100
    }

    private func save() {
        guard canSave else { return }
        if !isEditing,
           !proStore.allows(.assets, used: store.assets.count, demo: store.isDemoMode) {
            showUpgrade = true
            return
        }
        var trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .stock {
            trimmed = trimmed.uppercased()
        }

        let quantity: Double
        let price: Double
        if usesUnits {
            quantity = quantityDigits.value
            price = roundedCurrency(priceDigits.value)
        } else {
            quantity = 1
            price = roundedCurrency(valueDigits.value)
        }

        if var existing = asset {
            existing.name = trimmed
            existing.kind = kind
            existing.quantity = quantity
            existing.pricePerUnit = price
            existing.updatedAt = .now
            store.updateAsset(existing)
        } else {
            store.addAsset(
                NetWorthAsset(
                    name: trimmed,
                    kind: kind,
                    quantity: quantity,
                    pricePerUnit: price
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

private struct AssetKindPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: AssetKind

    private let kinds = Array(AssetKind.allCases)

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
                                AssetKindIcon(kind: kind, size: AppLayout.rowIcon)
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
    AddAssetView()
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
