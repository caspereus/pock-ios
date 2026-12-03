//
//  PinPad.swift
//  Pock
//

import SwiftUI
import UIKit

enum PinPadChrome {
    case splash
    case sheet

    var keyFill: Color {
        switch self {
        case .splash: Color.white.opacity(0.18)
        case .sheet: AppTheme.surface
        }
    }

    var keyText: Color {
        switch self {
        case .splash: AppTheme.onAccent
        case .sheet: AppTheme.textPrimary
        }
    }

    var mutedText: Color {
        switch self {
        case .splash: AppTheme.headerSecondary
        case .sheet: AppTheme.textSecondary
        }
    }

    var title: Color {
        switch self {
        case .splash: AppTheme.onAccent
        case .sheet: AppTheme.textPrimary
        }
    }

    var dotEmpty: Color {
        switch self {
        case .splash: Color.white.opacity(0.28)
        case .sheet: AppTheme.track
        }
    }

    var dotFilled: Color {
        switch self {
        case .splash: AppTheme.onAccent
        case .sheet: AppTheme.accent
        }
    }

    var error: Color {
        switch self {
        case .splash: Color(red: 1.0, green: 0.78, blue: 0.76)
        case .sheet: AppTheme.expense
        }
    }
}

struct PinDots: View {
    var filled: Int
    var length: Int = PinStore.length
    var chrome: PinPadChrome = .sheet
    var isError = false

    var body: some View {
        HStack(spacing: 22) {
            ForEach(0..<length, id: \.self) { index in
                Circle()
                    .fill(index < filled ? (isError ? chrome.error : chrome.dotFilled) : chrome.dotEmpty)
                    .frame(width: 18, height: 18)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                isError ? chrome.error : chrome.dotFilled.opacity(index < filled ? 0 : 0.35),
                                lineWidth: 1
                            )
                    }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PIN")
        .accessibilityValue("\(min(filled, length)) of \(length) digits")
    }
}

struct PinPad: View {
    var chrome: PinPadChrome = .sheet
    var biometryIcon: AppIconName?
    var isDisabled = false
    var onDigit: (Int) -> Void
    var onBackspace: () -> Void
    var onBiometry: (() -> Void)?

    var body: some View {
        let spacing = Layout.spacing

        GeometryReader { geo in
            let keySize = min(
                Layout.maxKey,
                (geo.size.width - spacing * 2) / 3,
                geo.size.height > 0 ? (geo.size.height - spacing * 3) / 4 : Layout.maxKey
            )

            VStack(spacing: spacing) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(1...3, id: \.self) { column in
                            key(String(row * 3 + column), size: keySize) {
                                onDigit(row * 3 + column)
                            }
                        }
                    }
                }

                HStack(spacing: spacing) {
                    if let biometryIcon, let onBiometry {
                        iconKey(biometryIcon, size: keySize, disabled: false, action: onBiometry)
                            .accessibilityLabel("Unlock with biometrics")
                    } else {
                        Color.clear.frame(width: keySize, height: keySize)
                    }

                    key("0", size: keySize) { onDigit(0) }

                    iconKey(.backspace, size: keySize, disabled: isDisabled, action: onBackspace)
                        .accessibilityLabel("Delete")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(
            minHeight: Layout.minKey * 4 + spacing * 3,
            idealHeight: Layout.maxKey * 4 + spacing * 3,
            maxHeight: Layout.maxKey * 4 + spacing * 3
        )
        .frame(maxWidth: .infinity)
    }

    private func key(_ title: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            pulse(action)
        } label: {
            Text(title)
                .font(
                    .app(
                        size: max(26, size * 0.38),
                        weight: .regular,
                        design: .rounded,
                        relativeTo: .title2
                    )
                )
                .minimumScaleFactor(0.75)
                .foregroundStyle(chrome.keyText)
                .frame(width: size, height: size)
                .background(chrome.keyFill, in: Circle())
        }
        .buttonStyle(.appPress(scale: 0.94))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1)
        .accessibilityLabel(title)
    }

    private func iconKey(
        _ icon: AppIconName,
        size: CGFloat,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            pulse(action)
        } label: {
            AppIcon(icon, size: max(24, size * 0.32))
                .foregroundStyle(chrome.keyText)
                .frame(width: size, height: size)
                .background(chrome.keyFill, in: Circle())
        }
        .buttonStyle(.appPress(scale: 0.94))
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    private func pulse(_ action: @escaping () -> Void) {
        PinHaptics.key()
        action()
    }

    private enum Layout {
        static let spacing: CGFloat = 18
        static let minKey: CGFloat = 72
        static let maxKey: CGFloat = 84
    }
}

enum PinHaptics {
    static func key() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.72)
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
