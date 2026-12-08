
import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: ChattyStore
    @State private var mostrandoSplash = true

    var body: some View {
        ZStack {
            if store.estaAutenticado {
                MainTabsView()
            } else {
                AuthView()
            }

            if mostrandoSplash {
                SplashView()
                    .transition(.opacity.combined(with: .scale(scale: 1.1)))
                    .zIndex(1)
            }
        }
        .animation(.easeInOut, value: store.estaAutenticado)
        .task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            withAnimation(.easeInOut(duration: 0.5)) { mostrandoSplash = false }
        }
    }
}
