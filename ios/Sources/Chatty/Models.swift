
import Foundation

struct Usuario: Codable, Identifiable {
    let id: UUID
    var nombre: String
    var usuario: String
    var correo: String
    var fotoPerfil: String?

    enum CodingKeys: String, CodingKey {
        case id
        case nombre = "display_name"
        case usuario = "username"
        case correo = "email"
        case fotoPerfil = "avatar_url"
    }
}

struct Publicacion: Codable, Identifiable {
    let id: UUID
    var texto: String
    var imagenURL: String?
    var autorNombre: String?
    var autorUsuario: String?
    var fecha: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case texto = "caption"
        case imagenURL = "media_url"
        case autorNombre = "display_name"
        case autorUsuario = "username"
        case fecha = "created_at"
    }
}

struct RespuestaAuth: Codable {
    let token: String
    let user: Usuario
}

struct RespuestaPublicaciones: Codable {
    let posts: [Publicacion]
}
