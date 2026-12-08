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
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                let w = min(geo.size.width,
                            geo.size.height * foto.size.width / max(foto.size.height, 1))
                lienzo(w)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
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
            .padding(.horizontal, 8)
        }
        .safeAreaInset(edge: .top) {
            HStack {
                Button(action: cancelar) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.45), in: Circle())
                }
                Spacer()
                Button { exportar() } label: {
                    Text("Compartir")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(colors: [.blue, .purple],
                                           startPoint: .leading, endPoint: .trailing),
                            in: Capsule()
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    TextField("Escribe y arrastra el texto", text: $texto)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.15), in: Capsule())
                        .foregroundStyle(.white)
                        .tint(.white)
                    ColorPicker("Color", selection: $color).labelsHidden()
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filtros, id: \.1) { f in
                            Button { filtro = f.1 } label: {
                                Text(f.0)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(filtro == f.1 ? .black : .white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(filtro == f.1 ? Color.white : Color.white.opacity(0.18),
                                                in: Capsule())
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.black.opacity(0.01))
        }
        .preferredColorScheme(.dark)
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
