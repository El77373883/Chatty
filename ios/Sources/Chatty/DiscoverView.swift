import SwiftUI

private struct UsuarioHallado: Decodable, Identifiable {
    let id: String
    let username: String
    let display_name: String
    let avatar_url: String?
    let lives_in: String?
    let is_verified: Bool?
    let is_admin: Bool?
    let plaque: String?
}

private struct RespuestaBusqueda: Decodable {
    let users: [UsuarioHallado]
}

struct DiscoverView: View {
    @State private var texto = ""
    @State private var usuarios: [UsuarioHallado] = []
    @State private var aviso = ""

    var body: some View {
        NavigationStack {
            List {
                if !aviso.isEmpty { Text(aviso) }
                ForEach(usuarios) { u in
                    NavigationLink {
                        PerfilUsuario(usuario: u.username)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarAnimado(url: u.avatar_url.flatMap {
                                URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                            }, maxPixel: 150)
                            .frame(width: 52, height: 52)
                            .background(Color.gray.opacity(0.2))
                            .clipShape(Circle())

                            VStack(alignment: .leading) {
                                HStack(spacing: 5) {
                                    Text(u.display_name).bold()
                                    if u.is_verified == true { InsigniaVerificado(tamano: 15) }
                                    if u.is_admin == true { EtiquetaAdmin() }
                                }
                                Text("@\(u.username)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let v = u.lives_in, !v.isEmpty {
                                    Label(v, systemImage: "house.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listRowBackground(
                        Group {
                            if let p = u.plaque {
                                FondoPlaca(id: p).padding(.vertical, 2)
                            }
                        }
                    )
                }
            }
            .listStyle(.plain)
            .navigationTitle("Explorar")
            .searchable(text: $texto, prompt: "Buscar nombre o @usuario")
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .task(id: texto) { await buscar() }
        }
    }

    private func buscar() async {
        do {
            // Esperar a que se deje de escribir
            try await Task.sleep(nanoseconds: 300_000_000)
            var partes = URLComponents(
                url: AppConfig.apiBaseURL.appendingPathComponent("api/search"),
                resolvingAgainstBaseURL: false
            )
            partes?.queryItems = [URLQueryItem(name: "q", value: texto)]
            guard let url = partes?.url else { return }
            var p = URLRequest(url: url)
            let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
            p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (datos, _) = try await URLSession.shared.data(for: p)
            usuarios = try JSONDecoder().decode(RespuestaBusqueda.self, from: datos).users
            aviso = usuarios.isEmpty ? "No se encontraron usuarios." : ""
        } catch {
            if !Task.isCancelled {
                aviso = "No se pudo buscar. Revisa tu conexión o sesión."
            }
        }
    }
}
