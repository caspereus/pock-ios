//
//  AmountKeypad.swift
//  Pock
//

import SwiftUI

struct AmountDigits {
    var text = "0"

    var value: Double {
        if text.hasSuffix(".") {
            return Double(text.dropLast()) ?? 0
        }
        return Double(text) ?? 0
    }

    mutating func inputDigit(_ digit: Int) {
        if let dot = text.firstIndex(of: ".") {
            let decimals = text[text.index(after: dot)...]
            guard decimals.count < 8 else { return }
        } else if text != "0" {
            guard text.filter({ $0.isNumber }).count < 12 else { return }
        }
        if text == "0" {
            text = String(digit)
            return
        }
        text.append(String(digit))
    }

    mutating func input000() {
        if text == "0" || text.contains(".") { return }
        let room = 12 - text.filter(\.isNumber).count
        text.append(String(repeating: "0", count: min(3, room)))
    }

    mutating func inputDecimal() {
        if text.contains(".") { return }
        text.append(".")
    }

    mutating func backspace() {
        if text.count <= 1 {
            text = "0"
        } else {
            text.removeLast()
        }
    }

    mutating func clear() {
        text = "0"
    }

    static func text(from value: Double) -> String {
        if value == 0 { return "0" }
        if value == value.rounded(), abs(value) < 1e15 {
            return String(Int(value))
        }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 8
        formatter.minimumFractionDigits = 0
        formatter.usesGroupingSeparator = false
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}

struct AmountKeypad: View {
    var confirmEnabled: Bool = false
    var showsConfirm = true
    var showsDecimal = false
    var onDigit: (Int) -> Void
    var on000: () -> Void
    var onDecimal: (() -> Void)? = nil
    var onBackspace: () -> Void
    var onClear: () -> Void
    var onConfirm: () -> Void = {}

    @State private var keyPulse = 0

    var body: some View {
        let spacing = Layout.keySpacing
        let keyHeight = Layout.keyHeight

        VStack(spacing: spacing) {
            HStack(spacing: spacing) {
                key("7") { onDigit(7) }
                key("8") { onDigit(8) }
                key("9") { onDigit(9) }
            }
            .frame(height: keyHeight)

            HStack(spacing: spacing) {
                key("4") { onDigit(4) }
                key("5") { onDigit(5) }
                key("6") { onDigit(6) }
            }
            .frame(height: keyHeight)

            HStack(spacing: spacing) {
                key("1") { onDigit(1) }
                key("2") { onDigit(2) }
                key("3") { onDigit(3) }
            }
            .frame(height: keyHeight)

            HStack(spacing: spacing) {
                trailingKey
                key("0") { onDigit(0) }
                deleteKey
            }
            .frame(height: keyHeight)

            if showsConfirm {
                confirmKey
                    .frame(height: keyHeight)
            }
        }
        .appReadableWidth(AppLayout.keypadWidth)
        .padding(.top, SheetLayout.keypad)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: keyPulse)
    }

    @ViewBuilder
    private var trailingKey: some View {
        if showsDecimal {
            key(".") { onDecimal?() }
        } else {
            key("000", action: on000)
        }
    }

    private func pulse(_ action: @escaping () -> Void) {
        keyPulse += 1
        action()
    }

    private var confirmKey: some View {
        Button { pulse(onConfirm) } label: {
            HStack(spacing: 8) {
                AppIcon(.check)
                Text("Save")
            }
            .font(.app(size: 16, weight: .semibold))
            .foregroundStyle(confirmEnabled ? .white : AppTheme.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                confirmEnabled ? AppTheme.accent : AppTheme.inputSurface,
                in: RoundedRectangle(cornerRadius: Layout.keyRadius, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.appPress)
        .accessibilityLabel("Save")
        .disabled(!confirmEnabled)
    }

    private func key(_ title: String, action: @escaping () -> Void) -> some View {
        Button { pulse(action) } label: {
            Text(title)
                .font(.app(size: title == "000" ? 16 : 20, weight: .regular, design: .rounded))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    AppTheme.inputSurface,
                    in: RoundedRectangle(cornerRadius: Layout.keyRadius, style: .continuous)
                )
        }
        .buttonStyle(.appPress)
        .accessibilityLabel(title)
    }

    private var deleteKey: some View {
        Button { pulse(onBackspace) } label: {
            AppIcon(.backspace)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    AppTheme.inputSurface,
                    in: RoundedRectangle(cornerRadius: Layout.keyRadius, style: .continuous)
                )
        }
        .buttonStyle(.appPress)
        .accessibilityLabel("Delete")
        .accessibilityHint("Press and hold to clear the amount")
        .onLongPressGesture { pulse(onClear) }
        .accessibilityAction(named: "Clear", onClear)
    }

    private enum Layout {
        static let keyHeight: CGFloat = 48
        static let keySpacing: CGFloat = 8
        static let keyRadius: CGFloat = 12
    }
}
