import CoreGraphics
import Foundation
import Testing
@testable import Pock

struct ScanAccuracyTests {
    @Test(arguments: ["$5", "USD 12", "$0.50", "USD 1,234.56", "EUR 1.234,56"])
    func recognizesCurrencyAmounts(text: String) {
        let document = ScanTestSupport.document(["Corner Cafe", "Total \(text)"], currencyCode: "USD")
        let expected: [String: Double] = ["$5": 5, "USD 12": 12, "$0.50": 0.5,
                                          "USD 1,234.56": 1234.56, "EUR 1.234,56": 1234.56]
        #expect(document.money.map(\.value) == [expected[text]!])
    }

    @Test(arguments: ["16/09/2026", "2026-09-16", "2026/09/16", "16.09.2026", "16:40:59",
                      "Tax 100%", "ABC123456DEF", "0812 3456 7890", "998812345678", "Qty 5"])
    func metadataDoesNotBecomeMoney(text: String) {
        let document = ScanTestSupport.document([text], currencyCode: "USD")
        #expect(document.money.isEmpty)
    }

    @Test func acceptsSmallAndYearLikeAmountsWithExplicitTotalLabels() {
        for (text, expected) in [("Total 5", 5.0), ("Total 2026", 2026.0)] {
            let document = ScanTestSupport.document(["Corner Cafe", text], currencyCode: "USD")
            #expect(ReceiptFieldParser.bestAmount(in: document, context: ScanTestSupport.context(currencyCode: "USD"))?.value == expected)
        }
    }

    @Test func identifierOnlyDocumentDoesNotProduceDrafts() async {
        let document = ScanTestSupport.document(["Payment success", "Transaction ID 123456", "16/09/2026"])
        #expect(ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context()).isEmpty)
        await #expect(throws: ScanParseError.self) {
            try await OnDeviceTransactionParser.drafts(from: [document], context: ScanTestSupport.context())
        }
    }

    @Test(arguments: ["Tujuan: Budi Santoso", "Penerima Budi Santoso", "To: Budi Santoso", "Transfer ke Budi Santoso"])
    func readsInlinePayee(text: String) {
        let document = ScanTestSupport.document(["Pembayaran Berhasil", "Rp 35.000", text, "Bank BCA"])
        let fields = ReceiptFieldParser.classify(document, context: ScanTestSupport.context())
        #expect(fields.title == "Budi Santoso")
        #expect(fields.amount == 35_000)
    }

    @Test(arguments: ["Toko Sumber Jaya", "Tom Coffee", "Namaste Cafe"])
    func merchantPrefixesAreNotStripped(name: String) {
        let document = ScanTestSupport.document([name, "Total Rp 35.000"])
        #expect(ReceiptFieldParser.classify(document, context: ScanTestSupport.context()).title == name)
    }

    @Test(arguments: ["12 Mei 2026", "12 Agustus 2026", "12 Agu 2026", "12 Okt 2025", "12 Desember 2025",
                      "12-09-26", "12.09.26", "2026/09/12", "12 Januari 2026", "12 Februari 2026", "12 Agu. 2026"])
    func readsLocalizedDates(text: String) {
        #expect(ScanDateParser.dates(in: text, notAfter: ScanTestSupport.now).count == 1)
    }

    @Test func splitColumnsPreferTotalOverCashAndChange() {
        let lines = [
            ScannedLine(index: 0, text: "Coffee Shop", frame: CGRect(x: 0.1, y: 0.1, width: 0.4, height: 0.04), isTitle: true, confidence: 1),
            ScannedLine(index: 2, text: "Grand Total", frame: CGRect(x: 0.1, y: 0.6, width: 0.3, height: 0.03), isTitle: false, confidence: 1),
            ScannedLine(index: 4, text: "35.000", frame: CGRect(x: 0.7, y: 0.6, width: 0.2, height: 0.03), isTitle: false, confidence: 1),
            ScannedLine(index: 5, text: "Cash Rp 100.000", frame: CGRect(x: 0.1, y: 0.7, width: 0.8, height: 0.03), isTitle: false, confidence: 1),
            ScannedLine(index: 6, text: "Change Rp 65.000", frame: CGRect(x: 0.1, y: 0.8, width: 0.8, height: 0.03), isTitle: false, confidence: 1),
        ]
        let document = ScannedDocument(lines: lines,
            money: ScanMoneyScanner.money(in: lines, currencyCode: "IDR", detectorValues: []),
            transcript: lines.map(\.text).joined(separator: "\n"), hasLayout: true)
        #expect(ReceiptFieldParser.bestAmount(in: document, context: ScanTestSupport.context())?.value == 35_000)
        #expect(document.line(at: 4)?.text == "35.000")
    }

    @Test func twoRowStatementIsNotMistakenForWalletConfirmation() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "12/09/2026  GoPay QRIS Rp 35.000",
            "13/09/2026  Starbucks Rp 45.000",
        ])
        let drafts = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())
        #expect(drafts.map(\.amount) == [35_000, 45_000])
    }

    @Test func walletStatementWithoutHeadingKeepsBothDatedRows() {
        let document = ScanTestSupport.document([
            "12/09/2026  GoPay QRIS Rp 35.000",
            "13/09/2026  Starbucks Rp 45.000",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())

        #expect(drafts.map(\.amount) == [35_000, 45_000])
    }

    @Test func statementRowsChooseTransactionAmountInsteadOfRunningBalance() {
        let document = ScanTestSupport.document([
            "Mutasi Rekening",
            "12/09/2026  GoPay QRIS Debit Rp 35.000 Saldo Rp 965.000",
            "13/09/2026  Payroll Kredit Rp 45.000 Saldo Rp 1.010.000",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())

        #expect(drafts.map(\.amount) == [35_000, 45_000])
        #expect(drafts.map(\.type) == [.expense, .income])
        #expect(drafts.map(\.title) == ["GoPay QRIS", "Payroll"])
    }

    @Test func transactionDateBeatsLaterExpiryDate() {
        let document = ScanTestSupport.document([
            "Corner Cafe",
            "Tanggal transaksi: 12/09/2026",
            "Berlaku sampai: 15/09/2026",
            "Total Rp 35.000",
        ])

        let fields = ReceiptFieldParser.classify(document, context: ScanTestSupport.context())

        #expect(fields.date == ScanDateParser.date(from: "12/09/2026"))
    }

    @Test func datedExpiryAmountDoesNotSplitReceiptIntoStatementRows() {
        let document = ScanTestSupport.document([
            "Corner Cafe",
            "12/09/2026 Grand Total Rp 35.000",
            "Berlaku sampai 15/09/2026 Rp 50.000",
        ])

        let drafts = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())

        #expect(drafts.count == 1)
        #expect(drafts.first?.amount == 35_000)
        #expect(drafts.first?.date == ScanDateParser.date(from: "12/09/2026"))
    }

    @Test func longPlainTextStatementsKeepEveryTransaction() {
        let lines = (0..<300).map { "12/09/2026  Coffee Shop \($0)  Rp 45.000" }
        let document = ScanTestSupport.document(lines)
        let start = ContinuousClock.now
        let drafts = ReceiptFieldParser.drafts(from: document, context: ScanTestSupport.context())
        let elapsed = start.duration(to: .now)
        #expect(document.rows.count == 300)
        #expect(drafts.count == 300)
        #expect(drafts.allSatisfy { $0.amount == 45_000 })
        print("Scan benchmark: 300 statement rows parsed in \(elapsed)")
    }
}
