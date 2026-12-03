//
//  AppPressButtonStyle.swift
//  Pock
//

import SwiftUI

/// Shared press feedback for keys, cards, and compact controls.
struct AppPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var pressedOpacity: Double = 0.85
    var duration: TimeInterval = 0.12
    var respectsReduceMotion: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        PressBody(
            configuration: configuration,
            scale: scale,
            pressedOpacity: pressedOpacity,
            duration: duration,
            respectsReduceMotion: respectsReduceMotion
        )
    }

    private struct PressBody: View {
        let configuration: Configuration
        var scale: CGFloat
        var pressedOpacity: Double
        var duration: TimeInterval
        var respectsReduceMotion: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let motionOff = respectsReduceMotion && reduceMotion
            configuration.label
                .scaleEffect(configuration.isPressed && !motionOff ? scale : 1)
                .opacity(configuration.isPressed ? pressedOpacity : 1)
                .animation(motionOff ? nil : .easeOut(duration: duration), value: configuration.isPressed)
        }
    }
}

extension ButtonStyle where Self == AppPressButtonStyle {
    static var appPress: AppPressButtonStyle { AppPressButtonStyle() }

    static func appPress(
        scale: CGFloat,
        opacity: Double = 0.85,
        duration: TimeInterval = 0.12
    ) -> AppPressButtonStyle {
        AppPressButtonStyle(scale: scale, pressedOpacity: opacity, duration: duration)
    }
}
