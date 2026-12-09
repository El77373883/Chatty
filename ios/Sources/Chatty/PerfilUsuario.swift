import SwiftUI

private struct DatosPerfil: Decodable {
    let id: String
    let display_name: String
    let username: String
    let avatar_url: String?
    let cover_url: String?
    let bio: String?
    let created_at: String?
    let is_verified: Bool?
    let is_admin: Bool?
    let plaque: String?
    let online: Bool?
    let presence_status: String?
    let status_text: String?
    let last_seen_at: String?
    let lives_in: String?
    let hometown: String?
    let moved_from: String?
    let relationship: String?
    let studies: String?
    let works_at: String?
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
        .refreshable { await cargar() }
    }

    private var portada: some View {
        PortadaView(url: direccion(datos?.cover_url))
    }

    @ViewBuilder private func contenido(_ d: DatosPerfil) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Text(d.display_name).font(.title.bold())
                if d.is_verified == true { InsigniaVerificado(tamano: 22) }
            }
            if d.is_admin == true { EtiquetaAdmin() }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background {
            if let p = d.plaque { FondoPlaca(id: p) }
        }
        .padding(.horizontal)
        Text("@\(d.username)").foregroundStyle(.secondary)
        let presencia = Presencia(online: d.online, estado: d.presence_status,
                                  texto: d.status_text, ultimaVez: d.last_seen_at)
        HStack(spacing: 6) {
            Circle().fill(presencia.color).frame(width: 9, height: 9)
            Text(presencia.etiqueta).font(.footnote).foregroundStyle(.secondary)
        }
        Text("**\(d.followers_count)** seguidores · **\(d.following_count)** seguidos · **\(d.posts_count)** publicaciones")
            .font(.subheadline)
        if let bio = d.bio, !bio.isEmpty {
            Text(bio).multilineTextAlignment(.center)
        }

        detalles(d)

        if !esPropio {
            HStack(spacing: 10) {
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

                NavigationLink {
                    ChatView(usuarioId: d.id, nombre: d.display_name,
                             username: d.username, avatar: d.avatar_url,
                             verificado: d.is_verified == true, admin: d.is_admin == true)
                } label: {
                    Label("Mensaje", systemImage: "bubble.left.fill")
                        .bold()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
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

    private func desde(_ iso: String?) -> String? {
        guard let iso else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let fecha = f.date(from: iso) ?? g.date(from: iso) else { return nil }
        let s = DateFormatter()
        s.locale = Locale(identifier: "es_MX")
        s.dateFormat = "MMMM 'de' yyyy"
        return s.string(from: fecha)
    }

    @ViewBuilder private func detalles(_ d: DatosPerfil) -> some View {
        let crudas: [(String, String?)] = [
            ("house.fill", d.lives_in.flatMap { $0.isEmpty ? nil : "Vive en \($0)" }),
            ("mappin.and.ellipse", d.hometown.flatMap { $0.isEmpty ? nil : "De \($0)" }),
            ("shippingbox.fill", d.moved_from.flatMap { $0.isEmpty ? nil : "Se mudó de \($0)" }),
            ("heart.fill", d.relationship.flatMap { $0.isEmpty ? nil : $0 }),
            ("graduationcap.fill", d.studies.flatMap { $0.isEmpty ? nil : "Estudia \($0)" }),
            ("briefcase.fill", d.works_at.flatMap { $0.isEmpty ? nil : "Trabaja en \($0)" }),
            ("calendar", desde(d.created_at).map { "Se unió a Chatty en \($0)" })
        ]
        let filas: [(String, String)] = crudas.compactMap { fila in
            fila.1.map { (fila.0, $0) }
        }

        if !filas.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(filas.enumerated()), id: \.offset) { _, fila in
                    Label {
                        Text(fila.1)
                    } icon: {
                        Image(systemName: fila.0)
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                    }
                    .font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)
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
