import SwiftUI
import PhotosUI
import AVKit
import UniformTypeIdentifiers

private struct MensajeChat: Decodable, Identifiable {
    let id: String
    let content: String
    let created_at: String
    let sender_id: String
    let media_url: String?
    let media_type: String?
    let file_name: String?
}

private struct RespuestaMensajes: Decodable {
    let messages: [MensajeChat]
    let other_last_read_at: String?
    let other_typing: Bool?
}

private struct RespuestaConversacion: Decodable { let conversation_id: String }

private struct PerfilChat: Decodable {
    struct Datos: Decodable {
        let is_verified: Bool?
        let is_admin: Bool?
        let online: Bool?
        let presence_status: String?
        let status_text: String?
        let last_seen_at: String?
    }
    let user: Datos
}

private struct ItemURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private let emojisChat: [String] = Array(
    "😀😃😄😁😆😅😂🤣😊😇🙂🙃😉😌😍🥰😘😗😙😚😋😛😝😜🤪🤨🧐🤓😎🥳😏😒😞😔😟😕🙁😣😖😫😩🥺😢😭😤😠😡🤬🤯😳🥵🥶😱😨😰😥😓🤗🤔🤭🤫🙄😬😶😐😑😯😲😴🤤😪😵🤐🥴🤢🤮🤧😷🤒🤕🤑🤠😈👿👻💀👽🤖🎃👍👎👊✊🤝👏🙌🙏💪👀❤️🧡💛💚💙💜🖤🤍💔💕💞💓💗💖💘🔥✨⭐🌟💥💯✅❌🎉🎊🎂🍕🍔🍟🌮🍺🍻☕⚽🏀🎮🎧🎵📱💻📷🚗✈️🌎🌈☀️🌙⚡❄️"
).map { String($0) }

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
    @State private var subiendo: String?

    @State private var esVerificado = false
    @State private var esAdmin = false
    @State private var presencia = Presencia(online: false, estado: nil, texto: nil, ultimaVez: nil)
    @State private var otroEscribe = false
    @State private var otroLeyo: Date?
    @State private var ultimoAvisoEscribiendo = Date.distantPast

    @State private var mostrarEmojis = false
    @State private var mostrarFotos = false
    @State private var importando = false
    @State private var itemMedia: PhotosPickerItem?
    @State private var imagenAbierta: ItemURL?
    @State private var videoAbierto: ItemURL?
    @FocusState private var enfocado: Bool

    private var yo: String { store.usuario?.id.uuidString.lowercased() ?? "" }
    private var textoVacio: Bool { texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        if mensajes.isEmpty && aviso.isEmpty && conversacion != nil {
                            Text("Escribe el primer mensaje a \(nombre) 👋")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                        }
                        ForEach(mensajes) { m in
                            burbuja(m).id(m.id)
                        }
                        if otroEscribe {
                            HStack { PuntosEscribiendo(); Spacer() }.id("escribiendo")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: mensajes.count) { _ in bajar(proxy) }
                .onChange(of: otroEscribe) { _ in bajar(proxy) }
            }

            if !aviso.isEmpty {
                Text(aviso).font(.caption).foregroundStyle(.red).padding(.horizontal)
            }
            if let s = subiendo {
                HStack(spacing: 8) { ProgressView(); Text(s).font(.footnote) }
                    .padding(.vertical, 6)
            }

            barraEntrada

            if mostrarEmojis { panelEmojis }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { encabezado } }
        .task { await abrir() }
        .task(id: conversacion) {
            // Revisa mensajes, palomitas y "escribiendo" cada 2 segundos
            var vuelta = 0
            while !Task.isCancelled, conversacion != nil {
                await cargarMensajes()
                if vuelta % 6 == 0 { await cargarPerfil() }
                vuelta += 1
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
        .task { await cargarPerfil() }
        .photosPicker(isPresented: $mostrarFotos, selection: $itemMedia, matching: .any(of: [.images, .videos]))
        .onChange(of: itemMedia) { nuevo in
            guard let nuevo else { return }
            Task {
                await procesarMedio(nuevo)
                itemMedia = nil
            }
        }
        .fileImporter(isPresented: $importando, allowedContentTypes: [.item]) { resultado in
            if case .success(let url) = resultado {
                Task { await procesarArchivo(url) }
            }
        }
        .fullScreenCover(item: $imagenAbierta) { item in VisorImagenChat(url: item.url) }
        .fullScreenCover(item: $videoAbierto) { item in VisorVideoChat(url: item.url) }
    }

    // MARK: - Encabezado

    private var encabezado: some View {
        NavigationLink {
            PerfilUsuario(usuario: username)
        } label: {
            HStack(spacing: 8) {
                AvatarAnimado(url: avatar.flatMap {
                    URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                }, maxPixel: 100)
                .frame(width: 36, height: 36)
                .background(Color.gray.opacity(0.2))
                .clipShape(Circle())
                .overlay(alignment: .bottomTrailing) {
                    if presencia.online {
                        Circle().fill(presencia.color)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                    }
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(nombre).font(.headline).lineLimit(1)
                        if verificado || esVerificado { InsigniaVerificado(tamano: 14) }
                        if admin || esAdmin { EtiquetaAdmin() }
                    }
                    Text(otroEscribe ? "escribiendo…" : presencia.etiqueta)
                        .font(.caption)
                        .foregroundStyle(otroEscribe ? Color.green : (presencia.online ? presencia.color : Color.secondary))
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(username.isEmpty)
    }

    // MARK: - Mensajes

    private func bajar(_ proxy: ScrollViewProxy) {
        withAnimation {
            if otroEscribe {
                proxy.scrollTo("escribiendo", anchor: .bottom)
            } else if let ultimo = mensajes.last {
                proxy.scrollTo(ultimo.id, anchor: .bottom)
            }
        }
    }

    private func fueLeido(_ m: MensajeChat) -> Bool {
        guard let leyo = otroLeyo, let enviado = fechaISO(m.created_at) else { return false }
        return enviado <= leyo
    }

    @ViewBuilder private func burbuja(_ m: MensajeChat) -> some View {
        let mio = m.sender_id.lowercased() == yo
        HStack(alignment: .bottom) {
            if mio { Spacer(minLength: 50) }
            VStack(alignment: mio ? .trailing : .leading, spacing: 3) {
                contenido(m, mio: mio)
                HStack(spacing: 4) {
                    Text(hora(m.created_at))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    if mio { palomitas(leido: fueLeido(m)) }
                }
            }
            if !mio { Spacer(minLength: 50) }
        }
    }

    // Dos palomitas: grises = enviado, azules = visto
    private func palomitas(leido: Bool) -> some View {
        ZStack(alignment: .leading) {
            Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy))
            Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).offset(x: 5)
        }
        .frame(width: 16)
        .foregroundStyle(leido ? Color(red: 0.1, green: 0.5, blue: 1) : Color.gray)
        .animation(.easeInOut, value: leido)
    }

    @ViewBuilder private func contenido(_ m: MensajeChat, mio: Bool) -> some View {
        let tipo = m.media_type ?? ""
        if let ruta = m.media_url, let url = URL(string: ruta, relativeTo: AppConfig.apiBaseURL)?.absoluteURL {
            switch tipo {
            case "image":
                Button { imagenAbierta = ItemURL(url: url) } label: {
                    AvatarAnimado(url: url, maxPixel: 700, icono: false)
                        .frame(width: 220, height: 220)
                        .background(Color.gray.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            case "video":
                Button { videoAbierto = ItemURL(url: url) } label: {
                    ZStack {
                        Color.black.opacity(0.85)
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 220, height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            default:
                Link(destination: url) {
                    HStack(spacing: 10) {
                        Image(systemName: "doc.fill").font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.file_name ?? "Archivo").font(.subheadline.bold()).lineLimit(2)
                            Text("Toca para abrir").font(.caption2).opacity(0.8)
                        }
                    }
                    .foregroundStyle(mio ? Color.white : Color.primary)
                    .padding(12)
                    .frame(maxWidth: 240, alignment: .leading)
                    .background(fondoBurbuja(mio), in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        if !m.content.isEmpty {
            Text(m.content)
                .foregroundStyle(mio ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(fondoBurbuja(mio), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func fondoBurbuja(_ mio: Bool) -> AnyShapeStyle {
        mio
        ? AnyShapeStyle(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
        : AnyShapeStyle(Color(uiColor: .secondarySystemBackground))
    }

    private func hora(_ iso: String) -> String {
        guard let fecha = fechaISO(iso) else { return "" }
        let s = DateFormatter()
        s.dateFormat = "h:mm a"
        return s.string(from: fecha)
    }

    // MARK: - Barra de escritura y emojis

    private var barraEntrada: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button { mostrarFotos = true } label: { Label("Foto o video", systemImage: "photo.on.rectangle") }
                Button { importando = true } label: { Label("Archivo", systemImage: "doc") }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.purple)
            }

            HStack(alignment: .bottom, spacing: 6) {
                TextField("Mensaje", text: $texto, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($enfocado)
                    .onChange(of: texto) { nuevo in avisarEscribiendo(nuevo) }
                Button {
                    mostrarEmojis.toggle()
                    if mostrarEmojis { enfocado = false } else { enfocado = true }
                } label: {
                    Image(systemName: mostrarEmojis ? "keyboard" : "face.smiling")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))

            Button { Task { await enviarTexto() } } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(textoVacio ? Color.gray.opacity(0.5) : Color.purple)
            }
            .disabled(textoVacio || enviando || conversacion == nil)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var panelEmojis: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 6) {
                ForEach(Array(emojisChat.enumerated()), id: \.offset) { _, e in
                    Button { texto += e } label: { Text(e).font(.system(size: 28)) }
                }
            }
            .padding(10)
        }
        .frame(height: 230)
        .background(.bar)
        .transition(.move(edge: .bottom))
    }

    // MARK: - Red

    private func peticion(_ ruta: String, _ metodo: String = "GET", cuerpo: [String: Any]? = nil) -> URLRequest {
        crearPeticion(ruta, metodo, cuerpo: cuerpo)
    }

    private func cargarPerfil() async {
        guard !username.isEmpty else { return }
        do {
            let (d, r) = try await URLSession.shared.data(for: peticion("api/users/\(username)"))
            guard (r as? HTTPURLResponse)?.statusCode == 200 else { return }
            let datos = try JSONDecoder().decode(PerfilChat.self, from: d).user
            esVerificado = datos.is_verified == true
            esAdmin = datos.is_admin == true
            presencia = Presencia(online: datos.online, estado: datos.presence_status,
                                  texto: datos.status_text, ultimaVez: datos.last_seen_at)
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
            let res = try JSONDecoder().decode(RespuestaMensajes.self, from: d)
            if res.messages.map(\.id) != mensajes.map(\.id) { mensajes = res.messages }
            otroLeyo = fechaISO(res.other_last_read_at)
            otroEscribe = res.other_typing == true
        } catch {}
    }

    private func avisarEscribiendo(_ nuevo: String) {
        guard !nuevo.isEmpty, let conversacion,
              Date().timeIntervalSince(ultimoAvisoEscribiendo) > 2.5 else { return }
        ultimoAvisoEscribiendo = Date()
        Task { _ = try? await URLSession.shared.data(for: peticion("api/messages/conversations/\(conversacion)/typing", "POST")) }
    }

    @discardableResult
    private func enviar(contenido: String = "", url: String? = nil, tipo: String? = nil, nombreArchivo: String? = nil) async -> Bool {
        guard let conversacion else { return false }
        var cuerpo: [String: Any] = ["content": contenido]
        if let url { cuerpo["media_url"] = url }
        if let tipo { cuerpo["media_type"] = tipo }
        if let nombreArchivo { cuerpo["file_name"] = nombreArchivo }
        do {
            let (d, r) = try await URLSession.shared.data(
                for: peticion("api/messages/conversations/\(conversacion)", "POST", cuerpo: cuerpo))
            guard (r as? HTTPURLResponse)?.statusCode == 201 else {
                let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
                aviso = (json?["error"] as? String) ?? "No se pudo enviar el mensaje."
                return false
            }
            aviso = ""
            await cargarMensajes()
            return true
        } catch {
            aviso = "No se pudo enviar. Revisa tu conexión."
            return false
        }
    }

    private func enviarTexto() async {
        let contenido = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !contenido.isEmpty else { return }
        enviando = true
        defer { enviando = false }
        if await enviar(contenido: contenido) { texto = "" }
    }

    // MARK: - Fotos, videos y archivos

    private func subirArchivo(_ datos: Data, ext: String, mime: String) async -> String? {
        let limite = UUID().uuidString
        let extLimpia = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        var cuerpo = Data()
        cuerpo.append(Data("--\(limite)\r\n".utf8))
        cuerpo.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"archivo.\(extLimpia)\"\r\n".utf8))
        cuerpo.append(Data("Content-Type: \(mime)\r\n\r\n".utf8))
        cuerpo.append(datos)
        cuerpo.append(Data("\r\n--\(limite)--\r\n".utf8))

        var p = peticion("api/media", "POST")
        p.timeoutInterval = 180
        p.setValue("multipart/form-data; boundary=\(limite)", forHTTPHeaderField: "Content-Type")
        do {
            let (d, r) = try await URLSession.shared.upload(for: p, from: cuerpo)
            let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
            guard (r as? HTTPURLResponse)?.statusCode == 201, let url = json?["url"] as? String else {
                aviso = (json?["error"] as? String) ?? "No se pudo subir el archivo."
                return nil
            }
            return url
        } catch {
            aviso = "No se pudo subir. Revisa tu conexión."
            return nil
        }
    }

    private func reducir(_ imagen: UIImage, maximo: CGFloat) -> Data {
        let lado = max(imagen.size.width, imagen.size.height, 1)
        let escala = min(1, maximo / lado)
        let medida = CGSize(width: imagen.size.width * escala, height: imagen.size.height * escala)
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        return UIGraphicsImageRenderer(size: medida, format: formato).jpegData(withCompressionQuality: 0.85) { _ in
            imagen.draw(in: CGRect(origin: .zero, size: medida))
        }
    }

    private func procesarMedio(_ item: PhotosPickerItem) async {
        guard let datos = try? await item.loadTransferable(type: Data.self) else {
            aviso = "No se pudo leer el archivo."
            return
        }
        let esVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        subiendo = esVideo ? "Subiendo video…" : "Subiendo foto…"
        defer { subiendo = nil }

        var contenido = datos
        var ext = "jpg"
        var mime = "image/jpeg"
        var tipo = "image"

        if esVideo {
            tipo = "video"
            if let comprimido = try? await comprimirPortada(datos) {
                contenido = comprimido; ext = "mp4"; mime = "video/mp4"
            } else {
                ext = "mov"; mime = "video/quicktime"
            }
            guard contenido.count < 60_000_000 else {
                aviso = "El video pesa demasiado (máximo 60 MB)."
                return
            }
        } else if datos.starts(with: Array("GIF8".utf8)) {
            guard datos.count < 15_000_000 else {
                aviso = "El GIF pesa más de 15 MB."
                return
            }
            ext = "gif"; mime = "image/gif"
        } else if let imagen = UIImage(data: datos) {
            contenido = reducir(imagen, maximo: 1600)
        } else {
            aviso = "No se pudo leer la foto."
            return
        }

        guard let url = await subirArchivo(contenido, ext: ext, mime: mime) else { return }
        await enviar(url: url, tipo: tipo)
    }

    private func procesarArchivo(_ origen: URL) async {
        let acceso = origen.startAccessingSecurityScopedResource()
        defer { if acceso { origen.stopAccessingSecurityScopedResource() } }

        guard let datos = try? Data(contentsOf: origen) else {
            aviso = "No se pudo leer el archivo."
            return
        }
        guard datos.count < 50_000_000 else {
            aviso = "El archivo pesa más de 50 MB."
            return
        }
        subiendo = "Subiendo archivo…"
        defer { subiendo = nil }

        let ext = origen.pathExtension
        let mime = UTType(filenameExtension: ext)?.preferredMIMEType ?? "application/octet-stream"
        guard let url = await subirArchivo(datos, ext: ext, mime: mime) else { return }
        await enviar(url: url, tipo: "file", nombreArchivo: String(origen.lastPathComponent.prefix(120)))
    }
}

// MARK: - Piezas

private struct PuntosEscribiendo: View {
    var body: some View {
        TimelineView(.animation) { linea in
            let t = linea.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Color.gray)
                        .frame(width: 7, height: 7)
                        .offset(y: CGFloat(sin(t * 6 + Double(i) * 0.8)) * 3)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

private struct VisorImagenChat: View {
    let url: URL
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            AsyncImage(url: url) { fase in
                if let imagen = fase.image {
                    imagen.resizable().scaledToFit()
                } else {
                    ProgressView().tint(.white)
                }
            }
            Button { cerrar() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .padding()
        }
    }
}

private struct VisorVideoChat: View {
    let url: URL
    @Environment(\.dismiss) private var cerrar
    @State private var reproductor: AVPlayer?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let reproductor {
                VideoPlayer(player: reproductor).ignoresSafeArea()
            }
            Button { cerrar() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .padding()
        }
        .onAppear {
            let p = AVPlayer(url: url)
            reproductor = p
            p.play()
        }
        .onDisappear { reproductor?.pause() }
    }
}
