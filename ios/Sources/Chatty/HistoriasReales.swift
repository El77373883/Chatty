import SwiftUI
import AVKit
import Photos

struct Historia: Decodable, Identifiable {
    let id: String
    let media_url: String
    let username: String
    let user_id: String

    var url: URL? {
        URL(string: media_url, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
    }
}

private struct RespuestaHistorias: Decodable {
    let stories: [Historia]
}

struct HistoriasReales: View {
    let recargar: Bool
    @EnvironmentObject private var store: ChattyStore
    @State private var historias: [Historia] = []
    @State private var abierta: Historia?
    @State private var error = ""

    var body: some View {
        HStack(spacing: 16) {
            ForEach(historias) { historia in
                Button {
                    abierta = historia
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: "person.fill")
                            .font(.title2)
                            .foregroundStyle(.purple)
                            .frame(width: 68, height: 68)
                            .overlay(Circle().stroke(Color.purple, lineWidth: 3))
                        Text(historia.username)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .frame(width: 75)
                }
                .buttonStyle(.plain)
            }
            if !error.isEmpty {
                Text(error).font(.caption).foregroundStyle(.secondary)
            }
        }
        .task(id: recargar) { await cargar() }
        .fullScreenCover(item: $abierta) { historia in
            VisorHistoria(
                historia: historia,
                esMia: historia.user_id.lowercased() == store.usuario?.id.uuidString.lowercased(),
                alEliminar: { historias.removeAll { $0.id == historia.id } }
            )
        }
    }

    private func cargar() async {
        guard let token = UserDefaults.standard.string(forKey: "chatty_token") else { return }
        var peticion = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent("api/stories"))
        peticion.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (datos, _) = try await URLSession.shared.data(for: peticion)
            historias = try JSONDecoder().decode(RespuestaHistorias.self, from: datos).stories
            error = ""
        } catch {
            self.error = "No se cargaron las historias"
        }
    }
}

private struct VisorHistoria: View {
    let historia: Historia
    let esMia: Bool
    let alEliminar: () -> Void
    @State private var confirmar = false
    @State private var verPersonas = false
    @State private var aviso = ""
    @Environment(\.dismiss) private var cerrar
    @State private var reproductor: AVPlayer?

    private var esVideo: Bool {
        ["mp4", "mov"].contains(historia.url?.pathExtension.lowercased() ?? "")
    }

    var body: some View {
        VStack {
            HStack {
                Text("@\(historia.username)").bold()
                Spacer()
                Menu {
                    Button {
                        Task { await guardar() }
                    } label: {
                        Label("Guardar en Fotos", systemImage: "square.and.arrow.down")
                    }
                    if esMia {
                        Button {
                            Task { await cambiarPrivacidad("todos") }
                        } label: {
                            Label("Privacidad: todos", systemImage: "globe")
                        }
                        Button {
                            Task { await cambiarPrivacidad("amigos") }
                        } label: {
                            Label("Privacidad: mejores amigos", systemImage: "star")
                        }
                        Button {
                            verPersonas = true
                        } label: {
                            Label("Elegir amigos u ocultar", systemImage: "person.2")
                        }
                        Button {
                            Task { await cambiarPrivacidad("solo_yo") }
                        } label: {
                            Label("Privacidad: solo yo", systemImage: "lock")
                        }
                        Button(role: .destructive) {
                            confirmar = true
                        } label: {
                            Label("Eliminar historia", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis").font(.title2).frame(width: 44, height: 44)
                }
                Button("Cerrar") { cerrar() }
            }
            .padding()

            if !aviso.isEmpty {
                Text(aviso).font(.caption)
            }

            if esVideo {
                VideoPlayer(player: reproductor)
            } else {
                AsyncImage(url: historia.url) { imagen in
                    imagen.resizable().scaledToFit()
                } placeholder: {
                    ProgressView()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if esVideo, let url = historia.url {
                reproductor = AVPlayer(url: url)
                reproductor?.play()
            }
        }
        .onDisappear { reproductor?.pause() }
        .sheet(isPresented: $verPersonas) { PersonasHistoria() }
        .confirmationDialog("¿Eliminar esta historia?", isPresented: $confirmar, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                Task { await eliminar() }
            }
        }
    }

    private func cambiarPrivacidad(_ valor: String) async {
        guard let token = UserDefaults.standard.string(forKey: "chatty_token") else { return }
        var peticion = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent("api/stories/\(historia.id)"))
        peticion.httpMethod = "PATCH"
        peticion.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            peticion.httpBody = try JSONSerialization.data(withJSONObject: ["audience": valor])
            let (_, respuesta) = try await URLSession.shared.data(for: peticion)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo cambiar la privacidad"
                return
            }
            aviso = "Privacidad guardada"
        } catch {
            aviso = "No se pudo cambiar la privacidad"
        }
    }

    private func eliminar() async {
        guard let token = UserDefaults.standard.string(forKey: "chatty_token") else { return }
        var peticion = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent("api/stories/\(historia.id)"))
        peticion.httpMethod = "DELETE"
        peticion.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (_, respuesta) = try await URLSession.shared.data(for: peticion)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo eliminar"
                return
            }
            alEliminar()
            cerrar()
        } catch {
            aviso = "No se pudo eliminar"
        }
    }

    private func guardar() async {
        guard let url = historia.url else { return }
        aviso = "Guardando..."
        do {
            let (temporal, respuesta) = try await URLSession.shared.download(from: url)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo descargar"
                return
            }
            let destino = FileManager.default.temporaryDirectory
                .appendingPathComponent(url.lastPathComponent)
            try? FileManager.default.removeItem(at: destino)
            try FileManager.default.moveItem(at: temporal, to: destino)
            let tipo: PHAssetResourceType = esVideo ? .video : .photo
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: tipo, fileURL: destino, options: nil)
            }
            aviso = "Guardado en Fotos"
        } catch {
            aviso = "No se pudo guardar. Revisa el permiso de Fotos."
        }
    }
}

struct AnimacionSubida: View {
    let mensaje: String

    var body: some View {
        HStack(spacing: 10) {
            if mensaje.hasPrefix("Subiendo") {
                TimelineView(.animation) { contexto in
                    Circle()
                        .trim(from: 0, to: 0.75)
                        .stroke(
                            AngularGradient(colors: [.purple, .pink, .blue], center: .center),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .rotationEffect(.degrees(contexto.date.timeIntervalSinceReferenceDate * 360))
                }
                .frame(width: 26, height: 26)
            } else if mensaje == "Historia publicada" {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .transition(.scale)
            }
            Text(mensaje)
        }
        .animation(.spring(), value: mensaje)
    }
}
