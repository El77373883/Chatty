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
            imagen = nil
            guard let url,
                  let (datos, _) = try? await URLSession.shared.data(from: url) else { return }
            imagen = decodificar(datos)
        }
    }

    private func decodificar(_ datos: Data) -> UIImage? {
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

        // Máximo 100 cuadros para no llenar la memoria
        for i in 0..<min(total, 100) {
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
