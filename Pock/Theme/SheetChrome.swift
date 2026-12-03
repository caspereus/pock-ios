//
//  SheetChrome.swift
//  Pock
//

import SwiftUI

enum SheetLayout {
    static let horizontal: CGFloat = 16
    static let top: CGFloat = 8
    static let bottom: CGFloat = 10
    static let header: CGFloat = 12
    static let keypad: CGFloat = 8
    static let cornerRadius: CGFloat = 24

    /// Top inset for compact confirm / message sheets.
    static let confirmTop: CGFloat = 28
    /// Tighter top inset when the sheet already has a visual hero (illustration, icon).
    static let confirmTopCompact: CGFloat = 12
    /// Space between the message block and action stack.
    static let confirmHeaderBottom: CGFloat = 24
    static let actionSpacing: CGFloat = 8
    static let primaryButtonVertical: CGFloat = 14
    static let secondaryButtonVertical: CGFloat = 12
}

private struct FitConfirmDismissKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Dismiss hook for Duo edge-flush confirm overlays (no system sheet dismiss).
    var fitConfirmDismiss: (() -> Void)? {
        get { self[FitConfirmDismissKey.self] }
        set { self[FitConfirmDismissKey.self] = newValue }
    }
}

/// Shared presentation presets for Pock bottom sheets.
enum AppSheetStyle: Equatable {
    /// Full-height form / flow (add transaction, add account, share).
    case form
    /// Selectors that may grow (category, account, currency).
    case picker
    /// Short picker lists — page sizing hugs content when possible.
    case compactPicker
    /// Single medium detent (date pickers, short editors).
    case medium
    /// Content-height sheet; pair with a measured height or `.sheetFitContent()`.
    case fit(CGFloat)

    var detents: Set<PresentationDetent> {
        switch self {
        case .form: [.large]
        case .picker, .compactPicker: [.medium, .large]
        case .medium: [.medium]
        case .fit(let height): [.height(height)]
        }
    }

    var fitsContent: Bool {
        switch self {
        case .compactPicker, .fit: true
        case .form, .picker, .medium: false
        }
    }
}

struct TransactionTypePicker: View {
    @Binding var selection: TransactionType

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TransactionType.allCases) { type in
                typeSegment(type)
            }
        }
        .padding(2)
        .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.string("Transaction type"))
    }

    private func typeSegment(_ type: TransactionType) -> some View {
        let isSelected = selection == type
        return Button {
            selection = type
        } label: {
            HStack(spacing: 5) {
                TypeIcon(type: type, size: 16)
                Text(type.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(AppTheme.surface)
                        .shadow(color: .black.opacity(0.12), radius: 1, y: 0.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(type.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension View {
    func sheetContentPadding() -> some View {
        padding(.horizontal, SheetLayout.horizontal)
            .padding(.top, SheetLayout.top)
            .padding(.bottom, SheetLayout.bottom)
    }

    func sheetPresentation(
        detents: Set<PresentationDetent> = [.large],
        fitsContent: Bool = false
    ) -> some View {
        // `fitsContent` is reserved for call-site clarity; height comes from detents.
        // Do not map it to `.fitted` sizing — that floats as a card on Duo.
        _ = fitsContent
        return modifier(SheetPresentationModifier(detents: detents))
    }

    func sheetPresentation(_ style: AppSheetStyle) -> some View {
        sheetPresentation(detents: style.detents, fitsContent: style.fitsContent)
    }

    /// Measures intrinsic height and presents as a content-fit bottom sheet.
    func sheetFitContent(initialHeight: CGFloat = 320) -> some View {
        modifier(SheetFitContentModifier(initialHeight: initialHeight))
    }

    func sheetNavigationTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }

    func sheetCloseButton(_ action: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CloseToolbarButton(action: action)
            }
        }
    }

    /// Inline title + trailing close — standard nav chrome for form / picker sheets.
    func appSheetChrome(title: String, onClose: @escaping () -> Void) -> some View {
        sheetNavigationTitle(title)
            .sheetCloseButton(onClose)
    }

    /// Full-screen amount composers (add transaction / asset / goal).
    /// Fills the cover with the app canvas so system pure-black never shows through.
    func composerScreenChrome() -> some View {
        appReadableWidth()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppTheme.background.ignoresSafeArea())
            .appSheetPresentationBackground()
    }

    /// Sheet corners that follow the device bezel on iOS 26+ (Duo, large radii).
    /// A fixed 24pt radius leaves crescent gaps against Duo’s screen corners.
    func appSheetCornerRadius() -> some View {
        modifier(AppSheetCornerRadiusModifier())
    }

    /// Sheet fill that continues under Duo’s vertical status column.
    func appSheetPresentationBackground() -> some View {
        modifier(AppSheetPresentationBackgroundModifier())
    }

    /// Confirm / intro sheet that stays flush on Duo’s closed display.
    /// Uses a custom edge-flush overlay when a side status column is present;
    /// otherwise keeps the system sheet.
    func fitConfirmSheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> SheetContent
    ) -> some View {
        modifier(FitConfirmSheetModifier(isPresented: isPresented, sheetContent: content))
    }
}

struct CloseToolbarButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
        }
        .accessibilityLabel(L10n.string("Close"))
    }
}

private struct SheetPresentationModifier: ViewModifier {
    let detents: Set<PresentationDetent>

    func body(content: Content) -> some View {
        content
            .appReadableWidth()
            .frame(maxWidth: .infinity)
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .appSheetCornerRadius()
            .appSheetPresentationBackground()
            .containerBackground(.clear, for: .navigation)
            .presentationCompactAdaptation(.sheet)
            // Prefer `.page` over `.form` / `.automatic` so sheets stay edge-to-edge.
            // Do not use `.fitted` here — on Duo it promotes a floating card. Height
            // for confirm sheets comes from `.presentationDetents([.height])` alone.
            .presentationSizing(.page)
    }
}

private struct AppSheetCornerRadiusModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // System concentric corners follow Duo’s large device bezels.
            // A fixed 24pt radius leaves crescent gaps against the screen curve.
            content.presentationCornerRadius(nil)
        } else {
            content.presentationCornerRadius(SheetLayout.cornerRadius)
        }
    }
}

private struct AppSheetPresentationBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .presentationBackground {
                    AppTheme.background
                        .backgroundExtensionEffect()
                }
                .background {
                    SheetEdgeAttachmentConfigurator()
                }
        } else {
            content
                .presentationBackground(AppTheme.background)
                .background {
                    SheetEdgeAttachmentConfigurator()
                }
        }
    }
}

/// Forces the UIKit sheet to stay edge-attached and full-width.
/// Duo’s closed display can otherwise present fit sheets as floating cards.
private struct SheetEdgeAttachmentConfigurator: UIViewRepresentable {
    func makeUIView(context: Context) -> ProbeView {
        ProbeView()
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.scheduleApply()
    }

    final class ProbeView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            scheduleApply()
        }

        func scheduleApply() {
            apply()
            DispatchQueue.main.async { [weak self] in
                self?.apply()
            }
        }

        private func apply() {
            guard let sheet = nearestSheet() else { return }
            sheet.animateChanges {
                // Page sizing + edge attachment keeps sheets flush when the
                // system allows it (e.g. compact height). Corner radius stays
                // with SwiftUI `presentationCornerRadius` / concentric default.
                sheet.prefersPageSizing = true
                sheet.prefersEdgeAttachedInCompactHeight = true
                sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
            }
        }

        private func nearestSheet() -> UISheetPresentationController? {
            var responder: UIResponder? = self
            while let current = responder {
                if let controller = current as? UIViewController {
                    if let sheet = controller.sheetPresentationController {
                        return sheet
                    }
                    if let sheet = controller.presentationController as? UISheetPresentationController {
                        return sheet
                    }
                }
                responder = current.next
            }

            guard let root = window?.rootViewController else { return nil }
            return findSheet(from: root)
        }

        private func findSheet(from root: UIViewController) -> UISheetPresentationController? {
            var queue: [UIViewController] = [root]
            while !queue.isEmpty {
                let controller = queue.removeFirst()
                if let sheet = controller.sheetPresentationController {
                    return sheet
                }
                if let sheet = controller.presentationController as? UISheetPresentationController {
                    return sheet
                }
                queue.append(contentsOf: controller.children)
                if let presented = controller.presentedViewController {
                    queue.append(presented)
                }
            }
            return nil
        }
    }
}

private struct FitConfirmSheetModifier<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder var sheetContent: () -> SheetContent

    @State private var sideLeadingInset: CGFloat = 0
    @State private var sideTrailingInset: CGFloat = 0

    private var usesEdgeFlushOverlay: Bool {
        sideLeadingInset > 8 || sideTrailingInset > 8
    }

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { proxy in
                CGSize(width: proxy.safeAreaInsets.leading, height: proxy.safeAreaInsets.trailing)
            } action: { _, insets in
                guard insets.width != sideLeadingInset || insets.height != sideTrailingInset else { return }
                sideLeadingInset = insets.width
                sideTrailingInset = insets.height
            }
            .sheet(isPresented: systemSheetPresented) {
                sheetContent()
            }
            .overlay {
                if isPresented && usesEdgeFlushOverlay {
                    DuoEdgeFlushConfirmOverlay(
                        sideLeadingInset: sideLeadingInset,
                        sideTrailingInset: sideTrailingInset,
                        onDismiss: { isPresented = false },
                        content: sheetContent
                    )
                    .environment(\.fitConfirmDismiss, { isPresented = false })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.28), value: isPresented)
    }

    private var systemSheetPresented: Binding<Bool> {
        Binding(
            get: { isPresented && !usesEdgeFlushOverlay },
            set: { if !$0 { isPresented = false } }
        )
    }
}

private struct DuoEdgeFlushConfirmOverlay<Content: View>: View {
    var sideLeadingInset: CGFloat
    var sideTrailingInset: CGFloat
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.primary.opacity(0.18))
                    .frame(width: 36, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 2)
                    .accessibilityHidden(true)

                content()
                    .padding(.bottom, SheetLayout.bottom)
            }
            .frame(maxWidth: .infinity)
            .background {
                UnevenRoundedRectangle(
                    topLeadingRadius: sideLeadingInset > 8 ? 0 : SheetLayout.cornerRadius,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: sideTrailingInset > 8 ? 0 : SheetLayout.cornerRadius,
                    style: .continuous
                )
                .fill(AppTheme.background)
                .ignoresSafeArea(edges: [.bottom, .leading, .trailing])
            }
        }
        .accessibilityAddTraits(.isModal)
    }
}

private struct SheetFitContentModifier: ViewModifier {
    let initialHeight: CGFloat
    @State private var height: CGFloat

    init(initialHeight: CGFloat) {
        self.initialHeight = initialHeight
        _height = State(initialValue: initialHeight)
    }

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                guard newHeight > 0 else { return }
                height = newHeight
            }
            .sheetPresentation(.fit(height))
            .accessibilityAddTraits(.isModal)
    }
}
