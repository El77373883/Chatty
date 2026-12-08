import SwiftUI
import AVKit

// Portada del perfil: foto, GIF animado o video en bucle y sin sonido
struct PortadaView: View {
    let url: URL?
    @State private var archivo: URL?

    private var esVideo: Bool {
        ["mp4", "mov"].contains(url?.pathExtension.lowercased() ?? "")
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [.purple, .blue, .pink],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if let url {
                    if esVideo {
                        if let archivo {
                            VideoEnBucle(archivo: archivo)
                        }
                    } else {
                        AvatarAnimado(url: url, maxPixel: 700, icono: false)
                    }
                }
            }
            .frame(width: geo.size.width, height: 170)
            .clipped()
        }
        .frame(height: 170)
        .task(id: url) { await descargarVideo() }
    }

    private func descargarVideo() async {
        archivo = nil
        guard esVideo, let url else { return }
        let local = FileManager.default.temporaryDirectory
            .appendingPathComponent("portada-" + url.lastPathComponent)
        if FileManager.default.fileExists(atPath: local.path) {
            archivo = local
            return
        }
        guard let (temporal, respuesta) = try? await URLSession.shared.download(from: url),
              (respuesta as? HTTPURLResponse)?.statusCode == 200 else { return }
        try? FileManager.default.removeItem(at: local)
        try? FileManager.default.moveItem(at: temporal, to: local)
        archivo = local
    }
}

private struct VideoEnBucle: UIViewRepresentable {
    let archivo: URL

    final class Vista: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var repetidor: AVPlayerLooper?
    }

    func makeUIView(context: Context) -> Vista {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        let vista = Vista()
        let reproductor = AVQueuePlayer()
        reproductor.isMuted = true
        vista.repetidor = AVPlayerLooper(player: reproductor, templateItem: AVPlayerItem(url: archivo))
        let capa = vista.layer as? AVPlayerLayer
        capa?.player = reproductor
        capa?.videoGravity = .resizeAspectFill
        reproductor.play()
        return vista
    }

    func updateUIView(_ vista: Vista, context: Context) {}
}

// Reduce un video a 720p para usarlo de portada
func comprimirPortada(_ datos: Data) async throws -> Data {
    let carpeta = FileManager.default.temporaryDirectory
    let entrada = carpeta.appendingPathComponent(UUID().uuidString + ".mov")
    let salida = carpeta.appendingPathComponent(UUID().uuidString + ".mp4")
    defer {
        try? FileManager.default.removeItem(at: entrada)
        try? FileManager.default.removeItem(at: salida)
    }
    try datos.write(to: entrada)
    let recurso = AVURLAsset(url: entrada)
    let segundos = try await recurso.load(.duration).seconds
    guard segundos <= 20 else {
        throw NSError(domain: "Chatty", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "El video de portada puede durar máximo 20 segundos."
        ])
    }
    guard let sesion = AVAssetExportSession(asset: recurso, presetName: AVAssetExportPreset1280x720) else {
        throw NSError(domain: "Chatty", code: 3, userInfo: [
            NSLocalizedDescriptionKey: "No se pudo comprimir el video."
        ])
    }
    sesion.outputURL = salida
    sesion.outputFileType = .mp4
    sesion.shouldOptimizeForNetworkUse = true
    await sesion.export()
    guard sesion.status == .completed else {
        throw NSError(domain: "Chatty", code: 3, userInfo: [
            NSLocalizedDescriptionKey: "No se pudo comprimir el video."
        ])
    }
    return try Data(contentsOf: salida)
}
