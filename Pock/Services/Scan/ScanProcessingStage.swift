//
//  ScanProcessingStage.swift
//  Pock
//

import Foundation

/// Visible steps while a receipt or statement is read on-device.
enum ScanProcessingStage: Equatable, Sendable {
    case readingFile
    case readingPage
    case findingTransactions
    case appleIntelligence
    case cloudAssist

    var title: String {
        switch self {
        case .readingFile:
            "Reading file…"
        case .readingPage:
            "Reading the page…"
        case .findingTransactions:
            "Finding transactions…"
        case .appleIntelligence:
            "Apple Intelligence…"
        case .cloudAssist:
            "Improving scan…"
        }
    }

    var icon: AppIconName {
        switch self {
        case .readingFile:
            .file
        case .readingPage:
            .scan
        case .findingTransactions:
            .listDetails
        case .appleIntelligence, .cloudAssist:
            .sparkles
        }
    }
}

typealias ScanProgressHandler = @MainActor @Sendable (ScanProcessingStage) -> Void
