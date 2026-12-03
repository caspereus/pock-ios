//
//  MonthlyRecapShareSheet.swift
//  Pock
//

import Photos
import SwiftUI

struct MonthlyRecapShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TransactionStore.self) private var store

    let data: MonthlyRecapData

    @State private var shareImage: UIImage?
    @State private var alertMessage: String?
    @State private var isPreparing = false
    @State private var isSaved = false

    private let previewScale: CGFloat = 0.22
    private let theme = ShareStoryTheme.aurora

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ShareStoryPreviewFrame(
                        scale: previewScale,
                        designSize: RecapShareCard.designSize
                    ) {
                        RecapShareCard(
                            data: data,
                            theme: theme,
                            hideAmounts: false
                        )
                    }
                    .frame(maxWidth: .infinity)
                    .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
                    .padding(.top, 4)
                    .accessibilityHidden(true)

                    Button(action: saveImage) {
                        Label { Text(L10n.string("Download image")) } icon: { AppIcon(.download) }
                            .font(.app(size: AppType.title, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(AppTheme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(shareImage == nil || isPreparing)
                    .opacity(shareImage == nil || isPreparing ? 0.55 : 1)

                    AppGrouped {
                        ForEach(GoalShareDestination.allCases) { destination in
                            shareOption(destination)
                                .appRowSeparator(
                                    visible: destination != .more,
                                    inset: AppLayout.separatorInset
                                )
                        }
                    }
                    .opacity(isPreparing ? 0.45 : 1)
                    .allowsHitTesting(!isPreparing)
                }
                .padding(.top, SheetLayout.header)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .sheetContentPadding()
            .sheetNavigationTitle(L10n.string("Share recap"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CloseToolbarButton { dismiss() }
                }
            }
            .overlay {
                if isPreparing {
                    ProgressView()
                        .tint(AppTheme.accent)
                }
            }
        }
        .sheetPresentation(detents: [.large])
        .alert(L10n.string("Can't open app"), isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button(L10n.string("OK"), role: .cancel) { alertMessage = nil }
            if alertMessage != nil {
                Button(L10n.string("Share another way")) {
                    share(.more)
                }
            }
        } message: {
            Text(alertMessage ?? "")
        }
        .alert(L10n.string("Saved to Photos"), isPresented: $isSaved) {
            Button(L10n.string("OK"), role: .cancel) { isSaved = false }
        }
        .task {
            await prepareImage()
        }
    }

    private func shareOption(_ destination: GoalShareDestination) -> some View {
        Button {
            share(destination)
        } label: {
            HStack(alignment: .center, spacing: AppLayout.rowIconSpacing) {
                AppIcon(destination.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
                    .background(destination.tint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(destination.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(destination.subtitle)
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func prepareImage() async {
        isPreparing = true
        defer { isPreparing = false }
        shareImage = GoalShareService.render(
            RecapShareCard(
                data: data,
                theme: theme,
                hideAmounts: false
            ),
            size: RecapShareCard.designSize
        )
    }

    private func share(_ destination: GoalShareDestination) {
        guard let image = shareImage else {
            Task {
                await prepareImage()
                share(destination)
            }
            return
        }

        let message = shareMessage()

        switch destination {
        case .instagramStories:
            let ok = GoalShareService.shareToInstagramStories(
                image: image,
                top: theme.colors.first ?? AppTheme.splashTop,
                bottom: theme.colors.last ?? AppTheme.splashBottom
            )
            if !ok {
                alertMessage = L10n.string("Instagram Stories isn’t available on this device.")
            }
        case .whatsApp:
            let ok = GoalShareService.shareToWhatsApp(message: message)
            if !ok {
                GoalShareService.presentSystemShare(image: image, message: message)
            }
        case .more:
            GoalShareService.presentSystemShare(image: image, message: message)
        }
    }

    private func shareMessage() -> String {
        L10n.string("My \(data.monthName) with Pock: \(data.compactTotalText) tracked.")
    }

    private func saveImage() {
        guard let shareImage else { return }

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in
                    alertMessage = L10n.string("Pock needs Photos access to save your recap image.")
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: shareImage)
            }) { success, _ in
                Task { @MainActor in
                    if success {
                        isSaved = true
                    } else {
                        alertMessage = L10n.string("We couldn't save the recap image to Photos.")
                    }
                }
            }
        }
    }
}
