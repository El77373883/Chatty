import SwiftUI

private struct Persona: Codable, Identifiable {
    let id: String
    let username: String
    var hidden: Bool
    var close_friend: Bool
}

private struct RespuestaPersonas: Decodable {
    let people: [Persona]
}

struct PersonasHistoria: View {
    @Environment(\.dismiss) private var cerrar
    @State private var personas: [Persona] = []
    @State private var aviso = "Cargando..."

    var body: some View {
        NavigationStack {
            List {
                if !aviso.isEmpty { Text(aviso) }
                ForEach(personas) { persona in
                    Section("@\(persona.username)") {
                        Toggle("Mejor amigo", isOn: Binding(
                            get: { persona.close_friend },
                            set: { valor in
                                var nueva = persona
                                nueva.close_friend = valor
                                Task { await guardar(nueva) }
                            }
                        ))
                        Toggle("Ocultarle mis historias", isOn: Binding(
                            get: { persona.hidden },
                            set: { valor in
                                var nueva = persona
                                nueva.hidden = valor
                                Task { await guardar(nueva) }
                            }
                        ))
                    }
                }
            }
            .navigationTitle("Mis seguidores")
            .toolbar { Button("Listo") { cerrar() } }
            .task { await cargar() }
        }
    }

    private func peticion(_ ruta: String) -> URLRequest {
        var p = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(ruta))
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        p.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return p
    }

    private func cargar() async {
        do {
            let (datos, _) = try await URLSession.shared.data(for: peticion("api/stories/personas"))
            personas = try JSONDecoder().decode(RespuestaPersonas.self, from: datos).people
            aviso = personas.isEmpty ? "Todavía no tienes seguidores." : ""
        } catch {
            aviso = "No se pudo cargar la lista."
        }
    }

    private func guardar(_ persona: Persona) async {
        var p = peticion("api/stories/personas/\(persona.id)")
        p.httpMethod = "PUT"
        do {
            p.httpBody = try JSONEncoder().encode(persona)
            let (_, respuesta) = try await URLSession.shared.data(for: p)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo guardar."
                return
            }
            if let i = personas.firstIndex(where: { $0.id == persona.id }) {
                personas[i] = persona
            }
            aviso = ""
        } catch {
            aviso = "No se pudo guardar."
        }
    }
}
