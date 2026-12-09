import SwiftUI

private struct PlacaCatalogo: Decodable, Identifiable {
    let id: String
    let name: String
    let price: Int
}

private struct EstadoTienda: Decodable {
    let coins: Int
    let active: String?
    let enabled: Bool
    let owned: [String]
    let catalog: [PlacaCatalogo]
}

// Tienda de placas: compra con monedas, equipa y activa o desactiva tu placa
struct TiendaPlacas: View {
    @EnvironmentObject var store: ChattyStore
    @State private var estado: EstadoTienda?
    @State private var aviso = ""
    @State private var ocupado = false
    @State private var porComprar: PlacaCatalogo?

    var body: some View {
        List {
            if let e = estado {
                Section {
                    HStack {
                        Label("Tus monedas", systemImage: "circle.hexagongrid.fill")
                            .foregroundStyle(.orange)
                        Spacer()
                        Text("\(e.coins)").font(.title3.bold())
                    }
                    Toggle("Mostrar mi placa", isOn: Binding(
                        get: { e.enabled },
                        set: { v in Task { await equipar(activa: nil, mostrar: v) } }
                    ))
                } footer: {
                    Text("La placa aparece detrás de tu nombre cuando te buscan. Puedes apagarla cuando quieras.")
                }

                Section("Placas") {
                    ForEach(e.catalog) { p in
                        tarjeta(p, e)
                    }
                }
            } else if aviso.isEmpty {
                ProgressView().frame(maxWidth: .infinity)
            }

            if !aviso.isEmpty {
                Text(aviso).font(.footnote).foregroundStyle(.red)
            }
        }
        .navigationTitle("Tienda de placas")
        .task { await cargar() }
        .refreshable { await cargar() }
        .confirmationDialog(
            porComprar.map { "¿Comprar \($0.name) por \($0.price) monedas?" } ?? "",
            isPresented: Binding(get: { porComprar != nil }, set: { if !$0 { porComprar = nil } }),
            titleVisibility: .visible
        ) {
            Button("Comprar") {
                if let p = porComprar { Task { await comprar(p) } }
                porComprar = nil
            }
            Button("Cancelar", role: .cancel) { porComprar = nil }
        }
    }

    private func tarjeta(_ p: PlacaCatalogo, _ e: EstadoTienda) -> some View {
        let mia = e.owned.contains(p.id)
        let puesta = e.active == p.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AvatarAnimado(url: store.usuario?.fotoPerfil.flatMap {
                    URL(string: $0, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
                }, maxPixel: 120)
                .frame(width: 46, height: 46)
                .background(Color.gray.opacity(0.2))
                .clipShape(Circle())

                Text(store.usuario?.nombre ?? "Tu nombre").bold()
                Spacer()
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 14).fill(Color(uiColor: .secondarySystemBackground))
                    .overlay(FondoPlaca(id: p.id))
            )

            HStack {
                Text(p.name).font(.subheadline.bold())
                if placaAnimada(p.id) {
                    Text("ANIMADA")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange, in: Capsule())
                }
                Spacer()
                if puesta {
                    Label("Equipada", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)
                } else if mia {
                    Button("Equipar") { Task { await equipar(activa: p.id, mostrar: true) } }
                        .buttonStyle(.borderedProminent)
                        .disabled(ocupado)
                } else {
                    Button { porComprar = p } label: {
                        Label("\(p.price)", systemImage: "circle.hexagongrid.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .disabled(ocupado)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Red

    private func peticion(_ ruta: String, _ metodo: String = "GET", cuerpo: [String: Any]? = nil) -> URLRequest {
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

    private func enviar(_ p: URLRequest) async {
        ocupado = true
        defer { ocupado = false }
        do {
            let (d, r) = try await URLSession.shared.data(for: p)
            let codigo = (r as? HTTPURLResponse)?.statusCode ?? 0
            if (200...201).contains(codigo) {
                estado = try JSONDecoder().decode(EstadoTienda.self, from: d)
                aviso = ""
            } else {
                let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
                aviso = (json?["error"] as? String) ?? "Error \(codigo)."
            }
        } catch {
            aviso = "Sin conexión. Intenta otra vez."
        }
    }

    private func cargar() async { await enviar(peticion("api/shop")) }

    private func comprar(_ p: PlacaCatalogo) async {
        await enviar(peticion("api/shop/buy", "POST", cuerpo: ["id": p.id]))
    }

    private func equipar(activa: String?, mostrar: Bool) async {
        var cuerpo: [String: Any] = ["enabled": mostrar]
        if let activa { cuerpo["id"] = activa }
        await enviar(peticion("api/shop/equip", "PATCH", cuerpo: cuerpo))
    }
}
