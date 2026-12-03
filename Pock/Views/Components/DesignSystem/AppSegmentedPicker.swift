//
//  AppSegmentedPicker.swift
//  Pock
//

import SwiftUI

/// Native segmented control used across Pock for peer choices
/// (expense / income, Day / Week / Month, list filters, chart ranges).
struct AppSegmentedPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    var accessibilityTitle: ((Option) -> String)?
    var tint: Color?
    var label: String

    init(
        options: [Option],
        selection: Binding<Option>,
        title: @escaping (Option) -> String,
        accessibilityTitle: ((Option) -> String)? = nil,
        tint: Color? = nil,
        label: String = "Options"
    ) {
        self.options = options
        self._selection = selection
        self.title = title
        self.accessibilityTitle = accessibilityTitle
        self.tint = tint
        self.label = label
    }

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(options) { option in
                Text(title(option)).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .modifier(AppSegmentedTintModifier(tint: tint))
        .accessibilityLabel(label)
        .accessibilityValue(accessibilityTitle?(selection) ?? title(selection))
    }
}

private struct AppSegmentedTintModifier: ViewModifier {
    let tint: Color?

    func body(content: Content) -> some View {
        if let tint {
            content.tint(tint)
        } else {
            content
        }
    }
}
