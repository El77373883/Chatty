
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

            ClipsView()
                .tabItem {
                    Label("Clips", systemImage: "play.rectangle")
                }

            ProfileView()
                .tabItem {
                    Label("Perfil", systemImage: "person.crop.circle")
                }
        }
        .tint(ChattyTheme.purple)
    }
}
