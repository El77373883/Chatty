
import SwiftUI

struct AuthView: View {
    @EnvironmentObject var store: ChattyStore

    @State private var esRegistro = false
    @State private var nombre = ""
    @State private var usuario = ""
    @State private var correo = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            ZStack {
                ChattyTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        Spacer(minLength: 35)

                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 58))
                            .foregroundStyle(ChattyTheme.gradient)

                        Text("Chatty")
                            .font(.system(size: 38, weight: .bold))

                        Text(esRegistro
                             ? "Crea tu cuenta y comparte tu mundo."
                             : "Conecta con el mundo.")
                            .foregroundStyle(.secondary)

                        VStack(spacing: 14) {
                            if esRegistro {
                                campo("Nombre", texto: $nombre, icono: "person")
                                campo("Nombre de usuario", texto: $usuario, icono: "at")
                            }

                            campo("Correo electrónico", texto: $correo, icono: "envelope")
                                .textInputAutocapitalization(.never)
                                .keyboardType(.emailAddress)

                            HStack {
                                Image(systemName: "lock")
                                    .foregroundStyle(.secondary)

                                SecureField("Contraseña", text: $password)
                            }
                            .padding()
                            .background(ChattyTheme.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        if let error = store.mensajeError {
                            Text(error)
                                .foregroundStyle(.red)
                                .font(.footnote)
                        }

                        Button {
                            Task {
                                if esRegistro {
                                    await store.registrar(
                                        nombre: nombre,
                                        usuario: usuario,
                                        correo: correo,
                                        password: password
                                    )
                                } else {
                                    await store.iniciarSesion(
                                        correo: correo,
                                        password: password
                                    )
                                }
                            }
                        } label: {
                            HStack {
                                if store.cargando {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(esRegistro ? "Crear cuenta" : "Iniciar sesión")
                                        .fontWeight(.bold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .foregroundStyle(.white)
                            .background(ChattyTheme.gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(store.cargando)

                        Button(esRegistro
                               ? "¿Ya tienes cuenta? Inicia sesión"
                               : "¿No tienes cuenta? Regístrate") {
                            esRegistro.toggle()
                            store.mensajeError = nil
                        }
                        .foregroundStyle(ChattyTheme.purple)

                        Spacer(minLength: 30)
                    }
                    .padding(24)
                }
            }
        }
    }

    private func campo(
        _ titulo: String,
        texto: Binding<String>,
        icono: String
    ) -> some View {
        HStack {
            Image(systemName: icono)
                .foregroundStyle(.secondary)

            TextField(titulo, text: texto)
        }
        .padding()
        .background(ChattyTheme.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
