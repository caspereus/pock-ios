//
//  AppFont.swift
//  Pock
//

import SwiftUI

extension Font {
    static func app(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo textStyle: Font.TextStyle? = nil
    ) -> Font {
        switch AppTypography.shared.choice {
        case .system:
            return .system(size: size, weight: weight, design: design)
        }
    }
}
