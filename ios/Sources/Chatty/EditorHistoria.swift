import SwiftUI
import CoreImage

struct Borrador: Identifiable {
    let id = UUID()
    let foto: UIImage
}

struct EditorHistoria: View {
    let foto: UIImage
    let cancelar: () -> Void
    let compartir: (Data) -> Void

    @State private var texto = ""
    @State private var color = Color.white
    @State private var filtro = ""
    @State private var posicion = CGSize.zero
    @GestureState private var arrastre = CGSize.zero
    @State private var ancho: CGFloat = 300

    private let filtros = [
        ("Normal", ""), ("Noir", "CIPhotoEffectNoir"),
        ("Cromo", "CIPhotoEffectChrome"), ("Sepia", "CISepiaTone")
    ]

    private var filtrada: UIImage {
        guard !filtro.isEmpty,
              let entrada = CIImage(image: foto),
              let efecto = CIFilter(name: filtro) else { return foto }
        efecto.setValue(entrada, forKey: kCIInputImageKey)
        guard let salida = efecto.outputImage,
              let cg = CIContext().createCGImage(salida, from: salida.extent) else { return foto }
        return UIImage(cgImage: cg, scale: foto.scale, orientation: foto.imageOrientation)
    }

    private func lienzo(_ w: CGFloat) -> some View {
        let alto = w * foto.size.height / max(foto.size.width, 1)
        return ZStack {
            Image(uiImage: filtrada).resizable()
            Text(texto)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .foregroundColor(color)
                .shadow(radius: 3)
                .offset(x: posicion.width + arrastre.width,
                        y: posicion.height + arrastre.height)
        }
        .frame(width: w, height: alto)
        .clipped()
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Button("Cancelar", action: cancelar)
                Spacer()
                Button("Compartir") { exportar() }
                    .buttonStyle(.borderedProminent)
            }

            GeometryReader { geo in
                let w = min(geo.size.width,
                            geo.size.height * foto.size.width / max(foto.size.height, 1))
                lienzo(w)
                    .gesture(
                        DragGesture()
                            .updating($arrastre) { v, estado, _ in estado = v.translation }
                            .onEnded { v in
                                posicion.width += v.translation.width
                                posicion.height += v.translation.height
                            }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear { ancho = w }
                    .onChange(of: w) { ancho = $0 }
            }

            HStack {
                TextField("Escribe y arrastra el texto", text: $texto)
                    .textFieldStyle(.roundedBorder)
                ColorPicker("Color", selection: $color).labelsHidden()
            }

            Picker("Filtro", selection: $filtro) {
                ForEach(filtros, id: \.1) { Text($0.0).tag($0.1) }
            }
            .pickerStyle(.segmented)
        }
        .padding()
    }

    @MainActor private func exportar() {
        let dibujo = ImageRenderer(content: lienzo(ancho))
        // Máximo 2048 px de ancho para que no pese demasiado
        dibujo.scale = min(foto.size.width * foto.scale, 2048) / max(ancho, 1)
        if let jpg = dibujo.uiImage?.jpegData(compressionQuality: 0.85) {
            compartir(jpg)
        }
    }
}
