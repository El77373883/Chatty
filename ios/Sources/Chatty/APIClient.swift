

import Foundation

enum APIError: LocalizedError {
    case respuestaInvalida
    case servidor(String)

    var errorDescription: String? {
        switch self {
        case .respuestaInvalida:
            return "El servidor respondió de forma incorrecta."
        case .servidor(let mensaje):
            return mensaje
        }
    }
}

// MARK: - Modelos de privacidad

struct PrivacidadResponse: Decodable {
    let user: PerfilPrivacidad
}

struct PerfilPrivacidad: Decodable {
    let is_private: Bool
}

struct SolicitudesResponse: Decodable {
    let requests: [SolicitudSeguimiento]
}

struct SolicitudSeguimiento: Decodable, Identifiable {
    let id: String
    let requester_id: String
    let username: String
    let display_name: String?
    let avatar_url: String?
}

struct AccionSolicitudResponse: Decodable {
    let accepted: Bool?
    let rejected: Bool?
    let message: String?
}

final class APIClient {
    static let shared = APIClient()
    private init() {}

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func makeURL(path: String) -> URL {
        path
            .split(separator: "/")
            .reduce(AppConfig.apiBaseURL) {
                $0.appendingPathComponent(String($1))
            }
    }

    private func request<T: Decodable>(
        path: String,
        method: String = "GET",
        token: String? = nil,
        body: Data? = nil
    ) async throws -> T {
        let url = makeURL(path: path)

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if let token {
            request.setValue(
                "Bearer \(token)",
                forHTTPHeaderField: "Authorization"
            )
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIError.respuestaInvalida
        }

        guard (200...299).contains(http.statusCode) else {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let mensaje = json["error"] as? String {
                throw APIError.servidor(mensaje)
            }

            throw APIError.servidor(
                String(data: data, encoding: .utf8) ?? "Error del servidor"
            )
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.respuestaInvalida
        }
    }

    // MARK: - Autenticación

    func login(correo: String, password: String) async throws -> RespuestaAuth {
        let body = try JSONSerialization.data(withJSONObject: [
            "email": correo,
            "password": password
        ])

        return try await request(
            path: "api/auth/login",
            method: "POST",
            body: body
        )
    }

    func register(
        nombre: String,
        usuario: String,
        correo: String,
        password: String
    ) async throws -> RespuestaAuth {
        let body = try JSONSerialization.data(withJSONObject: [
            "display_name": nombre,
            "username": usuario,
            "email": correo,
            "password": password
        ])

        return try await request(
            path: "api/auth/register",
            method: "POST",
            body: body
        )
    }

    // MARK: - Publicaciones

    func publicaciones(token: String) async throws -> RespuestaPublicaciones {
        return try await request(
            path: "api/posts",
            token: token
        )
    }

    func crearPublicacion(
        texto: String,
        token: String
    ) async throws -> Publicacion {
        let body = try JSONSerialization.data(withJSONObject: [
            "caption": texto
        ])

        return try await request(
            path: "api/posts",
            method: "POST",
            token: token,
            body: body
        )
    }

    // MARK: - Privacidad

    func obtenerPrivacidad(
        usuario: String,
        token: String
    ) async throws -> PrivacidadResponse {
        return try await request(
            path: "api/users/\(usuario)/",
            token: token
        )
    }

    func cambiarPrivacidad(
        privada: Bool,
        token: String
    ) async throws -> PrivacidadResponse {
        let body = try JSONSerialization.data(withJSONObject: [
            "is_private": privada
        ])

        return try await request(
            path: "api/users/me/privacy",
            method: "PATCH",
            token: token,
            body: body
        )
    }

    // MARK: - Solicitudes de seguimiento

    func solicitudesSeguimiento(
        token: String
    ) async throws -> SolicitudesResponse {
        return try await request(
            path: "api/follow-requests",
            token: token
        )
    }

    func aceptarSolicitud(
        id: String,
        token: String
    ) async throws -> AccionSolicitudResponse {
        return try await request(
            path: "api/follow-requests/\(id)/accept",
            method: "POST",
            token: token
        )
    }

    func rechazarSolicitud(
        id: String,
        token: String
    ) async throws -> AccionSolicitudResponse {
        return try await request(
            path: "api/follow-requests/\(id)/reject",
            method: "POST",
            token: token
        )
    }
}
