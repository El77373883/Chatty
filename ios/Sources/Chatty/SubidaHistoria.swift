import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import AVFoundation

struct SubidaHistoria: View {
    @Binding var seleccion: PhotosPickerItem?
    @State private var mensaje = ""
    @State private var borrador: Borrador?

    var body: some View {
        AnimacionSubida(mensaje: mensaje)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal)
            .task(id: seleccion) {
                guard let item = seleccion else { return }
                mensaje = ""
                // Las fotos pasan primero por el editor
                if !item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }),
                   let datos = try? await item.loadTransferable(type: Data.self),
                   let foto = UIImage(data: datos) {
                    borrador = Borrador(foto: foto)
                } else {
                    await publicar(item, editada: nil)
                }
            }
            .fullScreenCover(item: $borrador) { b in
                EditorHistoria(
                    foto: b.foto,
                    cancelar: {
                        borrador = nil
                        seleccion = nil
                    },
                    compartir: { jpg in
                        borrador = nil
                        guard let item = seleccion else { return }
                        Task { await publicar(item, editada: jpg) }
                    }
                )
            }
    }

    private func publicar(_ item: PhotosPickerItem, editada: Data?) async {
        mensaje = "Subiendo historia..."
        do {
            try await subir(item, editada: editada)
            mensaje = "Historia publicada"
        } catch {
            mensaje = "Error: \(error.localizedDescription)"
        }
        seleccion = nil
    }

    private func subir(_ item: PhotosPickerItem, editada: Data?) async throws {
        guard let token = UserDefaults.standard.string(forKey: "chatty_token") else {
            throw fallo("Inicia sesión otra vez.")
        }
        var original = editada
        if original == nil {
            original = try await item.loadTransferable(type: Data.self)
        }
        guard var datos = original else {
            throw fallo("No se pudo leer el archivo.")
        }

        var nombre = "historia.jpg"
        var tipo = "image/jpeg"

        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            let esMP4 = item.supportedContentTypes.contains { $0.conforms(to: .mpeg4Movie) }
            nombre = esMP4 ? "historia.mp4" : "historia.mov"
            tipo = esMP4 ? "video/mp4" : "video/quicktime"
            datos = try await comprimir(datos, nombre: nombre)
            nombre = "historia.mp4"
            tipo = "video/mp4"
        } else {
            guard let jpg = UIImage(data: datos)?.jpegData(compressionQuality: 0.8) else {
                throw fallo("No se pudo convertir la foto.")
            }
            datos = jpg
        }

        // 1. Subir el archivo (campo "file")
        let limite = UUID().uuidString
        var cuerpo = Data()
        cuerpo.append(Data("--\(limite)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(nombre)\"\r\nContent-Type: \(tipo)\r\n\r\n".utf8))
        cuerpo.append(datos)
        cuerpo.append(Data("\r\n--\(limite)--\r\n".utf8))

        let respuesta = try await enviar(
            "api/media",
            token: token,
            tipo: "multipart/form-data; boundary=\(limite)",
            cuerpo: cuerpo
        )

        guard let json = try JSONSerialization.jsonObject(with: respuesta) as? [String: Any],
              let url = json["url"] as? String else {
            throw fallo("El servidor no devolvió la dirección del archivo.")
        }

        // 2. Crear la historia
        _ = try await enviar(
            "api/stories",
            token: token,
            tipo: "application/json",
            cuerpo: try JSONSerialization.data(withJSONObject: ["media_url": url])
        )
    }

    // Reduce el video a 720p para que suba y cargue más rápido
    private func comprimir(_ datos: Data, nombre: String) async throws -> Data {
        let carpeta = FileManager.default.temporaryDirectory
        let entrada = carpeta.appendingPathComponent(UUID().uuidString + "-" + nombre)
        let salida = carpeta.appendingPathComponent(UUID().uuidString + ".mp4")
        defer {
            try? FileManager.default.removeItem(at: entrada)
            try? FileManager.default.removeItem(at: salida)
        }
        try datos.write(to: entrada)
        guard let sesion = AVAssetExportSession(
            asset: AVURLAsset(url: entrada),
            presetName: AVAssetExportPreset1280x720
        ) else {
            throw fallo("No se pudo comprimir el video.")
        }
        sesion.outputURL = salida
        sesion.outputFileType = .mp4
        sesion.shouldOptimizeForNetworkUse = true
        await sesion.export()
        guard sesion.status == .completed else {
            throw fallo("No se pudo comprimir el video.")
        }
        return try Data(contentsOf: salida)
    }

    private func enviar(_ ruta: String, token: String, tipo: String, cuerpo: Data) async throws -> Data {
        var peticion = URLRequest(url: AppConfig.apiBaseURL.appendingPathComponent(ruta))
        peticion.httpMethod = "POST"
        peticion.timeoutInterval = 120
        peticion.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        peticion.setValue(tipo, forHTTPHeaderField: "Content-Type")

        let (datos, respuesta) = try await URLSession.shared.upload(for: peticion, from: cuerpo)
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0

        guard (200..<300).contains(codigo) else {
            let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any]
            let detalle = json?["error"] as? String ?? "sin detalle"
            throw fallo("\(ruta) respondió \(codigo): \(detalle)")
        }
        return datos
    }

    private func fallo(_ texto: String) -> NSError {
        NSError(domain: "Chatty", code: 1, userInfo: [NSLocalizedDescriptionKey: texto])
    }
}
