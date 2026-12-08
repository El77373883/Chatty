import SwiftUI

private struct DatosPerfil: Decodable {
    let id: String
    let display_name: String
    let username: String
    let avatar_url: String?
    let cover_url: String?
    let bio: String?
    let posts_count: String
    let followers_count: String
    let following_count: String
    var is_following: Bool
    var is_requested: Bool
    let can_view_posts: Bool
}

private struct RespuestaPerfil: Decodable { let user: DatosPerfil }

private struct PostPerfil: Decodable, Identifiable {
    let id: String
    let caption: String?
    let media_url: String?
}

private struct RespuestaPosts: Decodable { let posts: [PostPerfil] }

private func direccion(_ ruta: String?) -> URL? {
    ruta.flatMap { URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL }
}

struct PerfilUsuario: View {
    let usuario: String
    var esPropio: Bool = false
    @State private var datos: DatosPerfil?
    @State private var posts: [PostPerfil] = []
    @State private var soloFotos = false
    @State private var aviso = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                portada

                AvatarAnimado(url: direccion(datos?.avatar_url))
                .frame(width: 150, height: 150)
                .background(Color(uiColor: .systemBackground))
                .clipShape(Circle())
                .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 5))
                .padding(.top, -95)

                if let datos {
                    contenido(datos)
                } else if aviso.isEmpty {
                    ProgressView()
                }
                if !aviso.isEmpty { Text(aviso).font(.caption) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task { await cargar() }
    }

    private var portada: some View {
        LinearGradient(colors: [.purple, .blue, .pink],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .frame(height: 170)
            .frame(maxWidth: .infinity)
            .overlay {
                if let url = direccion(datos?.cover_url) {
                    AsyncImage(url: url) { fase in
                        if let imagen = fase.image {
                            imagen.resizable().scaledToFill()
                        }
                    }
                }
            }
            .clipped()
    }

    @ViewBuilder private func contenido(_ d: DatosPerfil) -> some View {
        Text(d.display_name).font(.title.bold())
        Text("@\(d.username)").foregroundStyle(.secondary)
        Text("**\(d.followers_count)** seguidores · **\(d.following_count)** seguidos · **\(d.posts_count)** publicaciones")
            .font(.subheadline)
        if let bio = d.bio, !bio.isEmpty {
            Text(bio).multilineTextAlignment(.center)
        }

        if !esPropio {
            Button {
                Task { await seguir(d) }
            } label: {
                Label(d.is_following ? "Siguiendo" : d.is_requested ? "Solicitado" : "Seguir",
                      systemImage: d.is_following ? "person.fill.checkmark" : "person.badge.plus")
                    .bold()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
        }

        Picker("Ver", selection: $soloFotos) {
            Text("Todo").tag(false)
            Text("Fotos").tag(true)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)

        if !d.can_view_posts {
            Label("Esta cuenta es privada", systemImage: "lock.fill")
        } else {
            ForEach(posts.filter { !soloFotos || direccion($0.media_url) != nil }) { post in
                VStack(alignment: .leading, spacing: 8) {
                    Text(post.caption ?? "")
                    if let url = direccion(post.media_url) {
                        AsyncImage(url: url) { $0.resizable().scaledToFit() }
                            placeholder: { ProgressView() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(uiColor: .secondarySystemBackground))
            }
        }
    }

    private func peticion(_ ruta: String, _ metodo: String = "GET") -> URLRequest {
        var p = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(ruta))
        p.httpMethod = metodo
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return p
    }

    private func cargar() async {
        do {
            let (d, _) = try await URLSession.shared.data(for: peticion("api/users/\(usuario)"))
            datos = try JSONDecoder().decode(RespuestaPerfil.self, from: d).user
            let (p, _) = try await URLSession.shared.data(for: peticion("api/users/\(usuario)/posts"))
            posts = try JSONDecoder().decode(RespuestaPosts.self, from: p).posts
        } catch {
            aviso = "No se pudo cargar el perfil."
        }
    }

    private func seguir(_ d: DatosPerfil) async {
        let ruta = d.is_requested ? "follow-request" : "follow"
        let metodo = d.is_following || d.is_requested ? "DELETE" : "POST"
        do {
            let (_, r) = try await URLSession.shared.data(for: peticion("api/users/\(d.id)/\(ruta)", metodo))
            guard (r as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo completar."
                return
            }
            aviso = ""
            await cargar()
        } catch {
            aviso = "No se pudo completar."
        }
    }
}
