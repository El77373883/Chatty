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
    struct Datos: Decodable { let bio: String? }
    let user: Datos
}

private struct EditarPerfil: View {
    @EnvironmentObject var store: ChattyStore
    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    @State private var bio = ""
    @State private var item: PhotosPickerItem?
    @State private var foto: UIImage?
    @State private var gif: Data?
    @State private var aviso = ""
    @State private var ocupado = true

    var body: some View {
        NavigationStack {
            Form {
                PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .current) {
                    HStack {
                        if let foto {
                            Image(uiImage: foto).resizable().scaledToFill()
                                .frame(width: 70, height: 70)
                                .clipShape(Circle())
                        }
                        Label("Cambiar foto de perfil", systemImage: "camera")
                    }
                }
                TextField("Nombre", text: $nombre)
                TextField("Biografía (máx. 160)", text: $bio, axis: .vertical)
                if !aviso.isEmpty { Text(aviso) }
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
            .task { await cargar() }
            .task(id: item) {
                if let datos = try? await item?.loadTransferable(type: Data.self) {
                    foto = UIImage(data: datos)
                    gif = datos.starts(with: Array("GIF8".utf8)) ? datos : nil
                    aviso = gif == nil ? "" : "GIF seleccionado"
                }
            }
        }
    }

    private func peticion(_ ruta: String) -> URLRequest {
        var p = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(ruta))
        let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
        p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return p
    }

    private func cargar() async {
        nombre = store.usuario?.nombre ?? ""
        do {
            let ruta = "api/users/\(store.usuario?.usuario ?? "")"
            let (d, _) = try await URLSession.shared.data(for: peticion(ruta))
            bio = try JSONDecoder().decode(DatosActuales.self, from: d).user.bio ?? ""
            ocupado = false
        } catch {
            aviso = "No se pudo cargar tu perfil."
        }
    }

    private func guardar() async {
        ocupado = true
        defer { ocupado = false }
        do {
            var cambios = ["display_name": nombre, "bio": bio]
            var nuevaFoto: String?

            if let gif, gif.count > 8_000_000 {
                aviso = "El GIF pesa más de 8 MB. Elige otro."
                return
            }
            if let foto {
                // Reducir a 600 px y subir
                let escala = min(1, 600 / max(foto.size.width, foto.size.height))
                let medida = CGSize(width: foto.size.width * escala, height: foto.size.height * escala)
                let formato = UIGraphicsImageRendererFormat()
                formato.scale = 1
                // El GIF se sube tal cual para no perder la animación
                let jpg = UIGraphicsImageRenderer(size: medida, format: formato)
                    .jpegData(withCompressionQuality: 0.85) { _ in
                        foto.draw(in: CGRect(origin: .zero, size: medida))
                    }
                let limite = UUID().uuidString
                var cuerpo = Data("--\(limite)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"perfil.\(gif == nil ? "jpg" : "gif")\"\r\nContent-Type: image/\(gif == nil ? "jpeg" : "gif")\r\n\r\n".utf8)
                cuerpo.append(gif ?? jpg)
                cuerpo.append(Data("\r\n--\(limite)--\r\n".utf8))

                var p = peticion("api/media")
                p.httpMethod = "POST"
                p.setValue("multipart/form-data; boundary=\(limite)", forHTTPHeaderField: "Content-Type")
                let (d, _) = try await URLSession.shared.upload(for: p, from: cuerpo)
                let json = try JSONSerialization.jsonObject(with: d) as? [String: Any]
                guard let url = json?["url"] as? String else {
                    aviso = "No se pudo subir la foto."
                    return
                }
                nuevaFoto = url
                cambios["avatar_url"] = url
            }

            var p = peticion("api/profile")
            p.httpMethod = "PATCH"
            p.setValue("application/json", forHTTPHeaderField: "Content-Type")
            p.httpBody = try JSONSerialization.data(withJSONObject: cambios)
            let (_, r) = try await URLSession.shared.data(for: p)
            guard (r as? HTTPURLResponse)?.statusCode == 200 else {
                aviso = "No se pudo guardar."
                return
            }
            store.usuario?.nombre = nombre
            if let nuevaFoto { store.usuario?.fotoPerfil = nuevaFoto }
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
