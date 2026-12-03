//
//  PockControls.swift
//  PockWidget
//

import AppIntents
import SwiftUI
import WidgetKit

struct AddTransactionControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WidgetKind.addControl) {
            ControlWidgetButton(action: OpenAddTransactionIntent()) {
                Label("Add transaction", systemImage: "plus")
            }
        }
        .displayName("Add transaction")
        .description("Open Pock to log spending or income.")
    }
}

struct ScanReceiptControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WidgetKind.scanControl) {
            ControlWidgetButton(action: OpenScanReceiptIntent()) {
                Label("Scan receipt", systemImage: "doc.viewfinder")
            }
        }
        .displayName("Scan receipt")
        .description("Scan a receipt, statement, or sheet in Pock.")
    }
}
