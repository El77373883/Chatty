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

    // Una sola entrada (un círculo) por usuario
    private var porUsuario: [Historia] {
        var vistos = Set<String>()
        return historias.filter { vistos.insert($0.user_id).inserted }
    }

    var body: some View {
        HStack(spacing: 16) {
            ForEach(porUsuario) { historia in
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
        .fullScreenCover(item: $abierta) { primera in
            VisorGrupo(
                historias: historias.filter { $0.user_id == primera.user_id }.reversed(),
                esMia: primera.user_id.lowercased() == store.usuario?.id.uuidString.lowercased(),
                alEliminar: { id in historias.removeAll { $0.id == id } }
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

private struct VisorGrupo: View {
    let historias: [Historia]
    let esMia: Bool
    let alEliminar: (String) -> Void
    @State private var indice = 0
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        if historias.indices.contains(indice) {
            let actual = historias[indice]
            VisorHistoria(
                historia: actual,
                esMia: esMia,
                alEliminar: { alEliminar(actual.id) },
                indice: indice,
                total: historias.count,
                mover: { paso in
                    let nuevo = indice + paso
                    if nuevo >= historias.count {
                        cerrar()
                    } else if nuevo >= 0 {
                        indice = nuevo
                    }
                }
            )
            .id(actual.id)
        }
    }
}

// Video a pantalla completa, sin controles
private struct VideoCompleto: UIViewRepresentable {
    let reproductor: AVPlayer?

    final class Vista: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
    }

    func makeUIView(context: Context) -> Vista { Vista() }

    func updateUIView(_ vista: Vista, context: Context) {
        let capa = vista.layer as? AVPlayerLayer
        capa?.videoGravity = .resizeAspectFill
        capa?.player = reproductor
    }
}

private struct VisorHistoria: View {
    let historia: Historia
    let esMia: Bool
    let alEliminar: () -> Void
    let indice: Int
    let total: Int
    let mover: (Int) -> Void
    @State private var confirmar = false
    @State private var verPersonas = false
    @State private var verVistas = false
    @State private var aviso = ""
    @Environment(\.dismiss) private var cerrar
    @State private var reproductor: AVPlayer?

    private var esVideo: Bool {
        ["mp4", "mov"].contains(historia.url?.pathExtension.lowercased() ?? "")
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                Group {
                    if esVideo {
                        VideoCompleto(reproductor: reproductor)
                    } else {
                        AsyncImage(url: historia.url) { imagen in
                            imagen.resizable().scaledToFill()
                        } placeholder: {
                            ProgressView().tint(.white)
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
            .ignoresSafeArea()

            if esVideo && reproductor == nil && aviso.isEmpty {
                ProgressView()
                    .tint(.white)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Tocar izquierda: anterior. Tocar derecha: siguiente
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { mover(-1) }
                Color.clear.contentShape(Rectangle()).onTapGesture { mover(1) }
            }

            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(0..<total, id: \.self) { i in
                        Capsule()
                            .fill(Color.white.opacity(i <= indice ? 1 : 0.35))
                            .frame(height: 3)
                    }
                }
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
                                verPersonas = true
                            } label: {
                                Label("Editar privacidad", systemImage: "lock")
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
                    Button { cerrar() } label: {
                        Image(systemName: "xmark").font(.title2).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Cerrar")
                }
                if !aviso.isEmpty {
                    Text(aviso).font(.caption)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 3)
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
        .overlay(alignment: .bottomLeading) {
            if esMia {
                Button { verVistas = true } label: {
                    Image(systemName: "eye.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 44)
                        .background(.black.opacity(0.45), in: Capsule())
                }
                .padding()
                .accessibilityLabel("Quién vio mi historia")
            } else {
                BarraReacciones(id: historia.id).padding()
            }
        }
        .sheet(isPresented: $verVistas) { VistasHistoria(id: historia.id) }
        .task { if !esMia { await registrarVista(historia.id) } }
        .task { await cargarVideo() }
        .onDisappear { reproductor?.pause() }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { n in
            if let item = n.object as? AVPlayerItem, item === reproductor?.currentItem,
               !verPersonas, !verVistas, !confirmar {
                mover(1)
            }
        }
        .sheet(isPresented: $verPersonas) { PrivacidadHistoria(id: historia.id) }
        .confirmationDialog("¿Eliminar esta historia?", isPresented: $confirmar, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                Task { await eliminar() }
            }
        }
    }

    // Descarga el video completo y lo reproduce desde el iPhone
    private func cargarVideo() async {
        guard esVideo, reproductor == nil, let url = historia.url else { return }
        // Si ya se descargó antes, se reproduce al instante
        let guardado = FileManager.default.temporaryDirectory
            .appendingPathComponent("ver-" + url.lastPathComponent)
        if FileManager.default.fileExists(atPath: guardado.path) {
            reproductor = AVPlayer(url: guardado)
            reproductor?.play()
            return
        }
        do {
            let (temporal, respuesta) = try await URLSession.shared.download(from: url)
            let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
            guard codigo == 200 else {
                aviso = "El servidor respondió \(codigo) al pedir el video"
                return
            }
            let local = FileManager.default.temporaryDirectory
                .appendingPathComponent("ver-" + url.lastPathComponent)
            try? FileManager.default.removeItem(at: local)
            try FileManager.default.moveItem(at: temporal, to: local)
            guard try await AVURLAsset(url: local).load(.isPlayable) else {
                aviso = "El iPhone no puede reproducir este archivo"
                return
            }
            try Task.checkCancellation()
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            reproductor = AVPlayer(url: local)
            reproductor?.play()
        } catch {
            if !Task.isCancelled {
                aviso = "Error de video: \(error.localizedDescription)"
            }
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
