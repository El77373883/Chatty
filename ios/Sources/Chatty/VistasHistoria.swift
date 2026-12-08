import SwiftUI

private struct Vista: Decodable, Identifiable {
    let id: String
    let username: String
    let avatar_url: String?
    let viewed_at: String
    let reaction: String?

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
                    NavigationLink {
                        PerfilVisor(usuario: vista.username)
                    } label: {
                        HStack {
                            Avatar(ruta: vista.avatar_url, lado: 44)
                            VStack(alignment: .leading) {
                                Text("@\(vista.username)")
                                Text(vista.hora)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(vista.reaction ?? "").font(.title2)
                        }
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

private struct Avatar: View {
    let ruta: String?
    let lado: CGFloat

    var body: some View {
        AsyncImage(url: ruta.flatMap { URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL }) { imagen in
            imagen.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: "person.circle.fill")
                .resizable()
                .foregroundStyle(.purple)
        }
        .frame(width: lado, height: lado)
        .clipShape(Circle())
    }
}

private struct Perfil: Decodable {
    struct Datos: Decodable {
        let display_name: String
        let username: String
        let avatar_url: String?
        let bio: String?
        let posts_count: String
        let followers_count: String
        let following_count: String
    }
    let user: Datos
}

private struct PerfilVisor: View {
    let usuario: String
    @State private var datos: Perfil.Datos?
    @State private var aviso = "Cargando perfil..."

    var body: some View {
        VStack(spacing: 12) {
            if let datos {
                Avatar(ruta: datos.avatar_url, lado: 110)
                Text(datos.display_name).font(.title2.bold())
                Text("@\(datos.username)").foregroundStyle(.secondary)
                Text(datos.bio ?? "")
                HStack(spacing: 30) {
                    cifra(datos.posts_count, "Publicaciones")
                    cifra(datos.followers_count, "Seguidores")
                    cifra(datos.following_count, "Seguidos")
                }
            } else {
                Text(aviso)
            }
            Spacer()
        }
        .padding()
        .task {
            do {
                let (d, _) = try await URLSession.shared.data(for: peticion("api/users/\(usuario)"))
                datos = try JSONDecoder().decode(Perfil.self, from: d).user
            } catch {
                aviso = "No se pudo cargar el perfil."
            }
        }
    }

    private func cifra(_ numero: String, _ titulo: String) -> some View {
        VStack {
            Text(numero).bold()
            Text(titulo).font(.caption)
        }
    }
}

struct BarraReacciones: View {
    let id: String
    @State private var elegida = ""

    var body: some View {
        HStack(spacing: 6) {
            ForEach(["❤️", "😂", "😮", "😢", "🔥", "👍"], id: \.self) { emoji in
                Button {
                    Task { await reaccionar(emoji) }
                } label: {
                    Text(emoji)
                        .font(.title)
                        .scaleEffect(elegida == emoji ? 1.4 : 1)
                        .frame(width: 46, height: 46)
                }
            }
        }
        .padding(.horizontal, 8)
        .background(.black.opacity(0.45), in: Capsule())
        .animation(.spring(), value: elegida)
    }

    private func reaccionar(_ emoji: String) async {
        var p = peticion("api/stories/\(id)/reaction")
        p.httpMethod = "POST"
        p.setValue("application/json", forHTTPHeaderField: "Content-Type")
        p.httpBody = try? JSONSerialization.data(withJSONObject: ["reaction": emoji])
        let respuesta = try? await URLSession.shared.data(for: p)
        if (respuesta?.1 as? HTTPURLResponse)?.statusCode == 200 {
            elegida = emoji
        }
    }
}
