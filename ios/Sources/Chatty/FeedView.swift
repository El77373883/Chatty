

import SwiftUI
import PhotosUI

struct FeedView: View {
    @EnvironmentObject var store: ChattyStore
    @State private var seleccionHistoria: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    historias

                    if store.cargando {
                        ProgressView("Cargando publicaciones...")
                            .padding(.top, 30)
                    } else if store.publicaciones.isEmpty {
                        feedVacio
                    } else {
                        LazyVStack(spacing: 18) {
                            ForEach(store.publicaciones) { publicacion in
                                PublicacionCard(publicacion: publicacion)
                            }
                        }
                    }
                }
                .padding(.vertical)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Chatty")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await store.cargarPublicaciones()
            }
            .task {
                if store.publicaciones.isEmpty {
                    await store.cargarPublicaciones()
                }
            }
        }
    }

    private var historias: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Historias")
                .font(.headline)
                .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    PhotosPicker(
                        selection: $seleccionHistoria,
                        matching: .any(of: [.images, .videos])
                    ) {
                        historia(nombre: "Tu historia", propia: true)
                    }
                    .buttonStyle(.plain)

                    historia(nombre: "Descubrir")
                    historia(nombre: "Amigos")
                    historia(nombre: "Tendencias")
                    historia(nombre: "Chatty")
                }
                .padding(.horizontal)
            }

            if seleccionHistoria != nil {
                Text("Archivo elegido. Todavía falta programar la subida.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
        }
    }

    private func historia(
        nombre: String,
        propia: Bool = false
    ) -> some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [.purple, .blue, .pink],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 3
                    )
                    .frame(width: 68, height: 68)

                Circle()
                    .fill(Color(uiColor: .secondarySystemBackground))
                    .frame(width: 58, height: 58)

                Image(systemName: propia ? "plus" : "person.fill")
                    .font(.title2)
                    .foregroundStyle(.purple)
            }

            Text(nombre)
                .font(.caption)
                .lineLimit(1)
        }
        .frame(width: 75)
    }

    private var feedVacio: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 45))
                .foregroundStyle(.purple)

            Text("Todavía no hay publicaciones")
                .font(.headline)

            Text("Cuando tú y otras personas publiquen, aparecerán aquí.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 35)
        .padding(.top, 55)
    }
}

// MARK: - Tarjeta de publicación

struct PublicacionCard: View {
    let publicacion: Publicacion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            encabezado

            Text(publicacion.texto)
                .font(.body)
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let imagen = publicacion.imagenURL,
               !imagen.isEmpty,
               let url = URL(string: imagen) {

                AsyncImage(url: url) { resultado in
                    switch resultado {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity)
                            .frame(height: 320)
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
            }

            acciones
        }
        .background(Color(uiColor: .secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 12)
    }

    private var encabezado: some View {
        HStack(spacing: 11) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [.purple, .blue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 43, height: 43)
                .overlay {
                    Image(systemName: "person.fill")
                        .foregroundStyle(.white)
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(publicacion.autorNombre ?? "Usuario Chatty")
                    .font(.subheadline.bold())

                Text("@\(publicacion.autorUsuario ?? "usuario")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "ellipsis")
                .foregroundStyle(.secondary)
                .padding(.trailing, 5)
        }
        .padding(15)
    }

    private var acciones: some View {
        HStack(spacing: 22) {
            Label("Me gusta", systemImage: "heart")
            Label("Comentar", systemImage: "bubble.right")
            Label("Compartir", systemImage: "paperplane")

            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(15)
    }

    private var imagenNoDisponible: some View {
        ZStack {
            Color.gray.opacity(0.15)

            Image(systemName: "photo")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 250)
    }
}
