
import SwiftUI

enum ChattyTheme {
    static let purple = Color(red: 0.48, green: 0.25, blue: 0.95)
    static let blue = Color(red: 0.15, green: 0.55, blue: 1.0)

    static let gradient = LinearGradient(
        colors: [purple, blue],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let background = Color(uiColor: .systemBackground)
    static let secondaryBackground = Color(uiColor: .secondarySystemBackground)
}
