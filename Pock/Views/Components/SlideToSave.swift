//
//  SlideToSave.swift
//  Pock
//

import SwiftUI

struct SlideToSave: View {
    var enabled: Bool
    var title: String = "Slide to save"
    var tint: Color = AppTheme.accent
    var hint: String? = nil
    var onSave: () -> Void
    var onBlocked: (() -> Void)? = nil

    @State private var offset: CGFloat = 0
    @State private var didComplete = false
    @State private var successPulse = 0
    @State private var blockedPulse = 0
    @State private var didNotifyBlocked = false

    var body: some View {
        GeometryReader { geo in
            let maxTravel = max(geo.size.width - Layout.thumb - Layout.inset * 2, 0)
            let progress = maxTravel == 0 ? 0 : min(max(offset / maxTravel, 0), 1)

            ZStack {
                Capsule()
                    .fill(enabled ? tint.opacity(0.16) : AppTheme.inputSurface)

                Capsule()
                    .fill(tint.opacity(0.22 + progress * 0.28))
                    .frame(width: Layout.thumb + offset + Layout.inset * 2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(tint.opacity(enabled ? 1 : 0.72))
                    .opacity(enabled ? Double(1 - progress * 1.35) : 1)
                    .padding(.horizontal, Layout.thumb + 8)
                    .animation(.snappy(duration: 0.22), value: title)

                HStack(spacing: 0) {
                    thumb(progress: progress)
                        .offset(x: offset)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Layout.inset)
            }
            .contentShape(Capsule())
            .highPriorityGesture(drag(maxTravel: maxTravel))
            .onChange(of: enabled) { _, isEnabled in
                if !isEnabled { reset() }
            }
        }
        .frame(height: Layout.height)
        .sensoryFeedback(.success, trigger: successPulse)
        .sensoryFeedback(.warning, trigger: blockedPulse)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Save")
        .accessibilityValue(enabled ? "Ready" : "Not ready")
        .accessibilityHint(hint ?? defaultHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            if enabled {
                onSave()
            } else {
                notifyBlocked()
            }
        }
    }

    private var defaultHint: String {
        enabled ? "Saves this transaction" : "Complete the required fields"
    }

    private func thumb(progress: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(enabled ? tint : AppTheme.track)

            Group {
                if progress > 0.92 {
                    AppIcon(.check, size: 16)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .bold))
                }
            }
            .foregroundStyle(enabled ? AppTheme.onAccent : AppTheme.textSecondary)
            .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: Layout.thumb, height: Layout.thumb)
        .shadow(color: enabled ? tint.opacity(0.28) : .clear, radius: 6, y: 2)
    }

    private func drag(maxTravel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard !didComplete else { return }
                if !enabled {
                    offset = min(max(0, value.translation.width * 0.22), Layout.thumb * 0.55)
                    if !didNotifyBlocked, value.translation.width > 10 {
                        notifyBlocked()
                    }
                    return
                }
                guard maxTravel > 0 else { return }
                offset = min(max(0, value.translation.width), maxTravel)
            }
            .onEnded { value in
                didNotifyBlocked = false
                guard enabled, !didComplete, maxTravel > 0 else {
                    reset()
                    return
                }

                let predicted = min(max(0, value.predictedEndTranslation.width), maxTravel)
                if offset >= maxTravel * 0.78 || predicted >= maxTravel * 0.94 {
                    complete(maxTravel: maxTravel)
                } else {
                    reset()
                }
            }
    }

    private func notifyBlocked() {
        didNotifyBlocked = true
        blockedPulse += 1
        onBlocked?()
    }

    private func complete(maxTravel: CGFloat) {
        didComplete = true
        successPulse += 1
        withAnimation(.snappy(duration: 0.16)) {
            offset = maxTravel
        }
        onSave()
    }

    private func reset() {
        didComplete = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
            offset = 0
        }
    }

    private enum Layout {
        static let height: CGFloat = 56
        static let inset: CGFloat = 4
        static let thumb: CGFloat = 48
    }
}

/// Full-width capsule that commits with a tap.
/// Transaction entry uses this; goals, assets, and budgets still use `SlideToSave`.
struct SaveButton: View {
    var title: LocalizedStringKey
    var enabled: Bool
    var tint: Color = AppTheme.accent
    var hint: String? = nil
    var onSave: () -> Void
    var onBlocked: (() -> Void)? = nil

    @State private var successPulse = 0
    @State private var blockedPulse = 0

    var body: some View {
        Button {
            if enabled {
                successPulse += 1
                onSave()
            } else {
                blockedPulse += 1
                onBlocked?()
            }
        } label: {
            Text(title)
                .font(.app(size: AppType.title, weight: .semibold))
                .foregroundStyle(enabled ? AppTheme.onAccent : AppTheme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(enabled ? tint : AppTheme.inputSurface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.appPress)
        .animation(.snappy(duration: 0.22), value: enabled)
        .sensoryFeedback(.success, trigger: successPulse)
        .sensoryFeedback(.warning, trigger: blockedPulse)
        .accessibilityHint(hint ?? defaultHint)
        .accessibilityValue(enabled ? "Ready" : "Not ready")
    }

    private var defaultHint: String {
        enabled ? "Saves this transaction" : "Complete the required fields"
    }
}

#Preview {
    VStack(spacing: 16) {
        SaveButton(title: "Save", enabled: true, onSave: {})
        SaveButton(title: "Choose a category", enabled: false, onSave: {})
        SaveButton(title: "Save", enabled: true, tint: AppTheme.income, onSave: {})
        SlideToSave(enabled: true, onSave: {})
    }
    .padding()
    .preferredColorScheme(.light)
}
