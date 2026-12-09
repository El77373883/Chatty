import SwiftUI

struct MainTabsView: View {
    @Environment(\.scenePhase) private var fase

    var body: some View {
        TabView {
            FeedView()
                .tabItem {
                    Label("Inicio", systemImage: "house.fill")
                }

            DiscoverView()
                .tabItem {
                    Label("Explorar", systemImage: "magnifyingglass")
                }

            CreatePostView()
                .tabItem {
                    Label("Crear", systemImage: "plus.square")
                }

            BandejaMensajes()
                .tabItem {
                    Label("Mensajes", systemImage: "bubble.left.and.bubble.right.fill")
                }

            ProfileView()
                .tabItem {
                    Label("Perfil", systemImage: "person.crop.circle")
                }
        }
        .tint(ChattyTheme.purple)
        .task(id: fase) {
            // Mientras la app está abierta, avisa cada 45 s que sigues en línea
            guard fase == .active else { return }
            while !Task.isCancelled {
                await ServicioPresencia.ping()
                try? await Task.sleep(nanoseconds: 45_000_000_000)
            }
        }
    }
}
