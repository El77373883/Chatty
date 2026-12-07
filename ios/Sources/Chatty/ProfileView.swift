
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var store: ChattyStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Circle()
                        .fill(ChattyTheme.gradient)
                        .frame(width: 105, height: 105)
                        .overlay {
                            Image(systemName: "person.fill")
                                .font(.system(size: 45))
                                .foregroundStyle(.white)
                        }

                    VStack(spacing: 5) {
                        Text(store.usuario?.nombre ?? "Usuario Chatty")
                            .font(.title2.bold())

                        Text("@\(store.usuario?.usuario ?? "usuario")")
                            .foregroundStyle(.secondary)

                        Text(store.usuario?.correo ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        estadistica("0", titulo: "Publicaciones")
                        estadistica("0", titulo: "Seguidores")
                        estadistica("0", titulo: "Siguiendo")
                    }

                    Button("Editar perfil") {}
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(ChattyTheme.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 0) {
                        Text("Configuración")
                            .font(.headline)
                            .padding(.bottom, 12)

                        Picker(
                            "Apariencia",
                            selection: Binding(
                                get: { store.tema },
                                set: { store.cambiarTema($0) }
                            )
                        ) {
                            Text("Sistema").tag("Sistema")
                            Text("Claro").tag("Claro")
                            Text("Oscuro").tag("Oscuro")
                        }
                        .pickerStyle(.segmented)

                        Divider().padding(.vertical, 15)

                        Label("Privacidad y seguridad", systemImage: "lock.shield")
                            .padding(.vertical, 10)

                        Label("Ayuda", systemImage: "questionmark.circle")
                            .padding(.vertical, 10)

                        Label("Acerca de Chatty", systemImage: "info.circle")
                            .padding(.vertical, 10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button(role: .destructive) {
                        store.cerrarSesion()
                    } label: {
                        Label("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right")
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                .padding()
            }
            .navigationTitle("Mi perfil")
        }
    }

    private func estadistica(_ numero: String, titulo: String) -> some View {
        VStack(spacing: 5) {
            Text(numero)
                .font(.title3.bold())

            Text(titulo)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
