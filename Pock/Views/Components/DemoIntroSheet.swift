//
//  DemoIntroSheet.swift
//  Pock
//

import SwiftUI

struct DemoIntroSheet: View {
    var replacesExisting: Bool = false
    var embedsSystemPresentation: Bool = true
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.fitConfirmDismiss) private var fitConfirmDismiss

    private var message: LocalizedStringKey {
        if replacesExisting {
            return "Sample data to explore. Your records come back when you turn it off. One-time 24-hour preview."
        }
        return "Sample data to explore. One-time 24-hour preview."
    }

    var body: some View {
        AppFitSheet(
            initialHeight: 320,
            usesSystemPresentation: embedsSystemPresentation
        ) {
            AppSheetMessage("Try demo data?", message: message)
        } actions: {
            AppSheetPrimaryButton("Load demo data", action: confirm)
                .accessibilityHint(
                    replacesExisting
                        ? "Loads sample data. Your current records come back when demo ends."
                        : "Loads sample transactions, budgets, goals, and assets"
                )

            AppSheetSecondaryButton("Not now") {
                close()
            }
        }
    }

    private func confirm() {
        onConfirm()
        close()
    }

    private func close() {
        if let fitConfirmDismiss {
            fitConfirmDismiss()
        } else {
            dismiss()
        }
    }
}

extension View {
    func demoIntroSheet(
        isPresented: Binding<Bool>,
        replacesExisting: Bool,
        onConfirm: @escaping () -> Void
    ) -> some View {
        fitConfirmSheet(isPresented: isPresented) {
            DemoIntroSheet(
                replacesExisting: replacesExisting,
                embedsSystemPresentation: false,
                onConfirm: onConfirm
            )
        }
    }
}

#Preview {
    Color.clear
        .demoIntroSheet(isPresented: .constant(true), replacesExisting: false) {}
}
