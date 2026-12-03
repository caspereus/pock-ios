//
//  RepeatPickerSheet.swift
//  Pock
//

import SwiftUI

struct RepeatPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var frequency: RecurringFrequency?
    @Binding var hasEndDate: Bool
    @Binding var endDate: Date

    var startDate: Date
    var includeNever: Bool = true

    @State private var showDatePicker = false

    private var options: [RepeatOption] {
        var items: [RepeatOption] = []
        if includeNever {
            items.append(RepeatOption(frequency: nil))
        }
        items.append(contentsOf: RecurringFrequency.allCases.map(RepeatOption.init))
        return items
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    optionsCard

                    if frequency != nil {
                        endDateSection
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    Text(footer)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, SheetLayout.header)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .sheetContentPadding()
            .appSheetChrome(title: "Repeat", onClose: { dismiss() })
            .animation(.snappy(duration: 0.22), value: frequency)
            .animation(.snappy(duration: 0.22), value: hasEndDate)
            .sensoryFeedback(.selection, trigger: frequency)
            .onChange(of: hasEndDate) { _, on in
                guard on, endDate < startDate else { return }
                endDate = Calendar.current.date(byAdding: .month, value: 12, to: startDate) ?? startDate
            }
            .sheet(isPresented: $showDatePicker) {
                datePickerSheet
            }
        }
        .sheetPresentation(.picker)
    }

    private var optionsCard: some View {
        AppGrouped {
            ForEach(options) { option in
                optionRow(option)
                    .appRowSeparator(visible: !options.isLast(option), inset: AppLayout.rowH)
            }
        }
    }

    private func optionRow(_ option: RepeatOption) -> some View {
        let selected = frequency == option.frequency

        return Button {
            frequency = option.frequency
            if option.frequency == nil {
                hasEndDate = false
            }
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.app(size: 16, weight: selected ? .semibold : .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(option.subtitle)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 8)

                if selected {
                    AppIcon(.check)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(selected ? AppTheme.accentSoft : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(option.title)
        .accessibilityValue(option.subtitle)
    }

    private var endDateSection: some View {
        VStack(spacing: 10) {
            Toggle(isOn: $hasEndDate) {
                Text("End repeat")
                    .font(.app(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .tint(AppTheme.accent)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(AppTheme.surface, in: Capsule())

            if hasEndDate {
                Button {
                    showDatePicker = true
                } label: {
                    HStack(spacing: 10) {
                        AppIcon(.calendar)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(endDate, format: .dateTime.day().month(.wide).year())
                            .font(.app(size: 15, weight: .medium))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(AppTheme.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("End date")
                .accessibilityValue(endDate.formatted(.dateTime.day().month(.wide).year()))
            }
        }
    }

    private var footer: String {
        guard let frequency else {
            return "This transaction is logged once."
        }
        if hasEndDate {
            return "Repeats \(frequency.summary.lowercased()) until \(endDate.formatted(.dateTime.day().month(.wide).year()))."
        }
        return "Repeats \(frequency.summary.lowercased()) starting \(startDate.formatted(.dateTime.day().month(.wide).year()))."
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                "Ends",
                selection: $endDate,
                in: startDate...,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(SheetLayout.horizontal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDatePicker = false }
                }
            }
        }
        .sheetPresentation(.medium)
    }
}

private struct RepeatOption: Identifiable {
    let frequency: RecurringFrequency?

    var id: String { frequency?.rawValue ?? "never" }
    var title: String { frequency?.title ?? L10n.string("Never") }
    var subtitle: String { frequency?.summary ?? L10n.string("Log this once") }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            RepeatPickerSheet(
                frequency: .constant(.monthly),
                hasEndDate: .constant(false),
                endDate: .constant(Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now),
                startDate: .now
            )
        }
        .preferredColorScheme(.light)
}
