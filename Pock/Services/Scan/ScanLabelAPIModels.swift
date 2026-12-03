//
//  ScanLabelAPIModels.swift
//  Pock
//

import Foundation

/// Request/response shapes for `POST /api/v1/scan/label` (OCR text only).
enum ScanLabelAPI {
    static let schemaVersion = 1

    enum Mode: String, Codable, Sendable {
        case titleCategory = "title_category"
        case breakdown
        case rescue
        case improveOrBreakdown = "improve_or_breakdown"
    }

    enum DocumentKind: String, Codable, Sendable {
        case unknown
        case retailReceipt = "retail_receipt"
        case paymentConfirmation = "payment_confirmation"
        case bankStatement = "bank_statement"
        case totalOnly = "total_only"
    }

    enum RulesKind: String, Codable, Sendable {
        case retailLineItems = "retail_line_items"
        case singlePayment = "single_payment"
        case statementRows = "statement_rows"
        case empty
    }

    enum Strategy: String, Codable, Sendable {
        case titleCategory = "title_category"
        case lineItems = "line_items"
        case singlePayment = "single_payment"
        case rulesFallback = "rules_fallback"
    }

    struct Money: Codable, Equatable, Sendable {
        var value: Double
        var raw: String?
    }

    struct DateValue: Codable, Equatable, Sendable {
        var iso: String
        var raw: String?
    }

    struct Draft: Codable, Equatable, Sendable {
        var title: String
        var amount: Double
        var type: String
        var category: String
        var date: String
        var note: String?
        var evidence: Evidence?
        var confidence: Double?
    }

    struct Evidence: Codable, Equatable, Sendable {
        var amountRaw: String?
        var titleSpan: String?

        enum CodingKeys: String, CodingKey {
            case amountRaw = "amount_raw"
            case titleSpan = "title_span"
        }
    }

    struct Merchant: Codable, Equatable, Sendable {
        var title: String
        var category: String
        var weight: Double
    }

    struct Document: Codable, Equatable, Sendable {
        var kindHint: DocumentKind
        var transcript: String
        var money: [Money]
        var dates: [DateValue]

        enum CodingKeys: String, CodingKey {
            case kindHint = "kind_hint"
            case transcript, money, dates
        }
    }

    struct Rules: Codable, Equatable, Sendable {
        var kind: RulesKind
        var drafts: [Draft]
    }

    struct Memory: Codable, Equatable, Sendable {
        var merchants: [Merchant]
    }

    struct Request: Codable, Equatable, Sendable {
        var schemaVersion: Int
        var locale: String
        var currency: String
        var mode: Mode
        var document: Document
        var rules: Rules
        var memory: Memory
        var allowedCategories: [String]

        enum CodingKeys: String, CodingKey {
            case schemaVersion = "schema_version"
            case locale, currency, mode, document, rules, memory
            case allowedCategories = "allowed_categories"
        }
    }

    struct Grounding: Codable, Equatable, Sendable {
        var amounts: String?
        var dates: String?
        var types: String?
    }

    struct Response: Codable, Equatable, Sendable {
        var schemaVersion: Int?
        var documentKind: DocumentKind?
        var confidence: Double?
        var strategy: Strategy?
        var drafts: [Draft]
        var warnings: [String]?
        var grounding: Grounding?

        enum CodingKeys: String, CodingKey {
            case schemaVersion = "schema_version"
            case documentKind = "document_kind"
            case confidence, strategy, drafts, warnings, grounding
        }
    }

    struct ErrorBody: Codable, Equatable, Sendable {
        var error: String
        var reason: String?
        var details: String?
    }
}
