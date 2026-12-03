//
//  AppIcon.swift
//  Pock
//

import SwiftUI

/// Tabler outline icons shipped as template assets (`icon-*` in the catalog).
enum AppIconName: String, Hashable, Sendable {
    case plus
    case check
    case x
    case trash
    case search
    case bell
    case pencil
    case calendar
    case `repeat`
    case adjustments
    case scan
    case wallet
    case buildingBank = "building-bank"
    case circleCheck = "circle-check"
    case arrowUpRight = "arrow-up-right"
    case arrowDownRight = "arrow-down-right"
    case arrowDownLeft = "arrow-down-left"
    case arrowUp = "arrow-up"
    case arrowDown = "arrow-down"
    case arrowRight = "arrow-right"
    case arrowsExchange = "arrows-exchange"
    case externalLink = "external-link"
    case download
    case cash
    case plane
    case selector
    case backspace
    case alertCircle = "alert-circle"
    case alertTriangle = "alert-triangle"
    case flag
    case flagOff = "flag-off"
    case playerTrackNext = "player-track-next"
    case settings
    case minus
    case number = "number-123"
    case playerPause = "player-pause"
    case playerPlay = "player-play"
    case circlePlus = "circle-plus"
    case share = "share-2"
    case layoutGrid = "layout-grid"
    case typography
    case tray
    case wifiOff = "wifi-off"
    case circleX = "circle-x"
    case equal
    case eye
    case eyeOff = "eye-off"
    case camera
    case message
    case dotsCircle = "dots-circle-horizontal"
    case photo
    case photoPlus = "photo-plus"
    case file
    case listDetails = "list-details"
    case sparkles
    case star
    case cup
    case trendingDown = "trending-down"
    case target
    case faceId = "face-id"
    case fingerprint
    case circle
    case lock

    var assetName: String { "icon-\(rawValue)" }
}

/// Template Tabler icon sized for inline UI use.
struct AppIcon: View {
    let name: AppIconName
    var size: CGFloat = 20
    var weight: Font.Weight = .regular

    init(_ name: AppIconName, size: CGFloat = 20, weight: Font.Weight = .regular) {
        self.name = name
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Image(name.assetName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
