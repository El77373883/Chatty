
import Foundation
import SwiftUI
import Combine

@MainActor
final class ChattyStore: ObservableObject {
    @Published var usuario: Usuario?
    @Published var publicaciones: [Publicacion] = []
    @Published var cargando = false
    @Published var mensajeError: String?
    @Published var tema = "Sistema"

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
    }

    func cambiarTema(_ nuevoTema: String) {
        tema = nuevoTema
        UserDefaults.standard.set(nuevoTema, forKey: themeKey)
    }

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
        } catch {
            mensajeError = error.localizedDescription
        }
    }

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
        } catch {
            mensajeError = error.localizedDescription
        }
    }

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
            let nueva = try await APIClient.shared.crearPublicacion(
                texto: texto,
                token: token
            )
            publicaciones.insert(nueva, at: 0)
        } catch {
            mensajeError = error.localizedDescription
        }
    }

    func cerrarSesion() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        usuario = nil
        publicaciones = []
    }
}
