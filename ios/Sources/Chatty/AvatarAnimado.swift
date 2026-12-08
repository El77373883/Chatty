import SwiftUI
import ImageIO

// Decodifica fotos y GIF fuera del hilo principal
private enum DecodificadorImagen {
    static let memoria = NSCache<NSString, UIImage>()

    static func decodificar(_ datos: Data, maxPixel: Int) -> UIImage? {
        guard let fuente = CGImageSourceCreateWithData(datos as CFData, nil) else {
            return UIImage(data: datos)
        }
        let total = CGImageSourceGetCount(fuente)
        guard total > 1 else { return UIImage(data: datos) }

        let opciones = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary
        var cuadros: [UIImage] = []
        var duracion = 0.0

        // Máximo 80 cuadros para no llenar la memoria
        for i in 0..<min(total, 80) {
            let cg = CGImageSourceCreateThumbnailAtIndex(fuente, i, opciones)
                ?? CGImageSourceCreateImageAtIndex(fuente, i, nil)
            guard let cg else { continue }
            let info = CGImageSourceCopyPropertiesAtIndex(fuente, i, nil) as? [CFString: Any]
            let datosGif = info?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let pausa = datosGif?[kCGImagePropertyGIFDelayTime] as? Double ?? 0.1
            duracion += max(pausa, 0.02)
            cuadros.append(UIImage(cgImage: cg))
        }

        if cuadros.count > 1,
           let animada = UIImage.animatedImage(with: cuadros, duration: duracion) {
            return animada
        }
        return cuadros.first ?? UIImage(data: datos)
    }
}

// Muestra fotos normales y GIF animados.
// Si algo falla, escribe el motivo en pantalla en vez de quedarse vacío.
struct AvatarAnimado: View {
    let url: URL?
    var maxPixel: Int = 400
    var icono: Bool = true
    @State private var imagen: UIImage?
    @State private var fallo = ""

    private var esGif: Bool { url?.pathExtension.lowercased() == "gif" }

    // Fotos normales (y GIF que fallen): carga estándar de iOS
    @ViewBuilder private var respaldo: some View {
        AsyncImage(url: url) { fase in
            if let imagen = fase.image {
                imagen.resizable().scaledToFill()
            } else if icono {
                Image(systemName: "person.circle.fill")
                    .resizable()
                    .foregroundStyle(.gray)
            }
        }
    }

    var body: some View {
        ZStack {
            if let imagen {
                VistaImagen(imagen: imagen)
            } else if !esGif || !fallo.isEmpty {
                respaldo
            } else if icono {
                Image(systemName: "person.circle.fill")
                    .resizable()
                    .foregroundStyle(.gray)
            }
            if !fallo.isEmpty {
                Text(fallo)
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(8)
            }
        }
        .task(id: url) { await cargar() }
    }

    private func cargar() async {
        fallo = ""
        // Solo los GIF necesitan el decodificador propio
        guard let url, esGif else {
            imagen = nil
            return
        }
        let clave = "\(url.absoluteString)#\(maxPixel)" as NSString

        // Si ya se mostró antes, aparece al instante
        if let guardada = DecodificadorImagen.memoria.object(forKey: clave) {
            imagen = guardada
            return
        }
        imagen = nil

        do {
            let (datos, respuesta) = try await URLSession.shared.data(from: url)
            let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
            guard codigo == 200 else {
                fallo = "Error \(codigo) al pedir la imagen"
                return
            }
            let limite = maxPixel
            let resultado = await Task.detached(priority: .userInitiated) {
                DecodificadorImagen.decodificar(datos, maxPixel: limite)
            }.value
            guard let resultado else {
                fallo = "No se pudo leer la imagen (\(datos.count) bytes)"
                return
            }
            DecodificadorImagen.memoria.setObject(resultado, forKey: clave)
            imagen = resultado
        } catch {
            if !Task.isCancelled {
                fallo = "Sin conexión: \(error.localizedDescription)"
            }
        }
    }
}

private struct VistaImagen: UIViewRepresentable {
    let imagen: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let vista = UIImageView()
        vista.contentMode = .scaleAspectFill
        vista.clipsToBounds = true
        vista.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        vista.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return vista
    }

    func updateUIView(_ vista: UIImageView, context: Context) {
        vista.image = imagen
    }
}
