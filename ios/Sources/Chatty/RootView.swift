
import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: ChattyStore

    var body: some View {
        Group {
            if store.estaAutenticado {
                MainTabsView()
            } else {
                AuthView()
            }
        }
        .animation(.easeInOut, value: store.estaAutenticado)
    }
}
