import SwiftUI
import AVKit

struct Historia: Decodable, Identifiable {
    let id: String
    let media_url: String
    let username: String

    var url: URL? {
        URL(string: media_url, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
    }
}

private struct RespuestaHistorias: Decodable {
    let stories: [Historia]
}

struct HistoriasReales: View {
    let recargar: Bool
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
        .fullScreenCover(item: $abierta) { VisorHistoria(historia: $0) }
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
                Button("Cerrar") { cerrar() }
            }
            .padding()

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
    }
}
