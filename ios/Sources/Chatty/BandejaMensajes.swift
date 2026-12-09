import SwiftUI
import CryptoKit

// Contraseñas de chats: se guardan en este iPhone (solo el código cifrado, nunca la contraseña)
enum Candados {
    private static let llave = "chatty_candados"

    private static func todos() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: llave) as? [String: String] ?? [:]
    }

    private static func cifrar(_ clave: String, _ pin: String) -> String {
        let datos = Data((pin + "|chatty|" + clave).utf8)
        return SHA256.hash(data: datos).map { String(format: "%02x", $0) }.joined()
    }

    static func tiene(_ clave: String) -> Bool { todos()[clave] != nil }

    static func poner(_ clave: String, pin: String) {
        var d = todos()
        d[clave] = cifrar(clave, pin)
        UserDefaults.standard.set(d, forKey: llave)
    }

    static func quitar(_ clave: String) {
        var d = todos()
        d.removeValue(forKey: clave)
        UserDefaults.standard.set(d, forKey: llave)
    }

    static func verificar(_ clave: String, pin: String) -> Bool {
        todos()[clave] == cifrar(clave, pin)
    }
}

private struct Conversacion: Decodable, Identifiable {
    let id: String
    let user_id: String
    let username: String
    let display_name: String
    let avatar_url: String?
    let last_message: String?
    let last_message_at: String?
    let is_verified: Bool?
    let is_admin: Bool?
    let plaque: String?
    let online: Bool?
    let presence_status: String?
    let status_text: String?
    let last_seen_at: String?
}

private struct RespuestaConversaciones: Decodable { let conversations: [Conversacion] }

private enum Lista: String {
    case normal, archivados, ocultos

    var titulo: String {
        switch self {
        case .normal: return "Mensajes"
        case .archivados: return "Archivados"
        case .ocultos: return "Chats ocultos"
        }
    }
}

// Lista de todas tus conversaciones
struct BandejaMensajes: View {
    @State private var conversaciones: [Conversacion] = []
    @State private var lista: Lista = .normal
    @State private var cargando = true
    @State private var aviso = ""

    @State private var abierto: Conversacion?
    @State private var irAlChat = false

    @State private var mostrarPin = false
    @State private var tituloPin = ""
    @State private var mensajePin = ""
    @State private var pin = ""
    @State private var alAceptarPin: (String) -> Void = { _ in }

    @State private var porEliminar: Conversacion?

    var body: some View {
        NavigationStack {
            Group {
                if cargando && conversaciones.isEmpty {
                    ProgressView().frame(maxHeight: .infinity)
                } else {
                    List {
                        if lista == .normal {
                            Section {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HistoriasReales(recargar: true)
                                        .padding(.vertical, 6)
                                }
                            } header: {
                                Text("Historias").font(.headline).textCase(nil)
                            }
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        }

                        if conversaciones.isEmpty {
                            vacio.listRowSeparator(.hidden)
                        }

                        ForEach(conversaciones) { c in
                            fila(c)
                                .listRowBackground(
                                    Group {
                                        if let p = c.plaque {
                                            FondoPlaca(id: p).padding(.vertical, 2)
                                        }
                                    }
                                )
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) { porEliminar = c } label: {
                                        Label("Eliminar", systemImage: "trash")
                                    }
                                    if lista == .ocultos {
                                        Button { cambiar(c, hidden: false) } label: {
                                            Label("Mostrar", systemImage: "eye")
                                        }.tint(.green)
                                    } else {
                                        Button { cambiar(c, hidden: true) } label: {
                                            Label("Ocultar", systemImage: "eye.slash")
                                        }.tint(.gray)
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    if lista != .ocultos {
                                        Button { cambiar(c, archived: lista != .archivados) } label: {
                                            Label(lista == .archivados ? "Desarchivar" : "Archivar",
                                                  systemImage: "archivebox")
                                        }.tint(.orange)
                                    }
                                }
                                .contextMenu { menu(c) }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(lista.titulo)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { cambiarLista(.normal) } label: {
                            Label("Mensajes", systemImage: "bubble.left.and.bubble.right")
                        }
                        Button { cambiarLista(.archivados) } label: {
                            Label("Archivados", systemImage: "archivebox")
                        }
                        Button { abrirOcultos() } label: {
                            Label("Chats ocultos", systemImage: "eye.slash")
                        }
                    } label: {
                        Image(systemName: lista == .normal ? "ellipsis.circle" : "ellipsis.circle.fill")
                    }
                }
            }
            .navigationDestination(isPresented: $irAlChat) {
                if let c = abierto {
                    ChatView(usuarioId: c.user_id, nombre: c.display_name,
                             username: c.username, avatar: c.avatar_url,
                             verificado: c.is_verified == true, admin: c.is_admin == true)
                }
            }
            .task(id: lista) { await cargar() }
            .refreshable { await cargar() }
            .alert(tituloPin, isPresented: $mostrarPin) {
                SecureField("Contraseña", text: $pin)
                Button("Aceptar") {
                    let valor = pin
                    pin = ""
                    alAceptarPin(valor)
                }
                Button("Cancelar", role: .cancel) { pin = "" }
            } message: {
                Text(mensajePin)
            }
            .confirmationDialog("¿Eliminar este chat?",
                                isPresented: Binding(get: { porEliminar != nil },
                                                     set: { if !$0 { porEliminar = nil } }),
                                titleVisibility: .visible) {
                Button("Eliminar chat", role: .destructive) {
                    if let c = porEliminar { eliminar(c) }
                    porEliminar = nil
                }
                Button("Cancelar", role: .cancel) { porEliminar = nil }
            } message: {
                Text("Se borra de tu lista. La otra persona conserva sus mensajes.")
            }
        }
    }

    // MARK: - Vistas

    private var vacio: some View {
        VStack(spacing: 10) {
            Image(systemName: lista == .normal ? "bubble.left.and.bubble.right" : "tray")
                .font(.system(size: 46))
                .foregroundStyle(.secondary)
            Text(aviso.isEmpty ? textoVacio : aviso).font(.headline)
            if lista == .normal && aviso.isEmpty {
                Text("Entra al perfil de alguien y toca Mensaje para empezar a chatear.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    private var textoVacio: String {
        switch lista {
        case .normal: return "Aún no tienes mensajes"
        case .archivados: return "No tienes chats archivados"
        case .ocultos: return "No tienes chats ocultos"
        }
    }

    private func fila(_ c: Conversacion) -> some View {
        let bloqueado = Candados.tiene(c.id)
        return Button { tocar(c) } label: {
            HStack(spacing: 12) {
                AvatarAnimado(url: c.avatar_url.flatMap {
                    URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                }, maxPixel: 150)
                .frame(width: 54, height: 54)
                .background(Color.gray.opacity(0.2))
                .clipShape(Circle())
                .overlay(alignment: .bottomTrailing) {
                    let p = Presencia(online: c.online, estado: c.presence_status,
                                      texto: c.status_text, ultimaVez: c.last_seen_at)
                    if p.online {
                        Circle().fill(p.color)
                            .frame(width: 15, height: 15)
                            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2.5))
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(c.display_name).bold().lineLimit(1)
                        if c.is_verified == true { InsigniaVerificado(tamano: 14) }
                        if c.is_admin == true { EtiquetaAdmin() }
                        Spacer()
                        Text(hora(c.last_message_at))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 4) {
                        if bloqueado { Image(systemName: "lock.fill").font(.caption) }
                        Text(bloqueado ? "Chat protegido con contraseña" : (c.last_message ?? "Toca para escribir…"))
                            .lineLimit(1)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func menu(_ c: Conversacion) -> some View {
        if lista != .ocultos {
            Button { cambiar(c, archived: lista != .archivados) } label: {
                Label(lista == .archivados ? "Desarchivar" : "Archivar", systemImage: "archivebox")
            }
        }
        Button { cambiar(c, hidden: lista != .ocultos) } label: {
            Label(lista == .ocultos ? "Mostrar chat" : "Ocultar chat",
                  systemImage: lista == .ocultos ? "eye" : "eye.slash")
        }
        if Candados.tiene(c.id) {
            Button { quitarContrasena(c) } label: {
                Label("Quitar contraseña", systemImage: "lock.open")
            }
        } else {
            Button { ponerContrasena(c) } label: {
                Label("Poner contraseña", systemImage: "lock")
            }
        }
        Button(role: .destructive) { porEliminar = c } label: {
            Label("Eliminar chat", systemImage: "trash")
        }
    }

    // MARK: - Acciones

    private func pedir(_ titulo: String, _ mensaje: String, _ accion: @escaping (String) -> Void) {
        tituloPin = titulo
        mensajePin = mensaje
        pin = ""
        alAceptarPin = accion
        mostrarPin = true
    }

    private func tocar(_ c: Conversacion) {
        if Candados.tiene(c.id) {
            pedir("Chat protegido", "Escribe la contraseña de este chat.") { valor in
                if Candados.verificar(c.id, pin: valor) {
                    abierto = c
                    irAlChat = true
                } else {
                    aviso = "Contraseña incorrecta."
                    Task {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        aviso = ""
                    }
                }
            }
        } else {
            abierto = c
            irAlChat = true
        }
    }

    private func ponerContrasena(_ c: Conversacion) {
        pedir("Poner contraseña", "Mínimo 4 caracteres. Si la olvidas no se puede recuperar.") { valor in
            guard valor.count >= 4 else {
                aviso = "La contraseña debe tener al menos 4 caracteres."
                return
            }
            Candados.poner(c.id, pin: valor)
            aviso = ""
            conversaciones = conversaciones
        }
    }

    private func quitarContrasena(_ c: Conversacion) {
        pedir("Quitar contraseña", "Escribe la contraseña actual.") { valor in
            if Candados.verificar(c.id, pin: valor) {
                Candados.quitar(c.id)
                conversaciones = conversaciones
            } else {
                aviso = "Contraseña incorrecta."
            }
        }
    }

    private func cambiarLista(_ nueva: Lista) {
        lista = nueva
    }

    // Los chats ocultos están protegidos con una contraseña propia
    private func abrirOcultos() {
        if Candados.tiene("ocultos") {
            pedir("Chats ocultos", "Escribe tu contraseña de chats ocultos.") { valor in
                if Candados.verificar("ocultos", pin: valor) {
                    lista = .ocultos
                } else {
                    aviso = "Contraseña incorrecta."
                }
            }
        } else {
            pedir("Crea tu contraseña", "Protege tus chats ocultos (mínimo 4 caracteres).") { valor in
                guard valor.count >= 4 else {
                    aviso = "La contraseña debe tener al menos 4 caracteres."
                    return
                }
                Candados.poner("ocultos", pin: valor)
                lista = .ocultos
            }
        }
    }

    private func cambiar(_ c: Conversacion, archived: Bool? = nil, hidden: Bool? = nil) {
        Task {
            var cuerpo: [String: Bool] = [:]
            if let archived { cuerpo["archived"] = archived }
            if let hidden { cuerpo["hidden"] = hidden }
            var p = peticion("api/messages/conversations/\(c.id)/settings", "PATCH")
            p.setValue("application/json", forHTTPHeaderField: "Content-Type")
            p.httpBody = try? JSONSerialization.data(withJSONObject: cuerpo)
            if let (_, r) = try? await URLSession.shared.data(for: p),
               (r as? HTTPURLResponse)?.statusCode == 200 {
                withAnimation { conversaciones.removeAll { $0.id == c.id } }
            } else {
                aviso = "No se pudo completar."
            }
        }
    }

    private func eliminar(_ c: Conversacion) {
        Task {
            let p = peticion("api/messages/conversations/\(c.id)", "DELETE")
            if let (_, r) = try? await URLSession.shared.data(for: p),
               (r as? HTTPURLResponse)?.statusCode == 200 {
                Candados.quitar(c.id)
                withAnimation { conversaciones.removeAll { $0.id == c.id } }
            } else {
                aviso = "No se pudo eliminar el chat."
            }
        }
    }

    // MARK: - Red

    private func peticion(_ ruta: String, _ metodo: String = "GET") -> URLRequest {
        var url = AppConfig.apiBaseURL
        for parte in ruta.split(separator: "/") { url = url.appendingPathComponent(String(parte)) }
        var p = URLRequest(url: url)
        p.httpMethod = metodo
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return p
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
        var partes = URLComponents(url: url, resolvingAgainstBaseURL: false)
        partes?.queryItems = [URLQueryItem(name: "lista", value: lista.rawValue)]
        var p = URLRequest(url: partes?.url ?? url)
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
