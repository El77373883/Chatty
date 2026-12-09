import SwiftUI

private struct MensajeChat: Decodable, Identifiable {
    let id: String
    let content: String
    let created_at: String
    let sender_id: String
}

private struct RespuestaMensajes: Decodable { let messages: [MensajeChat] }
private struct RespuestaConversacion: Decodable { let conversation_id: String }

private struct InsigniasPerfil: Decodable {
    struct Datos: Decodable {
        let is_verified: Bool?
        let is_admin: Bool?
    }
    let user: Datos
}

// Chat privado con otra persona
struct ChatView: View {
    @EnvironmentObject var store: ChattyStore
    let usuarioId: String
    let nombre: String
    var username: String = ""
    var avatar: String? = nil
    var verificado: Bool = false
    var admin: Bool = false

    @State private var conversacion: String?
    @State private var mensajes: [MensajeChat] = []
    @State private var texto = ""
    @State private var aviso = ""
    @State private var enviando = false
    @State private var esVerificado = false
    @State private var esAdmin = false

    private var yo: String { store.usuario?.id.uuidString.lowercased() ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        if mensajes.isEmpty && aviso.isEmpty && conversacion != nil {
                            Text("Escribe el primer mensaje a \(nombre) 👋")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                        }
                        ForEach(mensajes) { m in
                            burbuja(m)
                                .id(m.id)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: mensajes.count) { _ in
                    if let ultimo = mensajes.last {
                        withAnimation { proxy.scrollTo(ultimo.id, anchor: .bottom) }
                    }
                }
            }

            if !aviso.isEmpty {
                Text(aviso).font(.caption).foregroundStyle(.red).padding(.horizontal)
            }

            HStack(spacing: 10) {
                TextField("Mensaje", text: $texto, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))

                Button { Task { await enviar() } } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(texto.trimmingCharacters(in: .whitespaces).isEmpty
                                         ? Color.gray.opacity(0.5) : Color.purple)
                }
                .disabled(texto.trimmingCharacters(in: .whitespaces).isEmpty || enviando || conversacion == nil)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavigationLink {
                    PerfilUsuario(usuario: username)
                } label: {
                    HStack(spacing: 8) {
                        AvatarAnimado(url: avatar.flatMap {
                            URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                        }, maxPixel: 100)
                        .frame(width: 34, height: 34)
                        .background(Color.gray.opacity(0.2))
                        .clipShape(Circle())

                        Text(nombre).font(.headline).lineLimit(1)
                        if verificado || esVerificado { InsigniaVerificado(tamano: 15) }
                        if admin || esAdmin { EtiquetaAdmin() }
                    }
                }
                .buttonStyle(.plain)
                .disabled(username.isEmpty)
            }
        }
        .task { await abrir() }
        .task { await cargarInsignias() }
        .task(id: conversacion) {
            // Revisa mensajes nuevos cada 3 segundos mientras la pantalla está abierta
            while !Task.isCancelled, conversacion != nil {
                await cargarMensajes()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    @ViewBuilder private func burbuja(_ m: MensajeChat) -> some View {
        let mio = m.sender_id.lowercased() == yo
        HStack {
            if mio { Spacer(minLength: 50) }
            VStack(alignment: mio ? .trailing : .leading, spacing: 2) {
                Text(m.content)
                    .foregroundStyle(mio ? .white : .primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        mio
                        ? AnyShapeStyle(LinearGradient(colors: [.blue, .purple],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color(uiColor: .secondarySystemBackground)),
                        in: RoundedRectangle(cornerRadius: 18)
                    )
                Text(hora(m.created_at))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            if !mio { Spacer(minLength: 50) }
        }
    }

    private func hora(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let fecha = f.date(from: iso) ?? g.date(from: iso) else { return "" }
        let s = DateFormatter()
        s.dateFormat = "h:mm a"
        return s.string(from: fecha)
    }

    private func peticion(_ ruta: String, _ metodo: String = "GET", cuerpo: [String: String]? = nil) -> URLRequest {
        var url = AppConfig.apiBaseURL
        for parte in ruta.split(separator: "/") { url = url.appendingPathComponent(String(parte)) }
        var p = URLRequest(url: url)
        p.httpMethod = metodo
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let cuerpo {
            p.setValue("application/json", forHTTPHeaderField: "Content-Type")
            p.httpBody = try? JSONSerialization.data(withJSONObject: cuerpo)
        }
        return p
    }

    // Pide la palomita y la etiqueta directo al perfil, así salen siempre
    private func cargarInsignias() async {
        guard !username.isEmpty else { return }
        do {
            let (d, r) = try await URLSession.shared.data(for: peticion("api/users/\(username)"))
            guard (r as? HTTPURLResponse)?.statusCode == 200 else { return }
            let datos = try JSONDecoder().decode(InsigniasPerfil.self, from: d).user
            esVerificado = datos.is_verified == true
            esAdmin = datos.is_admin == true
        } catch {}
    }

    private func abrir() async {
        do {
            let (d, r) = try await URLSession.shared.data(
                for: peticion("api/messages/conversations", "POST", cuerpo: ["user_id": usuarioId]))
            let codigo = (r as? HTTPURLResponse)?.statusCode ?? 0
            guard codigo == 200 || codigo == 201 else {
                aviso = "No se pudo abrir el chat (error \(codigo))."
                return
            }
            conversacion = try JSONDecoder().decode(RespuestaConversacion.self, from: d).conversation_id
        } catch {
            aviso = "No se pudo abrir el chat. Revisa tu conexión."
        }
    }

    private func cargarMensajes() async {
        guard let conversacion else { return }
        do {
            let (d, r) = try await URLSession.shared.data(for: peticion("api/messages/conversations/\(conversacion)"))
            guard (r as? HTTPURLResponse)?.statusCode == 200 else { return }
            let nuevos = try JSONDecoder().decode(RespuestaMensajes.self, from: d).messages
            if nuevos.map(\.id) != mensajes.map(\.id) { mensajes = nuevos }
        } catch {}
    }

    private func enviar() async {
        let contenido = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let conversacion, !contenido.isEmpty else { return }
        enviando = true
        defer { enviando = false }
        do {
            let (_, r) = try await URLSession.shared.data(
                for: peticion("api/messages/conversations/\(conversacion)", "POST", cuerpo: ["content": contenido]))
            guard (r as? HTTPURLResponse)?.statusCode == 201 else {
                aviso = "No se pudo enviar el mensaje."
                return
            }
            aviso = ""
            texto = ""
            await cargarMensajes()
        } catch {
            aviso = "No se pudo enviar. Revisa tu conexión."
        }
    }
}
