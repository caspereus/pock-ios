//
//  RecapBackgroundScene.swift
//  Pock
//

import SwiftUI

private enum RecapPattern {
    case wave
    case diagonal
    case burst
    case arches
    case bars
    case split
    case target
    case grid
    case finale
}

private struct RecapBackgroundStyle {
    let pattern: RecapPattern
    let baseColors: [Color]
    let accentColors: [Color]

    private static func baseColors() -> [Color] {
        [
            Color(red: 0.025, green: 0.07, blue: 0.20),
            AppTheme.accentDeep,
            Color(red: 0.10, green: 0.24, blue: 0.56),
        ]
    }

    static func style(for type: MonthlyRecapSlideType) -> RecapBackgroundStyle {
        switch type {
        case .intro:
            RecapBackgroundStyle(
                pattern: .wave,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.splashTop,
                    AppTheme.accent,
                    AppTheme.accentDeep,
                ]
            )
        case .totalSpending:
            RecapBackgroundStyle(
                pattern: .diagonal,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.accentDeep,
                    AppTheme.splashMid,
                    AppTheme.accent,
                ]
            )
        case .topCategory:
            RecapBackgroundStyle(
                pattern: .burst,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.splashTop,
                    AppTheme.accent,
                    AppTheme.splashMid,
                ]
            )
        case .funBehavior:
            RecapBackgroundStyle(
                pattern: .arches,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.tripSplashTop,
                    AppTheme.tripSplashMid,
                    AppTheme.accent,
                ]
            )
        case .biggestDay:
            RecapBackgroundStyle(
                pattern: .bars,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.accentDeep,
                    AppTheme.accent,
                    AppTheme.splashTop,
                ]
            )
        case .monthComparison:
            RecapBackgroundStyle(
                pattern: .split,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.splashMid,
                    AppTheme.tripSplashMid,
                    AppTheme.accent,
                ]
            )
        case .goals:
            RecapBackgroundStyle(
                pattern: .target,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.tripSplashTop,
                    AppTheme.tripSplashMid,
                    AppTheme.splashTop,
                ]
            )
        case .insight:
            RecapBackgroundStyle(
                pattern: .grid,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.splashTop,
                    AppTheme.splashMid,
                    AppTheme.accentDeep,
                ]
            )
        case .finale:
            RecapBackgroundStyle(
                pattern: .finale,
                baseColors: baseColors(),
                accentColors: [
                    AppTheme.splashTop,
                    AppTheme.accent,
                    AppTheme.splashMid,
                ]
            )
        }
    }
}

/// A smooth, continuous line used for the recap's graphic patterns.
private struct RecapWaveShape: Shape {
    var phase: CGFloat
    var verticalPosition: CGFloat
    var amplitude: CGFloat

    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let segmentCount = 32
        let baseline = rect.height * verticalPosition
        let waveHeight = rect.height * amplitude

        var path = Path()
        for segment in 0...segmentCount {
            let progress = CGFloat(segment) / CGFloat(segmentCount)
            let angle = Double(progress) * .pi * 2.0 * 1.15 + Double(phase)
            let secondaryAngle = Double(progress) * .pi * 2.0 * 0.57 - Double(phase) * 0.6
            let x = rect.minX + rect.width * progress
            let y = baseline
                + CGFloat(sin(angle)) * waveHeight
                + CGFloat(sin(secondaryAngle)) * waveHeight * 0.38

            if segment == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        return path
    }
}

/// A lightly animated line grid for the insight slide.
private struct RecapGridShape: Shape {
    var phase: CGFloat

    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let columns = 8
        let rows = 11
        var path = Path()

        for column in 0...columns {
            let progress = CGFloat(column) / CGFloat(columns)
            let x = rect.minX + rect.width * progress
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(
                x: x + CGFloat(sin(Double(phase) * 0.45 + Double(column))) * 12,
                y: rect.maxY
            ))
        }

        for row in 0...rows {
            let progress = CGFloat(row) / CGFloat(rows)
            let y = rect.minY + rect.height * progress
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(
                x: rect.maxX,
                y: y + CGFloat(cos(Double(phase) * 0.35 + Double(row))) * 8
            ))
        }

        return path
    }
}

/// Full-bleed background patterns for the Monthly Recap story.
struct RecapBackgroundScene: View {
    var slideType: MonthlyRecapSlideType
    var reduceMotion: Bool

    private var style: RecapBackgroundStyle {
        RecapBackgroundStyle.style(for: slideType)
    }

    var body: some View {
        GeometryReader { geo in
            let backgroundStyle = style

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
                let phase = reduceMotion
                    ? 0
                    : CGFloat(timeline.date.timeIntervalSinceReferenceDate * .pi * 2.0 / 18.0)

                ZStack {
                    LinearGradient(
                        colors: backgroundStyle.baseColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Image("header-background")
                        .resizable()
                        .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .opacity(0.10)
                    .blendMode(.screen)
                    .environment(\.colorScheme, .dark)

                    patternView(
                        backgroundStyle.pattern,
                        colors: backgroundStyle.accentColors,
                        size: geo.size,
                        phase: phase
                    )
                    .opacity(0.64)
                    .mask(contentSafeMask)

                    contentContrastLayer
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .ignoresSafeArea()
        .animation(
            reduceMotion
                ? .easeInOut(duration: 0.2)
                : .easeInOut(duration: 0.9),
            value: slideType
        )
    }

    private var contentSafeMask: some View {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.92), location: 0),
                .init(color: .white.opacity(0.28), location: 0.22),
                .init(color: .white.opacity(0.04), location: 0.50),
                .init(color: .white.opacity(0.28), location: 0.78),
                .init(color: .white.opacity(0.92), location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var contentContrastLayer: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.02), location: 0),
                .init(color: .black.opacity(0.04), location: 0.22),
                .init(color: .black.opacity(0.08), location: 0.50),
                .init(color: .black.opacity(0.04), location: 0.78),
                .init(color: .black.opacity(0.02), location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func patternView(
        _ pattern: RecapPattern,
        colors: [Color],
        size: CGSize,
        phase: CGFloat
    ) -> some View {
        switch pattern {
        case .wave:
            ZStack {
                ribbon(
                    phase: phase,
                    verticalPosition: 0.14,
                    amplitude: 0.045,
                    size: size,
                    lineWidth: max(size.width * 0.095, 38),
                    colors: colors
                )
                ribbon(
                    phase: phase * 0.82 + 1.8,
                    verticalPosition: 0.84,
                    amplitude: 0.055,
                    size: size,
                    lineWidth: max(size.width * 0.11, 44),
                    colors: Array(colors.reversed())
                )
            }

        case .diagonal:
            ZStack {
                ForEach(0..<3, id: \.self) { index in
                    let color = colors[index % colors.count]
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.04), color.opacity(0.50), color.opacity(0.10)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: size.width * 0.70, height: max(size.height * 0.055, 28))
                        .rotationEffect(.degrees(-21))
                        .offset(
                            x: -size.width * 0.38 + CGFloat(index) * 22,
                            y: size.height * (0.76 + CGFloat(index) * 0.055)
                                + CGFloat(sin(Double(phase) * 0.42 + Double(index))) * 8
                        )
                }

                ForEach(0..<2, id: \.self) { index in
                    let color = colors[(index + 1) % colors.count]
                    Rectangle()
                        .fill(color.opacity(0.36))
                        .frame(width: size.width * 0.52, height: max(size.height * 0.045, 24))
                        .rotationEffect(.degrees(-21))
                        .offset(
                            x: size.width * 0.40 + CGFloat(index) * 18,
                            y: size.height * (0.18 + CGFloat(index) * 0.06)
                        )
                }
            }

        case .burst:
            ZStack {
                ForEach(0..<14, id: \.self) { index in
                    let color = colors[index % colors.count]
                    Rectangle()
                        .fill(color.opacity(0.52))
                        .frame(width: max(size.width * 0.014, 6), height: size.height * 0.22)
                        .rotationEffect(.degrees(Double(index) * 25.7 + Double(phase) * 2.2))
                        .offset(x: size.width * 0.36, y: size.height * 0.30)
                }

            }

        case .arches:
            ForEach(0..<6, id: \.self) { index in
                RecapWaveShape(
                    phase: phase * 0.55 + CGFloat(index) * 0.38,
                    verticalPosition: 0.20 + CGFloat(index) * 0.13,
                    amplitude: 0.028 + CGFloat(index) * 0.002
                )
                .stroke(
                    colors[index % colors.count].opacity(0.56),
                    style: StrokeStyle(
                        lineWidth: max(size.width * 0.012, 4),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(width: size.width * 1.16, height: size.height * 0.66)
                .rotationEffect(.degrees(-8))
                .offset(x: size.width * 0.08, y: size.height * 0.03)
            }

        case .bars:
            HStack(alignment: .bottom, spacing: max(size.width * 0.018, 8)) {
                ForEach(0..<8, id: \.self) { index in
                    let color = colors[index % colors.count]
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.22), color.opacity(0.78)],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .frame(
                            width: max(size.width * 0.065, 24),
                            height: size.height * (0.12 + CGFloat((index * 17) % 5) * 0.045)
                        )
                        .offset(y: CGFloat(sin(Double(phase) * 0.48 + Double(index))) * 8)
                }
            }
            .frame(width: size.width * 0.80, height: size.height * 0.34, alignment: .bottom)
            .rotationEffect(.degrees(-8))
            .offset(x: size.width * 0.08, y: size.height * 0.30)
            .opacity(0.76)

        case .split:
            ZStack {
                Rectangle()
                    .fill(colors[0].opacity(0.45))
                    .frame(width: size.width * 0.26, height: size.height * 1.18)
                    .rotationEffect(.degrees(-17))
                    .offset(x: -size.width * 0.62)

                Rectangle()
                    .fill(colors[1].opacity(0.48))
                    .frame(width: size.width * 0.26, height: size.height * 1.18)
                    .rotationEffect(.degrees(17))
                    .offset(x: size.width * 0.62)

                RecapWaveShape(
                    phase: phase,
                    verticalPosition: 0.78,
                    amplitude: 0.04
                )
                .stroke(
                    colors[2].opacity(0.68),
                    style: StrokeStyle(lineWidth: max(size.width * 0.012, 5), lineCap: .round)
                )
                .frame(width: size.width * 1.25, height: size.height)
                .rotationEffect(.degrees(-7))
            }

        case .target:
            ZStack {
                ForEach(0..<5, id: \.self) { index in
                    Circle()
                        .trim(from: 0.08, to: 0.88)
                        .stroke(
                            colors[index % colors.count].opacity(0.18 + Double(index) * 0.06),
                            style: StrokeStyle(lineWidth: max(size.width * 0.012, 4), lineCap: .round)
                        )
                        .frame(width: size.width * (0.28 + CGFloat(index) * 0.14))
                        .rotationEffect(.degrees(Double(index) * 12 + Double(phase) * 3.0))
                }
            }
            .offset(x: size.width * 0.24, y: size.height * 0.24)

        case .grid:
            RecapGridShape(phase: phase)
                .stroke(
                    LinearGradient(
                        colors: colors.map { $0.opacity(0.08) },
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(size.width * 0.003, 1.2)
                )
                .frame(width: size.width * 1.12, height: size.height * 0.72)
                .rotationEffect(.degrees(-10))
                .offset(x: size.width * 0.18, y: size.height * 0.22)

        case .finale:
            ZStack {
                ribbon(
                    phase: phase * 0.8,
                    verticalPosition: 0.20,
                    amplitude: 0.08,
                    size: size,
                    lineWidth: max(size.width * 0.13, 52),
                    colors: colors
                )
                ribbon(
                    phase: phase * 0.6 + 2.2,
                    verticalPosition: 0.78,
                    amplitude: 0.075,
                    size: size,
                    lineWidth: max(size.width * 0.10, 42),
                    colors: Array(colors.reversed())
                )
            }
        }
    }

    private func ribbon(
        phase: CGFloat,
        verticalPosition: CGFloat,
        amplitude: CGFloat,
        size: CGSize,
        lineWidth: CGFloat,
        colors: [Color]
    ) -> some View {
        let gradient = LinearGradient(
            colors: colors.map { $0.opacity(0.62) },
            startPoint: .leading,
            endPoint: .trailing
        )

        return ZStack {
            RecapWaveShape(
                phase: phase,
                verticalPosition: verticalPosition,
                amplitude: amplitude
            )
            .stroke(
                colors[0].opacity(0.16),
                style: StrokeStyle(lineWidth: lineWidth * 1.55, lineCap: .round, lineJoin: .round)
            )
            .blur(radius: 16)

            RecapWaveShape(
                phase: phase,
                verticalPosition: verticalPosition,
                amplitude: amplitude
            )
            .stroke(
                gradient,
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: size.width, height: size.height)
        .opacity(0.76)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
