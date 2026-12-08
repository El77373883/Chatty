import SwiftUI

private struct ListaPrivacidad: Decodable {
    struct Item: Decodable {
        let id: String
        let audience: String?
    }
    let stories: [Item]
}

struct PrivacidadHistoria: View {
    let id: String
    @Environment(\.dismiss) private var cerrar
    @State private var actual = ""
    @State private var aviso = ""
    @State private var verPersonas = false

    var body: some View {
        NavigationStack {
            List {
                Section("¿Quién puede ver tu historia?") {
                    opcion("todos", "Público", "Si tu cuenta es privada, solo tus seguidores", "globe")
                    opcion("amigos", "Mejores amigos", "Solo tu lista de mejores amigos", "star.circle")
                    opcion("solo_yo", "Solo yo", "Nadie más la ve", "lock")
                }
                Section {
                    Button("Elegir mejores amigos u ocultar a alguien") { verPersonas = true }
                }
                if !aviso.isEmpty { Text(aviso) }
            }
            .navigationTitle("Privacidad de la historia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Listo") { cerrar() } }
            .sheet(isPresented: $verPersonas) { PersonasHistoria() }
            .task { await cargar() }
        }
    }

    private func opcion(_ valor: String, _ titulo: String, _ detalle: String, _ icono: String) -> some View {
        Button {
            Task { await guardar(valor) }
        } label: {
            HStack {
                Image(systemName: icono).frame(width: 30)
                VStack(alignment: .leading) {
                    Text(titulo)
                    Text(detalle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: actual == valor ? "largecircle.fill.circle" : "circle")
            }
        }
        .foregroundStyle(.primary)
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
            let (datos, _) = try await URLSession.shared.data(for: peticion("api/stories"))
            let lista = try JSONDecoder().decode(ListaPrivacidad.self, from: datos)
            actual = lista.stories.first { $0.id == id }?.audience ?? ""
        } catch {
            aviso = "No se pudo cargar la privacidad."
        }
    }

    private func guardar(_ valor: String) async {
        var p = peticion("api/stories/\(id)")
        p.httpMethod = "PATCH"
        do {
            p.httpBody = try JSONSerialization.data(withJSONObject: ["audience": valor])
            let (_, respuesta) = try await URLSession.shared.data(for: p)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo guardar."
                return
            }
            actual = valor
            aviso = ""
        } catch {
            aviso = "No se pudo guardar."
        }
    }
}
