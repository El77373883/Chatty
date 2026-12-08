import SwiftUI

// Estilos de placa de nombre (diseños propios de Chatty)
private struct EstiloPlaca {
    let colores: [Color]
    let simbolo: String
}

private func estilo(_ id: String) -> EstiloPlaca {
    switch id {
    case "atardecer": return .init(colores: [.yellow, .orange, .pink, .purple], simbolo: "sun.max.fill")
    case "oceano": return .init(colores: [.cyan, .blue, .indigo], simbolo: "water.waves")
    case "sakura": return .init(colores: [Color(red: 1, green: 0.85, blue: 0.92), .pink, Color(red: 0.8, green: 0.3, blue: 0.55)], simbolo: "camera.macro")
    case "neon": return .init(colores: [.cyan, .purple, Color(red: 1, green: 0.1, blue: 0.7)], simbolo: "bolt.fill")
    case "fuego": return .init(colores: [.yellow, .orange, .red, Color(red: 0.5, green: 0, blue: 0)], simbolo: "flame.fill")
    case "hielo": return .init(colores: [.white, Color(red: 0.7, green: 0.9, blue: 1), .cyan, .blue], simbolo: "snowflake")
    case "galaxia": return .init(colores: [Color(red: 0.4, green: 0.3, blue: 0.9), .purple, Color(red: 0.05, green: 0.02, blue: 0.2)], simbolo: "star.fill")
    case "matrix": return .init(colores: [Color(red: 0.4, green: 1, blue: 0.5), Color(red: 0, green: 0.5, blue: 0.15), .black], simbolo: "chevron.left.forwardslash.chevron.right")
    case "oro": return .init(colores: [Color(red: 1, green: 0.95, blue: 0.6), .yellow, .orange, Color(red: 0.55, green: 0.35, blue: 0.05)], simbolo: "crown.fill")
    default: return .init(colores: [Color(red: 0.4, green: 1, blue: 0.8), .teal, .blue, .purple], simbolo: "sparkles")
    }
}

// Fondo decorativo que se desvanece de izquierda a derecha
struct FondoPlaca: View {
    let id: String

    var body: some View {
        let e = estilo(id)
        ZStack {
            LinearGradient(colors: e.colores, startPoint: .leading, endPoint: .trailing)
                .opacity(0.9)

            GeometryReader { geo in
                ZStack {
                    adorno(e.simbolo, 40, x: 0.90, y: 0.30, giro: -15, geo: geo)
                    adorno(e.simbolo, 24, x: 0.74, y: 0.72, giro: 20, geo: geo)
                    adorno(e.simbolo, 18, x: 0.62, y: 0.25, giro: 35, geo: geo)
                    adorno(e.simbolo, 30, x: 0.80, y: 0.85, giro: -30, geo: geo)
                    adorno(e.simbolo, 14, x: 0.96, y: 0.80, giro: 10, geo: geo)
                }
            }
        }
        .mask(
            LinearGradient(stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .clear, location: 0.30),
                .init(color: .black, location: 0.95)
            ], startPoint: .leading, endPoint: .trailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func adorno(_ simbolo: String, _ tam: CGFloat, x: CGFloat, y: CGFloat,
                        giro: Double, geo: GeometryProxy) -> some View {
        Image(systemName: simbolo)
            .font(.system(size: tam))
            .foregroundStyle(.white.opacity(0.45))
            .rotationEffect(.degrees(giro))
            .position(x: geo.size.width * x, y: geo.size.height * y)
    }
}
