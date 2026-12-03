//
//  ScanLabelAPITests.swift
//  PockTests
//

import Foundation
import Testing
@testable import Pock

struct ScanLabelAPITests {
    @Test func buildsRetailLineItemRequestFromRules() {
        let document = ScanTestSupport.document([
            "Alfamart",
            "Indomie Goreng  3.500",
            "Teh Botol Sosro  5.000",
            "PPN  850",
            "Grand Total  Rp 9.350",
        ])
        let context = ScanTestSupport.context()
        let rules = ReceiptFieldParser.drafts(from: document, context: context)
        #expect(rules.count == 2)

        let request = ScanLabelRequestBuilder.request(
            document: document,
            rules: rules,
            context: context
        )

        #expect(request.schemaVersion == 1)
        #expect(request.currency == "IDR")
        #expect(request.mode == .improveOrBreakdown)
        #expect(request.rules.kind == .retailLineItems)
        #expect(request.document.kindHint == .retailReceipt)
        #expect(request.rules.drafts.count == 2)
        #expect(request.document.money.contains(where: { abs($0.value - 3_500) < 0.01 }))
        #expect(request.allowedCategories.contains("shopping"))
        #expect(!request.allowedCategories.contains("groceries"))
    }

    @Test func classifiesStatementRulesKind() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "01/09/2026  Starbucks Coffee  Rp 45.000",
            "02/09/2026  Grab Ride  Rp 25.000",
        ])
        let rules = ReceiptFieldParser.drafts(
            from: document,
            context: ScanTestSupport.context()
        )
        #expect(ScanLabelRequestBuilder.rulesKind(rules: rules, document: document) == .statementRows)
    }

    @Test func cloudAssistGateRequiresPlusToggleAndConfig() {
        let document = ScanTestSupport.document([
            "Merchant 482",
            "Total Rp 55.000",
        ])
        let rules = ReceiptFieldParser.drafts(
            from: document,
            context: ScanTestSupport.context()
        )

        #expect(!ScanLabelRequestBuilder.shouldUseCloudLabel(
            rules: rules,
            document: document,
            cloud: .disabled
        ))
        #expect(!ScanLabelRequestBuilder.shouldUseCloudLabel(
            rules: rules,
            document: document,
            cloud: ScanCloudAssist(isPlus: true, userEnabled: false, configurationOverride: true)
        ))
        #expect(ScanLabelRequestBuilder.shouldUseCloudLabel(
            rules: rules,
            document: document,
            cloud: ScanCloudAssist(isPlus: true, userEnabled: true, configurationOverride: true)
        ))
    }

    @Test func validatedDraftsLockFinanceOnSinglePayment() {
        let document = ScanTestSupport.document([
            "Warung Bu Ani",
            "Total Rp 42.000",
        ])
        let rules = [
            ScanDraft(
                title: "Warung Bu Ani",
                amount: 42_000,
                type: .expense,
                category: .other,
                date: ScanTestSupport.now
            ),
        ]
        let cloud = [
            ScanDraft(
                title: "Warung Bu Ani Tebet",
                amount: 42_000,
                type: .income,
                category: .food,
                date: ScanTestSupport.now.addingTimeInterval(86_400)
            ),
        ]

        let merged = ScanLabelRequestBuilder.validatedDrafts(
            cloud: cloud,
            rules: rules,
            document: document,
            kind: .singlePayment
        )

        #expect(merged.count == 1)
        #expect(merged[0].amount == 42_000)
        #expect(merged[0].type == .expense)
        #expect(merged[0].date == ScanTestSupport.now)
        #expect(merged[0].title == "Warung Bu Ani Tebet")
        #expect(merged[0].category == .food)
    }

    @Test func validatedDraftsRejectUngroundedAmounts() {
        let document = ScanTestSupport.document([
            "Warung Bu Ani",
            "Total Rp 42.000",
        ])
        let rules = [
            ScanDraft(
                title: "Warung Bu Ani",
                amount: 42_000,
                type: .expense,
                category: .food,
                date: ScanTestSupport.now
            ),
        ]
        let cloud = [
            ScanDraft(
                title: "Warung Bu Ani",
                amount: 99_000,
                type: .expense,
                category: .food,
                date: ScanTestSupport.now
            ),
        ]

        let merged = ScanLabelRequestBuilder.validatedDrafts(
            cloud: cloud,
            rules: rules,
            document: document,
            kind: .singlePayment
        )

        #expect(merged == rules)
    }

    @Test func validatedDraftsKeepStatementRowCount() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "01/09/2026  Starbucks Coffee  Rp 45.000",
            "02/09/2026  Grab Ride  Rp 25.000",
        ])
        let rules = ReceiptFieldParser.drafts(
            from: document,
            context: ScanTestSupport.context()
        )
        #expect(rules.count == 2)

        let collapsed = [
            ScanDraft(
                title: "Mixed",
                amount: 45_000,
                type: .expense,
                category: .other,
                date: rules[0].date
            ),
        ]
        let kept = ScanLabelRequestBuilder.validatedDrafts(
            cloud: collapsed,
            rules: rules,
            document: document,
            kind: .statementRows
        )
        #expect(kept == rules)

        let polished = zip(rules, ["Starbucks", "Grab"]).map { rule, title in
            ScanDraft(
                title: title,
                amount: rule.amount,
                type: rule.type,
                category: .other,
                date: rule.date
            )
        }
        let merged = ScanLabelRequestBuilder.validatedDrafts(
            cloud: polished,
            rules: rules,
            document: document,
            kind: .statementRows
        )
        #expect(merged.map(\.title) == ["Starbucks", "Grab"])
        #expect(merged.map(\.amount) == rules.map(\.amount))
    }

    @Test func clampsGroceriesCategoryAlias() {
        let response = ScanLabelAPI.Response(
            schemaVersion: 1,
            documentKind: .retailReceipt,
            confidence: 0.9,
            strategy: .lineItems,
            drafts: [
                ScanLabelAPI.Draft(
                    title: "Indomie",
                    amount: 3_500,
                    type: "expense",
                    category: "groceries",
                    date: "2026-09-16",
                    note: "Alfamart",
                    evidence: nil,
                    confidence: 0.9
                ),
            ],
            warnings: ["category_clamped"],
            grounding: nil
        )

        let drafts = ScanLabelRequestBuilder.scanDrafts(
            from: response,
            fallbackDate: ScanTestSupport.now
        )
        #expect(drafts.count == 1)
        #expect(drafts[0].category == .shopping)
    }
}
