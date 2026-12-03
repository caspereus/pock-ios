//
//  ShareStoryKit.swift
//  Pock
//

import PhotosUI
import SwiftUI

enum ShareComposerStep: Equatable {
    case background
    case share
}

enum ShareStoryLayout: String, CaseIterable, Identifiable {
    case poster
    case corner
    case focus
    case highlight
    case clean

    var id: String { rawValue }

    var title: String {
        switch self {
        case .poster: "Poster"
        case .corner: "Corner"
        case .focus: "Focus"
        case .highlight: "Highlight"
        case .clean: "Clean"
        }
    }

    var subtitle: String {
        switch self {
        case .poster: "Full brand card"
        case .corner: "Stats bottom left"
        case .focus: "One big number"
        case .highlight: "Accent labels"
        case .clean: "Photo first"
        }
    }

    static let shareLayouts: [ShareStoryLayout] = [
        .poster, .corner, .focus, .highlight, .clean
    ]
}

enum ShareStoryTheme: String, CaseIterable, Identifiable {
    case aurora
    case midnight
    case daylight
    case trip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aurora: "Glow"
        case .midnight: "Bold"
        case .daylight: "Soft"
        case .trip: "Trip"
        }
    }

    var usesLightChrome: Bool {
        self == .daylight
    }

    var colors: [Color] {
        switch self {
        case .aurora:
            [AppTheme.splashTop, AppTheme.splashMid, AppTheme.splashBottom]
        case .midnight:
            [
                Color(red: 0.10, green: 0.18, blue: 0.42),
                Color(red: 0.05, green: 0.09, blue: 0.22),
            ]
        case .daylight:
            [
                Color(red: 0.97, green: 0.96, blue: 0.94),
                Color(red: 0.90, green: 0.93, blue: 0.98),
            ]
        case .trip:
            [AppTheme.tripSplashTop, AppTheme.tripSplashMid, AppTheme.tripSplashBottom]
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    var highlight: Color {
        switch self {
        case .aurora, .midnight, .trip:
            .white
        case .daylight:
            Color(red: 0.10, green: 0.12, blue: 0.16)
        }
    }

    var highlightInk: Color {
        switch self {
        case .aurora, .midnight, .trip:
            Color(red: 0.10, green: 0.12, blue: 0.16)
        case .daylight:
            .white
        }
    }

    static let tripThemes: [ShareStoryTheme] = [.trip, .midnight, .aurora, .daylight]
}

struct ShareStoryTemplate: Identifiable, Hashable {
    let layout: ShareStoryLayout
    let theme: ShareStoryTheme

    var id: String { "\(layout.rawValue)-\(theme.rawValue)" }

    var title: String { layout.title }
}

struct ShareStoryBackground: View {
    let theme: ShareStoryTheme
    var photo: UIImage?
    var size: CGSize

    var body: some View {
        ZStack {
            theme.gradient

            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()

                LinearGradient(
                    colors: [
                        .black.opacity(0.15),
                        .black.opacity(0.35),
                        .black.opacity(0.72),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }
}

struct ShareStoryChrome {
    let ink: Color
    let muted: Color
    let highlight: Color
    let highlightInk: Color

    init(theme: ShareStoryTheme, hasPhoto: Bool) {
        if hasPhoto {
            ink = .white
            muted = .white.opacity(0.82)
            highlight = .white
            highlightInk = Color(red: 0.10, green: 0.12, blue: 0.16)
        } else if theme.usesLightChrome {
            ink = Color(red: 0.10, green: 0.12, blue: 0.16)
            muted = ink.opacity(0.55)
            highlight = theme.highlight
            highlightInk = theme.highlightInk
        } else {
            ink = .white
            muted = .white.opacity(0.86)
            highlight = theme.highlight
            highlightInk = theme.highlightInk
        }
    }
}

struct ShareStoryPreviewFrame<Content: View>: View {
    var scale: CGFloat
    var designSize: CGSize
    @ViewBuilder var content: () -> Content

    private var corner: CGFloat { scale > 0.15 ? 18 : 10 }
    private var previewSize: CGSize {
        CGSize(width: designSize.width * scale, height: designSize.height * scale)
    }

    var body: some View {
        // Keep the export canvas anchored to the preview's top-left corner. A
        // centered scale transform can move the top of a tall story behind the
        // sheet chrome when the preview is measured by a ScrollView.
        ZStack(alignment: .topLeading) {
            content()
                .frame(width: designSize.width, height: designSize.height)
                .scaleEffect(scale, anchor: .topLeading)
        }
            .frame(width: previewSize.width, height: previewSize.height, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(AppTheme.divider.opacity(0.5), lineWidth: 1)
            }
    }
}

struct ShareContinueButton: View {
    var title: String = "Continue"
    var accent: Color = AppTheme.accent
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.app(size: 17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(AppTheme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
                .background(
                    isEnabled ? accent : accent.opacity(0.4),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

struct ShareBackgroundChooser: View {
    let themes: [ShareStoryTheme]
    @Binding var selectedTheme: ShareStoryTheme
    @Binding var photoItem: PhotosPickerItem?
    @Binding var backgroundPhoto: UIImage?
    var accent: Color = AppTheme.accent

    private var usesPhoto: Bool { backgroundPhoto != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            photoSection
            gradientSection
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Photo")
                .font(.app(size: AppType.subhead, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            AppGrouped {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    HStack(spacing: AppLayout.rowIconSpacing) {
                        AppRowIconBadge(
                            icon: usesPhoto ? .photo : .photoPlus,
                            color: accent
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(usesPhoto ? "Change photo" : "Choose from gallery")
                                .font(.app(size: AppType.headline, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(usesPhoto ? "Replace the current background" : "Use a photo as the story background")
                                .font(.app(size: AppType.caption, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Spacer(minLength: 8)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
                    }
                    .appRow()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .appRowSeparator(visible: usesPhoto, inset: 60)

                if usesPhoto {
                    Button {
                        photoItem = nil
                        backgroundPhoto = nil
                    } label: {
                        HStack(spacing: AppLayout.rowIconSpacing) {
                            AppIcon(.trash)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppTheme.expense)
                                .frame(width: 32, height: 32)

                            Text("Use a gradient instead")
                                .font(.app(size: AppType.headline, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)

                            Spacer(minLength: 8)
                        }
                        .appRow()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var gradientSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gradient")
                .font(.app(size: AppType.subhead, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            Text(usesPhoto
                 ? "Gradients apply after you remove the photo"
                 : "Pick a color background")
                .font(.app(size: AppType.caption, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary.opacity(0.9))

            let columns = Array(
                repeating: GridItem(.flexible(), spacing: 12),
                count: min(themes.count, 3)
            )

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(themes) { theme in
                    Button {
                        selectedTheme = theme
                        if usesPhoto {
                            photoItem = nil
                            backgroundPhoto = nil
                        }
                    } label: {
                        VStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(theme.gradient)
                                .frame(height: 72)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(
                                            !usesPhoto && selectedTheme == theme
                                                ? accent
                                                : Color.clear,
                                            lineWidth: 2.5
                                        )
                                }
                                .opacity(usesPhoto ? 0.45 : 1)

                            Text(theme.title)
                                .font(.app(size: AppType.caption, weight: .semibold))
                                .foregroundStyle(
                                    !usesPhoto && selectedTheme == theme
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary
                                )
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(theme.title)
                    .accessibilityAddTraits(!usesPhoto && selectedTheme == theme ? .isSelected : [])
                }
            }
            .disabled(usesPhoto)
        }
    }
}

struct ShareLayoutGrid<Thumbnail: View>: View {
    let layouts: [ShareStoryLayout]
    @Binding var selection: ShareStoryLayout
    var accent: Color = AppTheme.accent
    let thumbnail: (ShareStoryLayout) -> Thumbnail

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Text layout")
                .font(.app(size: AppType.subhead, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(layouts) { layout in
                    Button {
                        selection = layout
                    } label: {
                        VStack(spacing: 8) {
                            thumbnail(layout)
                                .frame(maxWidth: .infinity)
                                .aspectRatio(9 / 16, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(
                                            selection == layout
                                                ? accent
                                                : AppTheme.divider.opacity(0.45),
                                            lineWidth: selection == layout ? 2.5 : 1
                                        )
                                }
                                .shadow(
                                    color: .black.opacity(selection == layout ? 0.18 : 0.08),
                                    radius: selection == layout ? 12 : 6,
                                    y: 4
                                )

                            Text(layout.title)
                                .font(.app(size: AppType.caption, weight: .semibold))
                                .foregroundStyle(
                                    selection == layout
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary
                                )
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(layout.title)
                    .accessibilityAddTraits(selection == layout ? .isSelected : [])
                }
            }
        }
    }
}

enum SharePhotoLoader {
    static func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard let item else { return nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }
}
