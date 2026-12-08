import Foundation
import SwiftUI
import Combine

@MainActor
final class ChattyStore: ObservableObject {
    @Published var usuario: Usuario? {
        didSet {
            if let usuario, let datos = try? JSONEncoder().encode(usuario) {
                UserDefaults.standard.set(datos, forKey: "chatty_usuario")
            } else {
                UserDefaults.standard.removeObject(forKey: "chatty_usuario")
            }
        }
    }
    @Published var publicaciones: [Publicacion] = []
    @Published var cargando = false
    @Published var mensajeError: String?
    @Published var tema = "Sistema"

    @Published var cuentaPrivada = false
    @Published var solicitudesSeguimiento: [SolicitudSeguimiento] = []
    @Published var cargandoPrivacidad = false

    private let tokenKey = "chatty_token"
    private let themeKey = "chatty_theme"

    private var token: String? {
        UserDefaults.standard.string(forKey: tokenKey)
    }

    var estaAutenticado: Bool {
        usuario != nil && token != nil
    }

    var colorScheme: ColorScheme? {
        switch tema {
        case "Claro": return .light
        case "Oscuro": return .dark
        default: return nil
        }
    }

    init() {
        tema = UserDefaults.standard.string(forKey: themeKey) ?? "Sistema"

        // Recuperar la sesión guardada
        if let datos = UserDefaults.standard.data(forKey: "chatty_usuario") {
            usuario = try? JSONDecoder().decode(Usuario.self, from: datos)
        }
    }

    func cambiarTema(_ nuevoTema: String) {
        tema = nuevoTema
        UserDefaults.standard.set(nuevoTema, forKey: themeKey)
    }

    // MARK: - Inicio de sesión

    func iniciarSesion(correo: String, password: String) async {
        cargando = true
        mensajeError = nil
        defer { cargando = false }

        do {
            let respuesta = try await APIClient.shared.login(
                correo: correo,
                password: password
            )

            UserDefaults.standard.set(respuesta.token, forKey: tokenKey)
            usuario = respuesta.user

            await cargarPublicaciones()
            await cargarConfiguracionPrivacidad()
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    // MARK: - Registro

    func registrar(
        nombre: String,
        usuario: String,
        correo: String,
        password: String
    ) async {
        cargando = true
        mensajeError = nil
        defer { cargando = false }

        do {
            let respuesta = try await APIClient.shared.register(
                nombre: nombre,
                usuario: usuario,
                correo: correo,
                password: password
            )

            UserDefaults.standard.set(respuesta.token, forKey: tokenKey)
            self.usuario = respuesta.user

            await cargarPublicaciones()
            await cargarConfiguracionPrivacidad()
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    // MARK: - Publicaciones

    func cargarPublicaciones() async {
        guard let token else { return }

        do {
            let respuesta = try await APIClient.shared.publicaciones(token: token)
            publicaciones = respuesta.posts
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    func publicar(texto: String) async {
        guard let token else { return }

        do {
            let nueva = try await APIClient.shared.crearPublicacion(texto: texto, token: token)
            publicaciones.insert(nueva, at: 0)
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    // MARK: - Privacidad de cuenta

    func cargarConfiguracionPrivacidad() async {
        guard let token,
              let nombreUsuario = usuario?.usuario else {
            return
        }

        cargandoPrivacidad = true
        defer { cargandoPrivacidad = false }

        do {
            let respuesta = try await APIClient.shared.obtenerPrivacidad(
                usuario: nombreUsuario,
                token: token
            )
            cuentaPrivada = respuesta.user.is_private
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    func cambiarPrivacidad(_ privada: Bool) async {
        guard let token else { return }

        let valorAnterior = cuentaPrivada
        cuentaPrivada = privada
        cargandoPrivacidad = true
        mensajeError = nil
        defer { cargandoPrivacidad = false }

        do {
            let respuesta = try await APIClient.shared.cambiarPrivacidad(privada: privada, token: token)
            cuentaPrivada = respuesta.user.is_private
        } catch {
            cuentaPrivada = valorAnterior
            mensajeError = error.localizedDescription
        }
    }

    // MARK: - Solicitudes de seguimiento

    func cargarSolicitudesSeguimiento() async {
        guard let token else { return }

        do {
            let respuesta = try await APIClient.shared.solicitudesSeguimiento(token: token)
            solicitudesSeguimiento = respuesta.requests
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    func aceptarSolicitud(_ solicitud: SolicitudSeguimiento) async {
        guard let token else { return }

        do {
            _ = try await APIClient.shared.aceptarSolicitud(id: solicitud.id, token: token)
            solicitudesSeguimiento.removeAll { $0.id == solicitud.id }
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    func rechazarSolicitud(_ solicitud: SolicitudSeguimiento) async {
        guard let token else { return }

        do {
            _ = try await APIClient.shared.rechazarSolicitud(id: solicitud.id, token: token)
            solicitudesSeguimiento.removeAll { $0.id == solicitud.id }
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    // MARK: - Cerrar sesión

    func cerrarSesion() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        usuario = nil
        publicaciones = []
        cuentaPrivada = false
        solicitudesSeguimiento = []
        mensajeError = nil
    }
}
