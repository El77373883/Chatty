
import SwiftUI

@main
struct ChattyApp: App {
    @StateObject private var store = ChattyStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(store.colorScheme)
        }
    }
}
