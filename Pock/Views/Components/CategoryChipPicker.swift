//
//  CategoryChipPicker.swift
//  Pock
//

import SwiftUI

struct LabeledChip<Icon: View>: View {
    var title: String
    var tint: Color = AppTheme.accent
    var isHighlighted: Bool = true
    var isPending: Bool = false
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        HStack(spacing: 6) {
            icon()
            Text(title)
                .font(.app(size: AppType.caption, weight: .semibold))
                .foregroundStyle(isHighlighted ? tint : AppTheme.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(
            isHighlighted ? tint.opacity(0.14) : AppTheme.inset,
            in: Capsule()
        )
        .overlay {
            Capsule()
                .strokeBorder(border, style: StrokeStyle(lineWidth: 1.5, dash: isPending && !isHighlighted ? [5, 4] : []))
        }
    }

    private var border: Color {
        if isHighlighted { return tint }
        if isPending { return tint.opacity(0.55) }
        return AppTheme.textSecondary.opacity(0.34)
    }
}

struct LabeledChipPicker<Item: Identifiable, Icon: View>: View where Item.ID: Hashable {
    let items: [Item]
    var selectedID: Item.ID?
    var tint: Color = AppTheme.accent
    var isPending: Bool = false
    var title: (Item) -> String
    @ViewBuilder var icon: (Item) -> Icon
    var onSelect: (Item) -> Void

    var body: some View {
        ChipFlow(spacing: 8) {
            ForEach(items) { item in
                chip(item)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy(duration: 0.22), value: items.map(\.id))
    }

    private func chip(_ item: Item) -> some View {
        let isSelected = selectedID == item.id

        return Button {
            onSelect(item)
        } label: {
            LabeledChip(
                title: title(item),
                tint: tint,
                isHighlighted: isSelected,
                isPending: isPending,
                icon: { icon(item) }
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(item))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(in: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = layout(in: bounds.width, subviews: subviews).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func layout(in maxWidth: CGFloat, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }

            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }

        return (
            CGSize(width: maxWidth.isFinite ? maxWidth : usedWidth, height: y + rowHeight),
            frames
        )
    }
}

struct CategoryChipPicker: View {
    let categories: [SpendCategory]
    var selected: SpendCategory?
    var tint: Color = AppTheme.accent
    var needsAttention: Bool = false
    var onSelect: (SpendCategory) -> Void

    var body: some View {
        LabeledChipPicker(
            items: categories,
            selectedID: selected?.id,
            tint: tint,
            isPending: needsAttention,
            title: { $0.title },
            icon: { CategoryIcon(category: $0, size: 18) },
            onSelect: onSelect
        )
        .accessibilityHint(needsAttention ? "Required. Choose a category to save." : "")
    }
}

#Preview("Expense") {
    CategoryChipPicker(
        categories: SpendCategory.defaults(for: .expense),
        selected: .food,
        onSelect: { _ in }
    )
    .padding()
}

#Preview("Income") {
    CategoryChipPicker(
        categories: SpendCategory.defaults(for: .income),
        selected: .salary,
        tint: AppTheme.income,
        onSelect: { _ in }
    )
    .padding()
}
