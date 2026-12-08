import SwiftUI

private struct Conversacion: Decodable, Identifiable {
    let id: String
    let user_id: String
    let username: String
    let display_name: String
    let avatar_url: String?
    let last_message: String?
    let last_message_at: String?
}

private struct RespuestaConversaciones: Decodable { let conversations: [Conversacion] }

// Lista de todas tus conversaciones
struct BandejaMensajes: View {
    @State private var conversaciones: [Conversacion] = []
    @State private var cargando = true
    @State private var aviso = ""

    var body: some View {
        NavigationStack {
            Group {
                if cargando && conversaciones.isEmpty {
                    ProgressView().frame(maxHeight: .infinity)
                } else if conversaciones.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 54))
                            .foregroundStyle(.secondary)
                        Text(aviso.isEmpty ? "Aún no tienes mensajes" : aviso)
                            .font(.headline)
                        Text("Entra al perfil de alguien y toca Mensaje para empezar a chatear.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    List(conversaciones) { c in
                        NavigationLink {
                            ChatView(usuarioId: c.user_id, nombre: c.display_name)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarAnimado(url: c.avatar_url.flatMap {
                                    URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                                }, maxPixel: 150)
                                .frame(width: 54, height: 54)
                                .background(Color.gray.opacity(0.2))
                                .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(c.display_name).bold().lineLimit(1)
                                        Spacer()
                                        Text(hora(c.last_message_at))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(c.last_message ?? "Toca para escribir…")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Mensajes")
            .task { await cargar() }
            .refreshable { await cargar() }
        }
    }

    private func hora(_ iso: String?) -> String {
        guard let iso else { return "" }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let fecha = f.date(from: iso) ?? g.date(from: iso) else { return "" }
        let s = DateFormatter()
        s.locale = Locale(identifier: "es_MX")
        if Calendar.current.isDateInToday(fecha) {
            s.dateFormat = "h:mm a"
        } else if Calendar.current.isDateInYesterday(fecha) {
            return "Ayer"
        } else {
            s.dateFormat = "d MMM"
        }
        return s.string(from: fecha)
    }

    private func cargar() async {
        var url = AppConfig.apiBaseURL
        for parte in "api/messages/conversations".split(separator: "/") {
            url = url.appendingPathComponent(String(parte))
        }
        var p = URLRequest(url: url)
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (d, r) = try await URLSession.shared.data(for: p)
            guard (r as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudieron cargar los mensajes."
                cargando = false
                return
            }
            conversaciones = try JSONDecoder().decode(RespuestaConversaciones.self, from: d).conversations
            aviso = ""
        } catch {
            if !Task.isCancelled { aviso = "Sin conexión. Jala para reintentar." }
        }
        cargando = false
    }
}
