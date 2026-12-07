
import SwiftUI

struct FeedView: View {
    @EnvironmentObject var store: ChattyStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {

                    // HISTORIAS
                    historiasSection

                    // PUBLICACIONES
                    publicacionesSection
                }
                .padding(.bottom, 24)
            }
            .background(ChattyTheme.background)
            .navigationTitle("Chatty")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        // Acción para futuras notificaciones
                    } label: {
                        Image(systemName: "bell")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                }
            }
            .refreshable {
                await store.cargarPublicaciones()
            }
            .task {
                await store.cargarPublicaciones()
            }
        }
    }

    // MARK: - HISTORIAS

    private var historiasSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Historias")
                .font(.headline)
                .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {

                    VStack(spacing: 6) {
                        ZStack(alignment: .bottomTrailing) {
                            Circle()
                                .fill(ChattyTheme.gradient)
                                .frame(width: 62, height: 62)
                                .overlay {
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 25))
                                        .foregroundColor(.white)
                                }

                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 21))
                                .foregroundColor(.blue)
                                .background(Color.white.clipShape(Circle()))
                        }

                        Text("Tu historia")
                            .font(.caption)
                            .foregroundColor(.primary)
                    }

                    ForEach(0..<5, id: \.self) { index in
                        VStack(spacing: 6) {
                            Circle()
                                .stroke(
                                    ChattyTheme.gradient,
                                    lineWidth: 3
                                )
                                .frame(width: 66, height: 66)
                                .overlay {
                                    Circle()
                                        .fill(Color.gray.opacity(0.25))
                                        .padding(5)
                                        .overlay {
                                            Image(systemName: "person.fill")
                                                .font(.system(size: 24))
                                                .foregroundColor(.secondary)
                                        }
                                }

                            Text("Usuario \(index + 1)")
                                .font(.caption)
                                .foregroundColor(.primary)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.top, 12)
    }

    // MARK: - PUBLICACIONES

    private var publicacionesSection: some View {
        VStack(spacing: 18) {
            if store.cargandoPublicaciones {
                ProgressView("Cargando publicaciones...")
                    .padding(.vertical, 40)

            } else if store.publicaciones.isEmpty {
                estadoVacio

            } else {
                ForEach(store.publicaciones) { publicacion in
                    tarjetaPublicacion(publicacion)
                }
            }
        }
        .padding(.horizontal)
    }

    // MARK: - ESTADO VACÍO COMPATIBLE CON IOS 16

    private var estadoVacio: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 42))
                .foregroundColor(.secondary)

            Text("No hay publicaciones")
                .font(.headline)

            Text("Cuando alguien publique, aparecerá aquí.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }

    // MARK: - TARJETA DE PUBLICACIÓN

    private func tarjetaPublicacion(_ publicacion: Publicacion) -> some View {
        VStack(alignment: .leading, spacing: 12) {

            // Usuario
            HStack(spacing: 10) {
                Circle()
                    .fill(ChattyTheme.gradient)
                    .frame(width: 42, height: 42)
                    .overlay {
                        Image(systemName: "person.fill")
                            .foregroundColor(.white)
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text(publicacion.nombre)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Text("@\(publicacion.usuario)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button {
                    // Menú de publicación pendiente de implementar
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20))
                        .foregroundColor(.primary)
                }
            }

            // Texto
            if !publicacion.texto.isEmpty {
                Text(publicacion.texto)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Imagen o contenido multimedia
            if let urlString = publicacion.mediaURL,
               let url = URL(string: urlString) {

                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 300)
                            .clipped()

                    case .failure:
                        imagenNoDisponible

                    case .empty:
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .frame(height: 250)

                    @unknown default:
                        imagenNoDisponible
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))

            }

            // Acciones
            HStack(spacing: 25) {
                Button {
                    // Aquí conectaremos el sistema de likes
                } label: {
                    Label("Me gusta", systemImage: "heart")
                        .foregroundColor(.primary)
                }

                Button {
                    // Aquí conectaremos los comentarios
                } label: {
                    Label("Comentar", systemImage: "bubble.right")
                        .foregroundColor(.primary)
                }

                Button {
                    // Compartir publicación
                } label: {
                    Label("Compartir", systemImage: "paperplane")
                        .foregroundColor(.primary)
                }

                Spacer()
            }
            .font(.caption)
            .padding(.top, 4)
        }
        .padding(14)
        .background(ChattyTheme.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var imagenNoDisponible: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(Color.gray.opacity(0.15))
            .frame(maxWidth: .infinity)
            .frame(height: 250)
            .overlay {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
            }
    }
}
