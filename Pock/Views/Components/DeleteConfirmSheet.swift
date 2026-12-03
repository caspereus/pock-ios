//
//  DeleteConfirmSheet.swift
//  Pock
//

import SwiftUI

struct DeleteConfirmSheet: View {
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    var confirmTitle: LocalizedStringKey = "Delete"
    var confirmTint: Color = AppTheme.expense
    var destructive: Bool = true
    var embedsSystemPresentation: Bool = true
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.fitConfirmDismiss) private var fitConfirmDismiss

    var body: some View {
        AppFitSheet(
            initialHeight: 320,
            usesSystemPresentation: embedsSystemPresentation
        ) {
            AppSheetMessage(title, message: message)
        } actions: {
            AppSheetPrimaryButton(
                confirmTitle,
                tint: confirmTint,
                role: destructive ? .destructive : nil,
                action: confirm
            )
            AppSheetSecondaryButton("Cancel") {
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

func removedItemMessage(title: String, amount: String) -> LocalizedStringKey {
    "\(title) · \(amount)"
}

extension View {
    func deleteConfirmSheet(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        message: LocalizedStringKey? = nil,
        confirmTitle: LocalizedStringKey = "Delete",
        confirmTint: Color = AppTheme.expense,
        destructive: Bool = true,
        onConfirm: @escaping () -> Void
    ) -> some View {
        fitConfirmSheet(isPresented: isPresented) {
            DeleteConfirmSheet(
                title: title,
                message: message,
                confirmTitle: confirmTitle,
                confirmTint: confirmTint,
                destructive: destructive,
                embedsSystemPresentation: false,
                onConfirm: onConfirm
            )
        }
    }
}

#Preview {
    Color.clear
        .deleteConfirmSheet(
            "Delete this transaction?",
            isPresented: .constant(true),
            message: "Lunch · Rp 50.000"
        ) {}
}
