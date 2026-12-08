import SwiftUI
import ImageIO

// Muestra fotos normales y GIF animados
struct AvatarAnimado: View {
    let url: URL?
    var maxPixel: Int = 400
    var icono: Bool = true
    @State private var imagen: UIImage?

    var body: some View {
        Group {
            if let imagen {
                VistaImagen(imagen: imagen)
            } else {
                if icono {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .foregroundStyle(.gray)
                }
            }
        }
        .task(id: url) {
            guard let url else { imagen = nil; return }
            let clave = "\(url.absoluteString)#\(maxPixel)" as NSString

            // Si ya se mostró antes, aparece al instante
            if let guardada = AvatarAnimado.memoria.object(forKey: clave) {
                imagen = guardada
                return
            }
            imagen = nil

            guard let (datos, _) = try? await URLSession.shared.data(from: url) else { return }
            let limite = maxPixel
            // Decodificar fuera del hilo principal para no congelar la pantalla
            let resultado = await Task.detached(priority: .userInitiated) {
                AvatarAnimado.decodificar(datos, maxPixel: limite)
            }.value
            if let resultado {
                AvatarAnimado.memoria.setObject(resultado, forKey: clave)
                imagen = resultado
            }
        }
    }

    private static let memoria = NSCache<NSString, UIImage>()

    private static func decodificar(_ datos: Data, maxPixel: Int) -> UIImage? {
        guard let fuente = CGImageSourceCreateWithData(datos as CFData, nil) else { return nil }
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
            guard let cg = CGImageSourceCreateThumbnailAtIndex(fuente, i, opciones) else { continue }
            let info = CGImageSourceCopyPropertiesAtIndex(fuente, i, nil) as? [CFString: Any]
            let datosGif = info?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let pausa = datosGif?[kCGImagePropertyGIFDelayTime] as? Double ?? 0.1
            duracion += max(pausa, 0.02)
            cuadros.append(UIImage(cgImage: cg))
        }
        return UIImage.animatedImage(with: cuadros, duration: duracion)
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
