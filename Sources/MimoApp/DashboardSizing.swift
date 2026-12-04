import SwiftUI

enum DashboardWindowSizing {
    static func maximumContentSize(visible: CGSize, titlebar: CGFloat) -> CGSize {
        CGSize(width: floor(visible.width * 0.90), height: max(1, floor(visible.height * 0.85) - titlebar))
    }

    static func contentSize(visible: CGSize, titlebar: CGFloat, preferredWidth: CGFloat,
                            idealHeight: CGFloat, manualSize: CGSize? = nil) -> CGSize {
        let maximum = maximumContentSize(visible: visible, titlebar: titlebar)
        return CGSize(width: min(manualSize?.width ?? preferredWidth, maximum.width),
                      height: min(manualSize?.height ?? ceil(idealHeight), maximum.height))
    }
}

enum DashboardHeightPart: Hashable, Sendable {
    case toolbar, cards, footer
}

struct DashboardHeightPreference: PreferenceKey {
    static let defaultValue: [DashboardHeightPart: CGFloat] = [:]

    static func reduce(value: inout [DashboardHeightPart: CGFloat], nextValue: () -> [DashboardHeightPart: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func dashboardHeight(_ part: DashboardHeightPart) -> some View {
        background(GeometryReader { geometry in
            Color.clear.preference(key: DashboardHeightPreference.self, value: [part: geometry.size.height])
        })
    }
}
