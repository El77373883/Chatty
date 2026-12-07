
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

final class APIClient {
    static let shared = APIClient()
    private init() {}

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private func request<T: Decodable>(
        path: String,
        method: String = "GET",
        token: String? = nil,
        body: Data? = nil
    ) async throws -> T {
        let url = AppConfig.apiBaseURL.appendingPathComponent(path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw APIError.respuestaInvalida
        }

        guard (200...299).contains(http.statusCode) else {
            let mensaje = String(data: data, encoding: .utf8) ?? "Error del servidor"
            throw APIError.servidor(mensaje)
        }

        return try decoder.decode(T.self, from: data)
    }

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

    func publicaciones(token: String) async throws -> RespuestaPublicaciones {
        return try await request(
            path: "api/posts",
            token: token
        )
    }

    func crearPublicacion(texto: String, token: String) async throws -> Publicacion {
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
}
