import SwiftUI

// Palomita azul de cuenta verificada (como Facebook)
struct InsigniaVerificado: View {
    var tamano: CGFloat = 18
    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: tamano))
            .foregroundStyle(Color(red: 0.09, green: 0.47, blue: 0.95))
            .accessibilityLabel("Cuenta verificada")
    }
}

// Etiqueta "Admin"
struct EtiquetaAdmin: View {
    var body: some View {
        Text("ADMIN")
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                LinearGradient(colors: [.blue, .purple], startPoint: .leading, endPoint: .trailing),
                in: Capsule()
            )
    }
}
