//
//  PockWidgetBundle.swift
//  PockWidget
//

import SwiftUI
import WidgetKit

@main
struct PockWidgetBundle: WidgetBundle {
    var body: some Widget {
        PockBalanceWidget()
        PockMonthWidget()
        PockBudgetWidget()
        PockBudgetsWidget()
        AddTransactionControl()
        ScanReceiptControl()
    }
}
