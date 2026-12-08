import SwiftUI

struct MainTabsView: View {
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
    }
}
