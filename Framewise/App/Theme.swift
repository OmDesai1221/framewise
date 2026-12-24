import SwiftUI

/// Colours borrowed from the darkroom: a safelight for guidance, fresh print white for text.
enum Theme {
    static let background = Color(red: 0.043, green: 0.039, blue: 0.043)
    static let surface = Color(red: 0.11, green: 0.10, blue: 0.105)
    /// Safelight orange. Means "something to change".
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.24)
    /// Means "leave it as it is".
    static let good = Color(red: 0.62, green: 0.90, blue: 0.72)
    static let text = Color(red: 0.96, green: 0.94, blue: 0.92)
    static let secondaryText = Color(red: 0.70, green: 0.67, blue: 0.66)
}
