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
            if placaAnimada(id) {
                PlacaAnimada(id: id)
            } else {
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


// MARK: - Placas animadas

private let idsAnimadas: Set<String> = [
    "llamas", "llamas_azules", "rayos", "nieve", "matrix_lluvia",
    "aurora_boreal", "estrellas", "ondas", "petalos"
]

func placaAnimada(_ id: String) -> Bool { idsAnimadas.contains(id) }

// Número "al azar" fijo para cada partícula (así no parpadean)
private func azar(_ i: Double, _ s: Double) -> Double {
    let x = sin(i * 127.1 + s * 311.7) * 43758.5453
    return x - floor(x)
}

private func colorFondo(_ r: Double, _ g: Double, _ b: Double) -> Color {
    Color(red: r, green: g, blue: b)
}

private func fondoAnimado(_ id: String) -> [Color] {
    switch id {
    case "llamas": return [colorFondo(0.10, 0, 0), colorFondo(0.45, 0.08, 0)]
    case "llamas_azules": return [colorFondo(0, 0.03, 0.15), colorFondo(0, 0.2, 0.55)]
    case "rayos": return [colorFondo(0.06, 0.02, 0.18), colorFondo(0.22, 0.10, 0.55)]
    case "nieve": return [colorFondo(0.75, 0.90, 1), colorFondo(0.30, 0.55, 0.90)]
    case "matrix_lluvia": return [colorFondo(0, 0.04, 0), colorFondo(0, 0.28, 0.06)]
    case "aurora_boreal": return [colorFondo(0.02, 0.04, 0.14), colorFondo(0.04, 0.20, 0.30)]
    case "estrellas": return [colorFondo(0.03, 0.02, 0.12), colorFondo(0.22, 0.10, 0.48)]
    case "ondas": return [colorFondo(0.30, 0.80, 0.98), colorFondo(0.0, 0.30, 0.70)]
    default: return [colorFondo(1, 0.88, 0.94), colorFondo(0.95, 0.50, 0.70)]
    }
}

struct PlacaAnimada: View {
    let id: String

    var body: some View {
        ZStack {
            LinearGradient(colors: fondoAnimado(id), startPoint: .leading, endPoint: .trailing)
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { linea in
                let t = linea.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    switch id {
                    case "llamas":
                        dibujarFuego(&ctx, size, t, [Color(red: 0.9, green: 0.1, blue: 0),
                                                     Color(red: 1, green: 0.55, blue: 0),
                                                     Color(red: 1, green: 0.95, blue: 0.5)])
                    case "llamas_azules":
                        dibujarFuego(&ctx, size, t, [Color(red: 0.1, green: 0.2, blue: 1),
                                                     Color(red: 0.1, green: 0.7, blue: 1),
                                                     Color(red: 0.85, green: 1, blue: 1)])
                    case "rayos": dibujarRayos(&ctx, size, t)
                    case "nieve": dibujarNieve(&ctx, size, t)
                    case "matrix_lluvia": dibujarMatrix(&ctx, size, t)
                    case "aurora_boreal": dibujarAurora(&ctx, size, t)
                    case "estrellas": dibujarEstrellas(&ctx, size, t)
                    case "ondas": dibujarOndas(&ctx, size, t)
                    default: dibujarPetalos(&ctx, size, t)
                    }
                }
            }
        }
    }
}

private func llama(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, s: CGFloat,
                   balanceo: CGFloat, color: Color, opacidad: Double) {
    var p = Path()
    p.move(to: CGPoint(x: x + balanceo, y: y - s * 1.6))
    p.addQuadCurve(to: CGPoint(x: x + s * 0.55, y: y),
                   control: CGPoint(x: x + s * 0.65 + balanceo * 0.4, y: y - s * 0.7))
    p.addQuadCurve(to: CGPoint(x: x - s * 0.55, y: y),
                   control: CGPoint(x: x, y: y + s * 0.55))
    p.addQuadCurve(to: CGPoint(x: x + balanceo, y: y - s * 1.6),
                   control: CGPoint(x: x - s * 0.65 + balanceo * 0.4, y: y - s * 0.7))
    ctx.fill(p, with: .color(color.opacity(opacidad)))
}

private func dibujarFuego(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double, _ colores: [Color]) {
    ctx.blendMode = .plusLighter
    // Resplandor de fondo en la parte baja
    let brillo = Path(CGRect(x: 0, y: size.height * 0.55, width: size.width, height: size.height * 0.45))
    ctx.fill(brillo, with: .linearGradient(
        Gradient(colors: [.clear, colores[0].opacity(0.45)]),
        startPoint: CGPoint(x: 0, y: size.height * 0.55),
        endPoint: CGPoint(x: 0, y: size.height)))

    for i in 0..<34 {
        let d = Double(i)
        let velocidad = 0.45 + 0.65 * azar(d, 1)
        let vida = (t * velocidad + azar(d, 2)).truncatingRemainder(dividingBy: 1)
        let x = size.width * CGFloat(0.38 + 0.62 * azar(d, 3)) + CGFloat(sin(t * 3 + d)) * size.width * 0.012
        let y = size.height * CGFloat(1.12 - vida * 1.25)
        let tam = size.height * CGFloat((0.55 - 0.42 * vida) * (0.6 + 0.7 * azar(d, 4)))
        let balanceo = CGFloat(sin(t * 6 + d * 1.7)) * tam * 0.25
        let opacidad = (1 - vida) * 0.85

        llama(&ctx, x: x, y: y, s: tam, balanceo: balanceo, color: colores[0], opacidad: opacidad)
        llama(&ctx, x: x, y: y, s: tam * 0.68, balanceo: balanceo * 0.8, color: colores[1], opacidad: opacidad)
        llama(&ctx, x: x, y: y, s: tam * 0.38, balanceo: balanceo * 0.6, color: colores[2], opacidad: opacidad)
    }

    // Chispas que suben
    for i in 0..<14 {
        let d = Double(i) + 100
        let vida = (t * (0.5 + azar(d, 1)) + azar(d, 2)).truncatingRemainder(dividingBy: 1)
        let x = size.width * CGFloat(0.4 + 0.6 * azar(d, 3)) + CGFloat(sin(t * 4 + d)) * 6
        let y = size.height * CGFloat(1 - vida * 1.3)
        let punto = Path(ellipseIn: CGRect(x: x, y: y, width: 2.2, height: 2.2))
        ctx.fill(punto, with: .color(colores[2].opacity((1 - vida) * 0.9)))
    }
}

private func dibujarRayos(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    let ritmo = t * 2.2
    let tick = floor(ritmo)
    let frac = ritmo - tick
    // Destello fuerte, pausa y segundo destello corto
    var luz = 0.0
    if frac < 0.30 { luz = 1 - frac / 0.30 }
    else if frac > 0.45 && frac < 0.60 { luz = 0.6 * (1 - (frac - 0.45) / 0.15) }

    // Nubes de luz de fondo
    ctx.fill(Path(CGRect(origin: .zero, size: size)),
             with: .color(Color(red: 0.6, green: 0.5, blue: 1).opacity(0.25 * luz)))
    guard luz > 0 else { return }

    for rama in 0..<2 {
        var x = size.width * CGFloat(0.55 + 0.4 * azar(tick, Double(rama) + 1))
        var p = Path()
        p.move(to: CGPoint(x: x, y: 0))
        let pasos = 7
        for k in 1...pasos {
            x += CGFloat(azar(tick + Double(rama) * 9, Double(k)) - 0.5) * size.width * 0.14
            p.addLine(to: CGPoint(x: x, y: size.height * CGFloat(k) / CGFloat(pasos)))
        }
        var brillo = ctx
        brillo.addFilter(.blur(radius: 5))
        brillo.stroke(p, with: .color(Color(red: 0.5, green: 0.7, blue: 1).opacity(luz)), lineWidth: 6)
        ctx.stroke(p, with: .color(.white.opacity(luz)), lineWidth: 1.6)
    }
}

private func dibujarNieve(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    for i in 0..<42 {
        let d = Double(i)
        let vida = (t * (0.08 + 0.16 * azar(d, 1)) + azar(d, 2)).truncatingRemainder(dividingBy: 1)
        let x = size.width * CGFloat(0.35 + 0.65 * azar(d, 3)) + CGFloat(sin(t * 0.9 + d)) * 8
        let y = size.height * CGFloat(vida)
        let r = CGFloat(1.2 + 2.6 * azar(d, 4))
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                 with: .color(.white.opacity(0.55 + 0.4 * azar(d, 5))))
    }
}

private func dibujarMatrix(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    let columnas = 16
    for c in 0..<columnas {
        let d = Double(c)
        let x = size.width * CGFloat(0.35 + 0.65 * Double(c) / Double(columnas))
        let velocidad = 0.25 + 0.4 * azar(d, 1)
        let cabeza = (t * velocidad + azar(d, 2)).truncatingRemainder(dividingBy: 1.4)
        for k in 0..<7 {
            let y = (cabeza - Double(k) * 0.12) * Double(size.height) * 1.1
            let alfa = (1 - Double(k) / 7) * 0.9
            let bloque = Path(CGRect(x: x, y: CGFloat(y), width: 3.5, height: 6))
            ctx.fill(bloque, with: .color((k == 0 ? Color.white : Color(red: 0.2, green: 1, blue: 0.4)).opacity(alfa)))
        }
    }
}

private func dibujarAurora(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    var c = ctx
    c.addFilter(.blur(radius: 12))
    let colores: [Color] = [
        Color(red: 0.2, green: 1, blue: 0.6),
        Color(red: 0.2, green: 0.8, blue: 1),
        Color(red: 0.7, green: 0.3, blue: 1)
    ]
    for (k, color) in colores.enumerated() {
        var p = Path()
        let paso = max(size.width / 40, 2)
        var x: CGFloat = 0
        while x <= size.width + paso {
            let fase = Double(x / size.width) * 6 + t * (0.7 + 0.35 * Double(k)) + Double(k) * 1.8
            let y = size.height * (0.30 + 0.20 * CGFloat(k)) + CGFloat(sin(fase)) * size.height * 0.22
            if x == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
            x += paso
        }
        c.stroke(p, with: .color(color.opacity(0.65)), lineWidth: size.height * 0.45)
    }
}

private func dibujarEstrellas(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    for i in 0..<34 {
        let d = Double(i)
        let x = size.width * CGFloat(0.3 + 0.7 * azar(d, 1))
        let y = size.height * CGFloat(azar(d, 2))
        let brillo = 0.25 + 0.75 * abs(sin(t * (0.8 + 1.6 * azar(d, 3)) + d))
        let r = CGFloat(0.9 + 2.2 * azar(d, 4))
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                 with: .color(.white.opacity(brillo)))
        if i % 6 == 0 { // estrellas con destello en cruz
            var cruz = Path()
            cruz.move(to: CGPoint(x: x - r * 3, y: y + r / 2)); cruz.addLine(to: CGPoint(x: x + r * 4, y: y + r / 2))
            cruz.move(to: CGPoint(x: x + r / 2, y: y - r * 3)); cruz.addLine(to: CGPoint(x: x + r / 2, y: y + r * 4))
            ctx.stroke(cruz, with: .color(.white.opacity(brillo * 0.7)), lineWidth: 0.8)
        }
    }
    // Estrella fugaz cada 4 segundos
    let ciclo = (t / 4).truncatingRemainder(dividingBy: 1)
    if ciclo < 0.18 {
        let avance = CGFloat(ciclo / 0.18)
        let inicio = CGPoint(x: size.width * (0.95 - 0.35 * avance), y: size.height * (0.05 + 0.6 * avance))
        let cola = CGPoint(x: inicio.x + 26, y: inicio.y - 14)
        var p = Path(); p.move(to: inicio); p.addLine(to: cola)
        ctx.stroke(p, with: .color(.white.opacity(1 - Double(avance))), lineWidth: 1.8)
    }
}

private func dibujarOndas(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    for k in 0..<3 {
        var p = Path()
        let base = size.height * (0.50 + 0.16 * CGFloat(k))
        p.move(to: CGPoint(x: 0, y: size.height))
        var x: CGFloat = 0
        let paso = max(size.width / 50, 2)
        while x <= size.width + paso {
            let fase = Double(x / size.width) * (7 + Double(k) * 2) + t * (1.2 + 0.5 * Double(k))
            p.addLine(to: CGPoint(x: x, y: base + CGFloat(sin(fase)) * size.height * 0.10))
            x += paso
        }
        p.addLine(to: CGPoint(x: size.width + paso, y: size.height))
        p.closeSubpath()
        ctx.fill(p, with: .color(.white.opacity(0.20 + 0.10 * Double(k))))
    }
}

private func dibujarPetalos(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
    for i in 0..<22 {
        let d = Double(i)
        let vida = (t * (0.10 + 0.14 * azar(d, 1)) + azar(d, 2)).truncatingRemainder(dividingBy: 1)
        let x = size.width * CGFloat(0.3 + 0.7 * azar(d, 3)) + CGFloat(sin(t * 0.8 + d * 2)) * 14
        let y = size.height * CGFloat(vida * 1.2 - 0.1)
        let r = CGFloat(4 + 5 * azar(d, 4))
        var p = ctx
        p.translateBy(x: x, y: y)
        p.rotate(by: .radians(t * (0.6 + azar(d, 5)) + d))
        p.fill(Path(ellipseIn: CGRect(x: -r, y: -r * 0.55, width: r * 2, height: r * 1.1)),
               with: .color(Color(red: 1, green: 0.78 + 0.15 * azar(d, 6), blue: 0.88).opacity(0.9)))
    }
}
