import SwiftUI

private struct Vista: Decodable, Identifiable {
    let id: String
    let username: String
    let viewed_at: String

    var hora: String {
        let lector = ISO8601DateFormatter()
        lector.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let fecha = lector.date(from: viewed_at) else { return "" }
        return fecha.formatted(date: .abbreviated, time: .shortened)
    }
}

private struct RespuestaVistas: Decodable {
    let views: [Vista]
}

private func peticion(_ ruta: String) -> URLRequest {
    var p = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(ruta))
    let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
    p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    return p
}

func registrarVista(_ id: String) async {
    var p = peticion("api/stories/\(id)/view")
    p.httpMethod = "POST"
    _ = try? await URLSession.shared.data(for: p)
}

struct VistasHistoria: View {
    let id: String
    @Environment(\.dismiss) private var cerrar
    @State private var vistas: [Vista] = []
    @State private var aviso = "Cargando..."

    var body: some View {
        NavigationStack {
            List {
                if !aviso.isEmpty { Text(aviso) }
                ForEach(vistas) { vista in
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.purple)
                        Text("@\(vista.username)")
                        Spacer()
                        Text(vista.hora)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Vistas: \(vistas.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Listo") { cerrar() } }
            .task { await cargar() }
        }
    }

    private func cargar() async {
        do {
            let (datos, _) = try await URLSession.shared.data(for: peticion("api/stories/\(id)/views"))
            vistas = try JSONDecoder().decode(RespuestaVistas.self, from: datos).views
            aviso = vistas.isEmpty ? "Nadie la ha visto todavía." : ""
        } catch {
            aviso = "No se pudieron cargar las vistas."
        }
    }
}
