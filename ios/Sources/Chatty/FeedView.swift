
import SwiftUI

struct FeedView: View {
    @EnvironmentObject var store: ChattyStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Text("Chatty")
                            .font(.system(size: 30, weight: .bold))

                        Spacer()

                        Image(systemName: "heart")
                            .font(.title2)

                        Image(systemName: "paperplane")
                            .font(.title2)
                    }
                    .padding(.horizontal)

                    historias

                    if store.publicaciones.isEmpty {
                        ContentUnavailableView(
                            "Todavía no hay publicaciones",
                            systemImage: "photo.on.rectangle.angled",
                            description: Text("Sé el primero en compartir algo.")
                        )
                        .padding(.top, 35)
                    }

                    ForEach(store.publicaciones) { post in
                        tarjeta(post)
                    }
                }
                .padding(.vertical)
            }
            .navigationBarHidden(true)
            .refreshable {
                await store.cargarPublicaciones()
            }
            .task {
                await store.cargarPublicaciones()
            }
        }
    }

    private var historias: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                VStack {
                    Circle()
                        .fill(ChattyTheme.gradient)
                        .frame(width: 64, height: 64)
                        .overlay {
                            Image(systemName: "plus")
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                        }

                    Text("Tu historia")
                        .font(.caption)
                }

                ForEach(0..<8, id: \.self) { index in
                    VStack {
                        Circle()
                            .stroke(
                                ChattyTheme.gradient,
                                lineWidth: 3
                            )
                            .frame(width: 68, height: 68)
                            .overlay {
                                Circle()
                                    .fill(ChattyTheme.secondaryBackground)
                                    .padding(4)
                                    .overlay {
                                        Image(systemName: "person.fill")
                                            .foregroundStyle(.secondary)
                                    }
                            }

                        Text("Usuario \(index + 1)")
                            .font(.caption)
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    private func tarjeta(_ post: Publicacion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Circle()
                    .fill(ChattyTheme.gradient)
                    .frame(width: 42, height: 42)
                    .overlay {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.white)
                    }

                VStack(alignment: .leading) {
                    Text(post.autorNombre ?? "Usuario Chatty")
                        .fontWeight(.semibold)

                    Text("@\(post.autorUsuario ?? "usuario")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "ellipsis")
            }
            .padding(.horizontal)

            Text(post.texto)
                .padding(.horizontal)

            Rectangle()
                .fill(ChattyTheme.secondaryBackground)
                .frame(height: 220)
                .overlay {
                    Image(systemName: "photo")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }

            HStack(spacing: 20) {
                Label("Me gusta", systemImage: "heart")
                Label("Comentar", systemImage: "bubble.right")
                Label("Compartir", systemImage: "paperplane")
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.subheadline)
            .padding(.horizontal)
            .padding(.bottom, 5)
        }
        .padding(.vertical, 12)
        .background(ChattyTheme.secondaryBackground.opacity(0.45))
    }
}
