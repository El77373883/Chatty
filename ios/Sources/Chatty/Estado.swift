import SwiftUI

// MARK: - Utilidades compartidas

private let formatoConFracciones: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()
private let formatoSimple = ISO8601DateFormatter()

func fechaISO(_ texto: String?) -> Date? {
    guard let texto else { return nil }
    return formatoConFracciones.date(from: texto) ?? formatoSimple.date(from: texto)
}

func crearPeticion(_ ruta: String, _ metodo: String = "GET", cuerpo: [String: Any]? = nil) -> URLRequest {
    var url = AppConfig.apiBaseURL
    for parte in ruta.split(separator: "/") { url = url.appendingPathComponent(String(parte)) }
    var p = URLRequest(url: url)
    p.httpMethod = metodo
    let token = UserDefaults.standard.string(forKey: "chatty_token") ?? ""
    p.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    if let cuerpo {
        p.setValue("application/json", forHTTPHeaderField: "Content-Type")
        p.httpBody = try? JSONSerialization.data(withJSONObject: cuerpo)
    }
    return p
}

// MARK: - Presencia (en línea, ocupado, ausente, personalizado, última vez)

struct Presencia {
    var online: Bool
    var estado: String
    var texto: String?
    var ultimaVez: String?

    init(online: Bool?, estado: String?, texto: String?, ultimaVez: String?) {
        self.online = online ?? false
        self.estado = estado ?? "disponible"
        self.texto = texto
        self.ultimaVez = ultimaVez
    }

    var color: Color {
        guard online else { return .gray }
        switch estado {
        case "ocupado": return .red
        case "ausente": return .orange
        case "personalizado": return .purple
        default: return .green
        }
    }

    var etiqueta: String {
        if online {
            switch estado {
            case "ocupado": return "Ocupado"
            case "ausente": return "Ausente"
            case "personalizado":
                if let t = texto, !t.isEmpty { return t }
                return "En línea"
            default: return "En línea"
            }
        }
        if let ultima = textoUltimaVez(ultimaVez) { return "Últ. vez \(ultima)" }
        return "Desconectado"
    }
}

func textoUltimaVez(_ iso: String?) -> String? {
    guard let fecha = fechaISO(iso) else { return nil }
    let hora = DateFormatter()
    hora.locale = Locale(identifier: "es_MX")
    hora.dateFormat = "h:mm a"
    let h = hora.string(from: fecha)
    if Calendar.current.isDateInToday(fecha) { return "hoy a las \(h)" }
    if Calendar.current.isDateInYesterday(fecha) { return "ayer a las \(h)" }
    let dia = DateFormatter()
    dia.locale = Locale(identifier: "es_MX")
    dia.dateFormat = "d MMM"
    return "el \(dia.string(from: fecha)) a las \(h)"
}

// Avisa al servidor que sigues conectado
enum ServicioPresencia {
    static func ping() async {
        _ = try? await URLSession.shared.data(for: crearPeticion("api/presence/ping", "POST"))
    }
}

// MARK: - Editor de "Mi estado" (va en Ajustes)

struct EstadoPresenciaEditor: View {
    @State private var estado = "disponible"
    @State private var texto = ""
    @State private var aviso = ""
    @State private var guardando = false

    private let opciones: [(String, String, Color)] = [
        ("disponible", "En línea", Color.green),
        ("ocupado", "Ocupado", Color.red),
        ("ausente", "Ausente", Color.orange),
        ("personalizado", "Personalizado", Color.purple)
    ]

    var body: some View {
        Group {
            ForEach(opciones, id: \.0) { op in
                Button { estado = op.0 } label: {
                    HStack {
                        Circle().fill(op.2).frame(width: 12, height: 12)
                        Text(op.1).foregroundStyle(.primary)
                        Spacer()
                        if estado == op.0 {
                            Image(systemName: "checkmark").foregroundStyle(.purple)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            if estado == "personalizado" {
                TextField("Ej. En el gym 💪", text: $texto)
            }

            Button(guardando ? "Guardando…" : "Guardar estado") {
                Task { await guardar() }
            }
            .disabled(guardando || (estado == "personalizado" && texto.trimmingCharacters(in: .whitespaces).isEmpty))

            if !aviso.isEmpty {
                Text(aviso).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .task { await cargar() }
    }

    private func cargar() async {
        guard let (d, _) = try? await URLSession.shared.data(for: crearPeticion("api/presence/me")),
              let json = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
        estado = (json["status"] as? String) ?? "disponible"
        texto = (json["text"] as? String) ?? ""
    }

    private func guardar() async {
        guardando = true
        defer { guardando = false }
        var cuerpo: [String: Any] = ["status": estado]
        if estado == "personalizado" { cuerpo["text"] = texto }
        do {
            let (d, r) = try await URLSession.shared.data(for: crearPeticion("api/presence/status", "PATCH", cuerpo: cuerpo))
            if (r as? HTTPURLResponse)?.statusCode == 200 {
                aviso = "Estado guardado ✓"
            } else {
                let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
                aviso = (json?["error"] as? String) ?? "No se pudo guardar."
            }
        } catch {
            aviso = "Sin conexión."
        }
    }
}
