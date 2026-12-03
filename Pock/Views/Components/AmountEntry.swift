//
//  AmountEntry.swift
//  Pock
//

import SwiftUI

/// Hero amount plus the keypad. Income, expense, goals, and budgets share this.
struct AmountEntry<Content: View>: View {
    @Binding var digits: AmountDigits
    var amount: String
    var currencyCode: String
    var label: String?
    var caption: String?
    var showsKeypad: Bool
    var showsConfirm: Bool
    var confirmEnabled: Bool
    /// When set, overrides the currency-based decimal rule (e.g. share quantity).
    var showsDecimalOverride: Bool?
    var onConfirm: () -> Void
    var content: Content

    init(
        digits: Binding<AmountDigits>,
        amount: String,
        currencyCode: String,
        label: String? = nil,
        caption: String? = nil,
        showsKeypad: Bool = true,
        showsConfirm: Bool = false,
        confirmEnabled: Bool = false,
        showsDecimal: Bool? = nil,
        onConfirm: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        _digits = digits
        self.amount = amount
        self.currencyCode = currencyCode
        self.label = label
        self.caption = caption
        self.showsKeypad = showsKeypad
        self.showsConfirm = showsConfirm
        self.confirmEnabled = confirmEnabled
        self.showsDecimalOverride = showsDecimal
        self.onConfirm = onConfirm
        self.content = content()
    }

    private var showsDecimal: Bool {
        showsDecimalOverride ?? (currencyCode.uppercased() != "IDR")
    }

    private var fillsHeight: Bool {
        Content.self != EmptyView.self
    }

    var body: some View {
        VStack(spacing: 0) {
            AmountReadout(amount: amount, label: label, caption: caption)
                .padding(.top, 12)
                .padding(.bottom, 6)
                .layoutPriority(1)

            if fillsHeight {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }

            if showsKeypad {
                AmountEntryKeypad(
                    digits: $digits,
                    showsDecimal: showsDecimal,
                    showsConfirm: showsConfirm,
                    confirmEnabled: confirmEnabled,
                    onConfirm: onConfirm
                )
                .padding(.top, 12)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: fillsHeight ? .infinity : nil,
            alignment: .top
        )
    }
}

extension AmountEntry where Content == EmptyView {
    init(
        digits: Binding<AmountDigits>,
        amount: String,
        currencyCode: String,
        label: String? = nil,
        caption: String? = nil,
        showsKeypad: Bool = true,
        showsConfirm: Bool = false,
        confirmEnabled: Bool = false,
        showsDecimal: Bool? = nil,
        onConfirm: @escaping () -> Void = {}
    ) {
        self.init(
            digits: digits,
            amount: amount,
            currencyCode: currencyCode,
            label: label,
            caption: caption,
            showsKeypad: showsKeypad,
            showsConfirm: showsConfirm,
            confirmEnabled: confirmEnabled,
            showsDecimal: showsDecimal,
            onConfirm: onConfirm
        ) {
            EmptyView()
        }
    }
}

struct AmountReadout: View {
    var amount: String
    var label: String?
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Text(amount)
                .font(.app(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .monospacedDigit()
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)

            if let caption {
                Text(caption)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AmountEntryKeypad: View {
    @Binding var digits: AmountDigits
    var showsDecimal: Bool
    var showsConfirm: Bool
    var confirmEnabled: Bool
    var onConfirm: () -> Void

    var body: some View {
        AmountKeypad(
            confirmEnabled: confirmEnabled,
            showsConfirm: showsConfirm,
            showsDecimal: showsDecimal,
            onDigit: { digit in edit { $0.inputDigit(digit) } },
            on000: { edit { $0.input000() } },
            onDecimal: { edit { $0.inputDecimal() } },
            onBackspace: { edit { $0.backspace() } },
            onClear: { edit { $0.clear() } },
            onConfirm: onConfirm
        )
    }

    private func edit(_ change: (inout AmountDigits) -> Void) {
        var next = digits
        change(&next)
        digits = next
    }
}
