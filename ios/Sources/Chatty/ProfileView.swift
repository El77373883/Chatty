import SwiftUI
import PhotosUI

struct ProfileView: View {
    @EnvironmentObject var store: ChattyStore
    @State private var editar = false
    @State private var ajustes = false
    @State private var version = 0

    var body: some View {
        NavigationStack {
            PerfilUsuario(usuario: store.usuario?.usuario ?? "", esPropio: true)
                .id(version)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Editar perfil") { editar = true }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { ajustes = true } label: {
                            Image(systemName: "gearshape.fill")
                        }
                    }
                }
                .sheet(isPresented: $editar, onDismiss: { version += 1 }) {
                    EditarPerfil().environmentObject(store)
                }
                .sheet(isPresented: $ajustes, onDismiss: { version += 1 }) {
                    AjustesPerfil().environmentObject(store)
                }
        }
    }
}

private struct DatosActuales: Decodable {
    struct Datos: Decodable {
        let bio: String?
        let cover_url: String?
        let lives_in: String?
        let hometown: String?
        let moved_from: String?
        let relationship: String?
        let studies: String?
        let works_at: String?
        let name_changed_at: String?
        let username_changed_at: String?
    }
    let user: Datos
}

private struct EditarPerfil: View {
    @EnvironmentObject var store: ChattyStore
    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    @State private var usuarioNuevo = ""
    @State private var cambioNombre: String?
    @State private var cambioUsuario: String?
    @State private var bio = ""
    @State private var viveEn = ""
    @State private var deDonde = ""
    @State private var seMudoDe = ""
    @State private var relacion = ""
    @State private var estudia = ""
    @State private var trabaja = ""
    @State private var item: PhotosPickerItem?
    @State private var foto: UIImage?
    @State private var gif: Data?
    @State private var itemPortada: PhotosPickerItem?
    @State private var itemVideo: PhotosPickerItem?
    @State private var portada: UIImage?
    @State private var portadaActual: String?
    @State private var portadaDatos: Data?
    @State private var portadaTipo = "jpg"
    @State private var guardando = false
    @State private var terminado = false
    @State private var paso = ""
    @State private var aviso = ""
    @State private var ocupado = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Foto de portada") {
                    vistaPortada
                    PhotosPicker(selection: $itemPortada, matching: .images, preferredItemEncoding: .current) {
                        Label("Portada: foto o GIF", systemImage: "photo")
                    }
                    PhotosPicker(selection: $itemVideo, matching: .videos, preferredItemEncoding: .current) {
                        Label("Portada: video", systemImage: "video")
                    }
                }

                Section("Foto de perfil") {
                    PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .current) {
                        HStack {
                            vistaAvatar
                            Label("Cambiar foto de perfil", systemImage: "camera")
                        }
                    }
                }

                Section {
                    TextField("Nombre", text: $nombre)
                        .disabled(diasFaltan(cambioNombre) > 0)
                    HStack {
                        Text("@").foregroundStyle(.secondary)
                        TextField("usuario", text: $usuarioNuevo)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(diasFaltan(cambioUsuario) > 0)
                    }
                } header: {
                    Text("Nombre y usuario")
                } footer: {
                    Text(textoEspera)
                }

                Section("Biografía") {
                    TextField("Biografía (máx. 160)", text: $bio, axis: .vertical)
                }

                Section("Información personal") {
                    TextField("Vive en (ciudad)", text: $viveEn)
                    TextField("De dónde eres", text: $deDonde)
                    TextField("Te mudaste de", text: $seMudoDe)
                    Picker("Relación", selection: $relacion) {
                        Text("Sin especificar").tag("")
                        Text("Soltero/a").tag("Soltero/a")
                        Text("En una relación").tag("En una relación")
                        Text("Comprometido/a").tag("Comprometido/a")
                        Text("Casado/a").tag("Casado/a")
                        Text("Es complicado").tag("Es complicado")
                    }
                    TextField("Estudia (escuela o carrera)", text: $estudia)
                    TextField("Trabaja en", text: $trabaja)
                }

                if !aviso.isEmpty {
                    Section { Text(aviso) }
                }
            }
            .navigationTitle("Editar perfil")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { Task { await guardar() } }
                        .disabled(ocupado)
                }
            }
            .interactiveDismissDisabled(guardando)
            .overlay {
                if guardando {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea()
                        VStack(spacing: 14) {
                            if terminado {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 46))
                                    .foregroundStyle(.green)
                                    .transition(.scale.combined(with: .opacity))
                            } else {
                                ProgressView().scaleEffect(1.5)
                            }
                            Text(paso).font(.subheadline.bold())
                        }
                        .padding(28)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .transition(.opacity)
                }
            }
            .animation(.spring(), value: terminado)
            .animation(.easeInOut, value: guardando)
            .task { await cargar() }
            .task(id: item) {
                if let datos = try? await item?.loadTransferable(type: Data.self) {
                    foto = UIImage(data: datos)
                    gif = datos.starts(with: Array("GIF8".utf8)) ? datos : nil
                    aviso = gif == nil ? "" : "GIF seleccionado"
                }
            }
            .task(id: itemVideo) {
                guard let elegido = itemVideo,
                      let datos = try? await elegido.loadTransferable(type: Data.self) else { return }
                portada = nil
                portadaDatos = datos
                portadaTipo = "mp4"
                aviso = "Portada: VIDEO elegido (\(String(format: "%.1f MB", Double(datos.count) / 1_000_000)))"
            }
            .task(id: itemPortada) {
                guard let elegido = itemPortada,
                      let datos = try? await elegido.loadTransferable(type: Data.self) else { return }
                let esVideo = elegido.supportedContentTypes.contains { $0.conforms(to: .movie) }
                let dijoGif = elegido.supportedContentTypes.contains { $0.conforms(to: .gif) }
                let mb = String(format: "%.1f MB", Double(datos.count) / 1_000_000)
                if esVideo {
                    portada = nil
                    portadaDatos = datos
                    portadaTipo = "mp4"
                    aviso = "Portada: VIDEO elegido (\(mb))"
                } else if datos.starts(with: Array("GIF8".utf8)) {
                    portada = UIImage(data: datos)
                    portadaDatos = datos
                    portadaTipo = "gif"
                    aviso = "Portada: GIF elegido (\(mb)). Toca Guardar."
                } else {
                    portada = UIImage(data: datos)
                    portadaDatos = nil
                    portadaTipo = "jpg"
                    aviso = dijoGif
                        ? "iOS convirtió tu GIF en foto fija (\(mb)). Intenta con otro GIF."
                        : "Portada: FOTO fija elegida (\(mb))."
                }
            }
        }
    }

    // MARK: - Límite de 30 días

    private func diasFaltan(_ iso: String?) -> Int {
        guard let iso else { return 0 }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let fecha = f.date(from: iso) ?? g.date(from: iso) else { return 0 }
        let restante = 30 * 86_400 - Date().timeIntervalSince(fecha)
        return restante > 0 ? Int(ceil(restante / 86_400)) : 0
    }

    private var textoEspera: String {
        let n = diasFaltan(cambioNombre)
        let u = diasFaltan(cambioUsuario)
        var partes: [String] = []
        if n > 0 { partes.append("Podrás cambiar tu nombre en \(n) día\(n == 1 ? "" : "s").") }
        if u > 0 { partes.append("Podrás cambiar tu usuario en \(u) día\(u == 1 ? "" : "s").") }
        if partes.isEmpty {
            return "Solo puedes cambiar tu nombre y tu usuario una vez cada 30 días. Piénsalo bien antes de guardar."
        }
        return partes.joined(separator: " ")
    }

    // MARK: - Vistas previas

    private var vistaPortada: some View {
        Color.gray.opacity(0.2)
            .frame(height: 130)
            .frame(maxWidth: .infinity)
            .overlay {
                if let portada {
                    Image(uiImage: portada)
                        .resizable()
                        .scaledToFill()
                } else if portadaTipo == "mp4" && portadaDatos != nil {
                    Image(systemName: "play.rectangle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                } else if let url = urlArchivo(portadaActual) {
                    AsyncImage(url: url) { fase in
                        if let imagen = fase.image {
                            imagen.resizable().scaledToFill()
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var vistaAvatar: some View {
        if let foto {
            Image(uiImage: foto)
                .resizable()
                .scaledToFill()
                .frame(width: 70, height: 70)
                .clipShape(Circle())
        } else if let url = urlArchivo(store.usuario?.fotoPerfil) {
            AsyncImage(url: url) { fase in
                if let imagen = fase.image {
                    imagen.resizable().scaledToFill()
                } else {
                    Color.gray.opacity(0.2)
                }
            }
            .frame(width: 70, height: 70)
            .clipShape(Circle())
        }
    }

    // MARK: - Red

    private func urlArchivo(_ ruta: String?) -> URL? {
        guard let ruta, !ruta.isEmpty else { return nil }
        if ruta.hasPrefix("http") { return URL(string: ruta) }
        return URL(string: AppConfig.apiBaseURL.absoluteString + ruta)
    }

    // Arma la dirección por partes, igual que APIClient (así no se pierde la "/")
    private func direccionApi(_ ruta: String) -> URL {
        var url = AppConfig.apiBaseURL
        for parte in ruta.split(separator: "/") {
            url = url.appendingPathComponent(String(parte))
        }
        return url
    }

    private func peticion(_ ruta: String) -> URLRequest {
        var p = URLRequest(url: direccionApi(ruta))
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return p
    }

    private func reducir(_ imagen: UIImage, maximo: CGFloat) -> Data {
        let lado = max(imagen.size.width, imagen.size.height, 1)
        let escala = min(1, maximo / lado)
        let medida = CGSize(
            width: imagen.size.width * escala,
            height: imagen.size.height * escala
        )
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        let render = UIGraphicsImageRenderer(size: medida, format: formato)
        return render.jpegData(withCompressionQuality: 0.85) { _ in
            imagen.draw(in: CGRect(origin: .zero, size: medida))
        }
    }

    private func subir(_ datos: Data, extensionArchivo: String) async throws -> String? {
        let limite = UUID().uuidString
        let tipo: String
        switch extensionArchivo {
        case "gif": tipo = "image/gif"
        case "mp4": tipo = "video/mp4"
        default: tipo = "image/jpeg"
        }

        var cuerpo = Data()
        cuerpo.append(Data("--\(limite)\r\n".utf8))
        cuerpo.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"archivo.\(extensionArchivo)\"\r\n".utf8))
        cuerpo.append(Data("Content-Type: \(tipo)\r\n\r\n".utf8))
        cuerpo.append(datos)
        cuerpo.append(Data("\r\n--\(limite)--\r\n".utf8))

        var p = peticion("api/media")
        p.httpMethod = "POST"
        p.timeoutInterval = 120
        p.setValue("multipart/form-data; boundary=\(limite)", forHTTPHeaderField: "Content-Type")

        let (d, r) = try await URLSession.shared.upload(for: p, from: cuerpo)
        let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]

        guard (r as? HTTPURLResponse)?.statusCode == 201,
              let url = json?["url"] as? String else {
            aviso = (json?["error"] as? String) ?? "No se pudo subir el archivo."
            return nil
        }
        return url
    }

    private func cargar() async {
        nombre = store.usuario?.nombre ?? ""
        usuarioNuevo = store.usuario?.usuario ?? ""
        do {
            let ruta = "api/users/\(store.usuario?.usuario ?? "")"
            let (d, _) = try await URLSession.shared.data(for: peticion(ruta))
            let datos = try JSONDecoder().decode(DatosActuales.self, from: d)
            bio = datos.user.bio ?? ""
            cambioNombre = datos.user.name_changed_at
            cambioUsuario = datos.user.username_changed_at
            portadaActual = datos.user.cover_url
            viveEn = datos.user.lives_in ?? ""
            deDonde = datos.user.hometown ?? ""
            seMudoDe = datos.user.moved_from ?? ""
            relacion = datos.user.relationship ?? ""
            estudia = datos.user.studies ?? ""
            trabaja = datos.user.works_at ?? ""
        } catch {
            aviso = "No se pudo cargar tu perfil."
        }
        ocupado = false
    }

    private func guardar() async {
        ocupado = true
        guardando = true
        terminado = false
        paso = "Preparando…"
        defer {
            ocupado = false
            if !terminado { guardando = false }
        }
        do {
            var cambios: [String: String] = [
                "display_name": nombre, "bio": bio,
                "lives_in": viveEn, "hometown": deDonde, "moved_from": seMudoDe,
                "relationship": relacion, "studies": estudia, "works_at": trabaja
            ]
            var nuevaFoto: String?
            let usuarioLimpio = usuarioNuevo.trimmingCharacters(in: .whitespaces)
                .lowercased().replacingOccurrences(of: "@", with: "")
            let cambiaUsuario = usuarioLimpio != (store.usuario?.usuario ?? "")
            if cambiaUsuario { cambios["username"] = usuarioLimpio }

            if let gif, gif.count > 8_000_000 {
                aviso = "El GIF pesa más de 8 MB. Elige otro."
                return
            }

            if let foto {
                paso = "Subiendo foto de perfil…"
                let datos = gif ?? reducir(foto, maximo: 600)
                let ext = gif == nil ? "jpg" : "gif"
                guard let url = try await subir(datos, extensionArchivo: ext) else { return }
                nuevaFoto = url
                cambios["avatar_url"] = url
            }

            if portadaTipo == "mp4", let crudo = portadaDatos {
                paso = "Comprimiendo video…"
                let comprimido: Data
                do {
                    comprimido = try await comprimirPortada(crudo)
                } catch {
                    aviso = error.localizedDescription
                    return
                }
                paso = "Subiendo portada…"
                guard let url = try await subir(comprimido, extensionArchivo: "mp4") else { return }
                cambios["cover_url"] = url
            } else if portadaTipo == "gif", let crudo = portadaDatos {
                guard crudo.count <= 15_000_000 else {
                    aviso = "El GIF de portada pesa más de 15 MB."
                    return
                }
                paso = "Subiendo portada…"
                guard let url = try await subir(crudo, extensionArchivo: "gif") else { return }
                cambios["cover_url"] = url
            } else if let portada {
                paso = "Subiendo portada…"
                let datos = reducir(portada, maximo: 1600)
                guard let url = try await subir(datos, extensionArchivo: "jpg") else { return }
                cambios["cover_url"] = url
            }

            paso = "Guardando perfil…"
            var p = peticion("api/profile")
            p.httpMethod = "PATCH"
            p.setValue("application/json", forHTTPHeaderField: "Content-Type")
            p.httpBody = try JSONSerialization.data(withJSONObject: cambios)

            let (d, r) = try await URLSession.shared.data(for: p)
            guard (r as? HTTPURLResponse)?.statusCode == 200 else {
                let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
                aviso = (json?["error"] as? String) ?? "No se pudo guardar."
                return
            }

            store.usuario?.nombre = nombre
            if cambiaUsuario { store.usuario?.usuario = usuarioLimpio }
            if let nuevaFoto { store.usuario?.fotoPerfil = nuevaFoto }
            terminado = true
            paso = "¡Listo!"
            try? await Task.sleep(nanoseconds: 700_000_000)
            cerrar()
        } catch {
            aviso = "No se pudo guardar."
        }
    }
}

private struct AjustesPerfil: View {
    @EnvironmentObject var store: ChattyStore
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            List {
                Section("Privacidad") {
                    Toggle("Cuenta privada", isOn: Binding(
                        get: { store.cuentaPrivada },
                        set: { v in Task { await store.cambiarPrivacidad(v) } }
                    ))
                    .disabled(store.cargandoPrivacidad)
                }
                Section("Solicitudes de seguimiento") {
                    if store.solicitudesSeguimiento.isEmpty {
                        Text("No tienes solicitudes pendientes.")
                    }
                    ForEach(store.solicitudesSeguimiento) { s in
                        HStack {
                            Text("@\(s.username)")
                            Spacer()
                            Button("Aceptar") { Task { await store.aceptarSolicitud(s) } }
                            Button("Rechazar", role: .destructive) {
                                Task { await store.rechazarSolicitud(s) }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Section {
                    EstadoPresenciaEditor()
                } header: {
                    Text("Mi estado")
                } footer: {
                    Text("Así te ven los demás cuando estás conectado. Si cierras la app, aparece tu última conexión.")
                }
                Section("Personalización") {
                    NavigationLink {
                        TiendaPlacas().environmentObject(store)
                    } label: {
                        Label("Tienda de placas", systemImage: "sparkles.rectangle.stack.fill")
                    }
                }
                Section("Apariencia") {
                    Picker("Tema", selection: Binding(
                        get: { store.tema },
                        set: { store.cambiarTema($0) }
                    )) {
                        Text("Sistema").tag("Sistema")
                        Text("Claro").tag("Claro")
                        Text("Oscuro").tag("Oscuro")
                    }
                    .pickerStyle(.segmented)
                }
                Section(store.usuario?.correo ?? "Cuenta") {
                    Button("Cerrar sesión", role: .destructive) {
                        cerrar()
                        store.cerrarSesion()
                    }
                }
                if let error = store.mensajeError {
                    Text(error).foregroundStyle(.red)
                }
            }
            .navigationTitle("Ajustes")
            .toolbar { Button("Listo") { cerrar() } }
            .task {
                await store.cargarConfiguracionPrivacidad()
                await store.cargarSolicitudesSeguimiento()
            }
        }
    }
}
