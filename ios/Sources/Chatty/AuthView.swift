
import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var store: ChattyStore

    @State private var email = ""
    @State private var password = ""
    @State private var nombre = ""
    @State private var usuario = ""
    @State private var isRegisterMode = false

    private var bubbleGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.42, green: 0.25, blue: 0.92),
                Color(red: 0.24, green: 0.56, blue: 0.98)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var secondaryBubbleGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.30, green: 0.45, blue: 0.96),
                Color(red: 0.20, green: 0.72, blue: 0.98)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var buttonGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.43, green: 0.24, blue: 0.92),
                Color(red: 0.25, green: 0.56, blue: 0.98)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    Spacer(minLength: 10)

                    ZStack {
                        bubbleGradient
                            .frame(width: 44, height: 44)
                            .mask(
                                Image(systemName: "bubble.left.fill")
                                    .font(.system(size: 34))
                            )
                            .offset(x: -13, y: -3)

                        secondaryBubbleGradient
                            .frame(width: 40, height: 40)
                            .mask(
                                Image(systemName: "bubble.right.fill")
                                    .font(.system(size: 30))
                            )
                            .offset(x: 15, y: 5)
                    }
                    .frame(height: 56)

                    VStack(spacing: 6) {
                        Text("Chatty")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(.black)

                        Text("Conecta con el mundo.")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(Color(white: 0.45))
                    }

                    VStack(spacing: 12) {
                        if isRegisterMode {
                            HStack(spacing: 12) {
                                Image(systemName: "person")
                                    .foregroundColor(Color(white: 0.50))
                                TextField("Nombre completo", text: $nombre)
                                    .autocorrectionDisabled(true)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 50)
                            .background(Color(white: 0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            HStack(spacing: 12) {
                                Image(systemName: "at")
                                    .foregroundColor(Color(white: 0.50))
                                TextField("Usuario", text: $usuario)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled(true)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 50)
                            .background(Color(white: 0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        HStack(spacing: 12) {
                            Image(systemName: "envelope")
                                .foregroundColor(Color(white: 0.50))
                            TextField("Correo electrónico", text: $email)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.emailAddress)
                                .autocorrectionDisabled(true)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                        .background(Color(white: 0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        HStack(spacing: 12) {
                            Image(systemName: "lock")
                                .foregroundColor(Color(white: 0.50))
                            SecureField("Contraseña", text: $password)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                        .background(Color(white: 0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(.top, 4)

                    Button {
                        Task {
                            await enviarFormulario()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if store.cargando {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(isRegisterMode ? "Crear cuenta" : "Iniciar sesión")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(buttonGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(store.cargando)
                    .padding(.top, 4)

                    if let error = store.mensajeError, !error.isEmpty {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        isRegisterMode.toggle()
                        store.mensajeError = nil
                    } label: {
                        if isRegisterMode {
                            Text("¿Ya tienes cuenta? ")
                                .foregroundColor(Color(white: 0.35))
                            + Text("Inicia sesión")
                                .foregroundColor(Color(red: 0.38, green: 0.27, blue: 0.88))
                                .fontWeight(.semibold)
                        } else {
                            Text("¿No tienes cuenta? ")
                                .foregroundColor(Color(white: 0.35))
                            + Text("Regístrate")
                                .foregroundColor(Color(red: 0.38, green: 0.27, blue: 0.88))
                                .fontWeight(.semibold)
                        }
                    }
                    .font(.system(size: 15))
                    .padding(.top, 4)

                    Spacer(minLength: 10)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func enviarFormulario() async {
        let correoLimpio = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !correoLimpio.isEmpty, !password.isEmpty else {
            store.mensajeError = "Completa tu correo electrónico y contraseña."
            return
        }

        if isRegisterMode {
            let nombreLimpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
            let usuarioLimpio = usuario.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !nombreLimpio.isEmpty, !usuarioLimpio.isEmpty else {
                store.mensajeError = "Completa tu nombre y usuario."
                return
            }
            await store.registrar(
                nombre: nombreLimpio,
                usuario: usuarioLimpio,
                correo: correoLimpio,
                password: password
            )
        } else {
            await store.iniciarSesion(
                correo: correoLimpio,
                password: password
            )
        }
    }
}
