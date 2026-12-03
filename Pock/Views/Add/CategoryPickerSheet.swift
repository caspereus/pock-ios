//
//  CategoryPickerSheet.swift
//  Pock
//

import SwiftUI

struct CategoryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let categories: [SpendCategory]
    @Binding var selection: SpendCategory?
    var tint: Color = AppTheme.accent

    private var style: AppSheetStyle {
        categories.count <= 5 ? .compactPicker : .picker
    }

    var body: some View {
        AppBottomSheet(title: "Category", style: style) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(categories) { category in
                        Button {
                            selection = category
                            dismiss()
                        } label: {
                            HStack(spacing: AppLayout.rowIconSpacing) {
                                CategoryIcon(category: category, size: AppLayout.rowIcon)
                                Text(category.title)
                                    .font(.app(size: AppType.headline, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                if selection == category {
                                    AppIcon(.check)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(tint)
                                }
                            }
                            .appRow()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == category ? .isSelected : [])
                        .appRowSeparator(visible: !categories.isLast(category))
                    }
                }
                .appGrouped()
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
            }
        }
    }
}
