//
//  MonthlyRecapStoryView.swift
//  Pock
//

import SwiftUI

struct MonthlyRecapStoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(TransactionStore.self) private var store

    let data: MonthlyRecapData

    @State private var index = 0
    @State private var progress: CGFloat = 0
    @State private var isHolding = false
    @State private var contentPhase: RecapContentPhase = .none
    @State private var showShare = false
    @State private var dragOffset: CGFloat = 0
    @State private var pressStartedAt: Date?
    @State private var slideDirection: CGFloat = 1

    private let slideDuration: TimeInterval = 5.2

    private var currentSlide: MonthlyRecapSlide {
        data.slides[index]
    }

    /// Progress + logo/month + close row, laid out inside the safe-area-respecting shell.
    private let chromeBodyHeight: CGFloat = 70

    var body: some View {
        GeometryReader { geo in
            let chromeHeight = chromeBodyHeight
            let bottomInset = geo.safeAreaInsets.bottom

            ZStack {
                RecapBackgroundScene(
                    slideType: currentSlide.type,
                    reduceMotion: reduceMotion
                )
                .ignoresSafeArea()

                // Navigation layer (inactive on finale so share controls stay tappable).
                if currentSlide.type != .finale {
                    Color.clear
                        .contentShape(Rectangle())
                        .padding(.top, chromeHeight)
                        .padding(.bottom, bottomInset)
                        .gesture(storyDragGesture(width: geo.size.width, chromeHeight: chromeHeight))
                }

                MonthlyRecapSlideView(
                    data: data,
                    slide: currentSlide,
                    contentPhase: contentPhase,
                    hideAmounts: false,
                    topChromeInset: chromeHeight,
                    bottomSafeInset: 0,
                    onShare: { showShare = true }
                )
                .id(currentSlide.id)
                .transition(.asymmetric(
                    insertion: .offset(x: slideDirection * 34).combined(with: .opacity),
                    removal: .offset(x: -slideDirection * 24).combined(with: .opacity)
                ))
                .offset(x: dragOffset)
                .opacity(1 - min(abs(dragOffset) / 280, 0.35))
                .allowsHitTesting(currentSlide.type == .finale)

                if currentSlide.type == .finale {
                    HStack(spacing: 0) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { goPrevious() }
                            .frame(width: geo.size.width * 0.22)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, chromeHeight)
                    .padding(.bottom, 160)
                }

                storyChrome()
            }
        }
        .persistentSystemOverlays(.hidden)
        .task(id: index) {
            await runSlideTimeline()
        }
        .sheet(isPresented: $showShare) {
            MonthlyRecapShareSheet(data: data)
        }
        .sensoryFeedback(.selection, trigger: index)
    }

    // MARK: - Chrome

    private func storyChrome() -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    BrandLogo(style: .lock, color: .white.opacity(0.92))

                    Text(data.monthName)
                        .font(.app(size: AppType.caption, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.18), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.string("Close"))
                }

                RecapStoryProgressView(
                    count: data.slides.count,
                    currentIndex: index,
                    progress: progress
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 8)

            Spacer()
        }
    }

    // MARK: - Gestures

    /// Unified drag handles hold-to-pause, tap zones, and swipe navigation.
    private func storyDragGesture(width: CGFloat, chromeHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pressStartedAt == nil {
                    pressStartedAt = .now
                }
                let distance = hypot(value.translation.width, value.translation.height)
                isHolding = true
                if distance >= 12 {
                    dragOffset = value.translation.width * 0.85
                }
            }
            .onEnded { value in
                let heldFor = pressStartedAt.map { Date.now.timeIntervalSince($0) } ?? 0
                pressStartedAt = nil
                defer {
                    isHolding = false
                    withAnimation(.snappy(duration: 0.22)) {
                        dragOffset = 0
                    }
                }

                let distance = hypot(value.translation.width, value.translation.height)
                let threshold = width * 0.16

                if abs(value.translation.width) > threshold {
                    if value.translation.width < 0 {
                        goNext()
                    } else {
                        goPrevious()
                    }
                    return
                }

                // Short presses navigate; longer holds only pause.
                if distance < 12, heldFor < 0.38, value.startLocation.y > chromeHeight {
                    if value.startLocation.x < width * 0.33 {
                        goPrevious()
                    } else {
                        goNext()
                    }
                }
            }
    }

    // MARK: - Navigation

    private func goNext() {
        guard index < data.slides.count - 1 else {
            progress = 1
            return
        }
        slideDirection = 1
        withAnimation(storyTransitionAnimation) {
            index += 1
            progress = 0
            contentPhase = .none
            dragOffset = 0
        }
    }

    private func goPrevious() {
        guard index > 0 else {
            progress = 0
            return
        }
        slideDirection = -1
        withAnimation(storyTransitionAnimation) {
            index -= 1
            progress = 0
            contentPhase = .none
            dragOffset = 0
        }
    }

    // MARK: - Timeline

    private var storyTransitionAnimation: Animation {
        reduceMotion
            ? .easeOut(duration: 0.18)
            : .spring(response: 0.46, dampingFraction: 0.92, blendDuration: 0.12)
    }

    @MainActor
    private func runSlideTimeline() async {
        progress = 0
        contentPhase = .none

        let stepDelay: Duration = reduceMotion
            ? .milliseconds(40)
            : .milliseconds(110)

        try? await Task.sleep(for: stepDelay)
        guard !Task.isCancelled else { return }
        withAnimation(storyTransitionAnimation) {
            contentPhase = .headline
        }

        try? await Task.sleep(for: stepDelay)
        guard !Task.isCancelled else { return }
        withAnimation(storyTransitionAnimation) {
            contentPhase = .hero
        }

        try? await Task.sleep(for: stepDelay)
        guard !Task.isCancelled else { return }
        withAnimation(storyTransitionAnimation) {
            contentPhase = .support
        }

        // Finale waits for the user — no auto-advance.
        if currentSlide.type == .finale {
            progress = 1
            return
        }

        await advanceProgress(duration: reduceMotion ? slideDuration * 1.6 : slideDuration)
    }

    @MainActor
    private func advanceProgress(duration: TimeInterval) async {
        let tick: TimeInterval = 1.0 / 30.0
        var elapsed: TimeInterval = 0

        while elapsed < duration {
            if Task.isCancelled { return }
            try? await Task.sleep(for: .seconds(tick))
            if isHolding { continue }
            elapsed += tick
            progress = CGFloat(elapsed / duration)
        }

        guard !Task.isCancelled else { return }
        goNext()
    }
}
