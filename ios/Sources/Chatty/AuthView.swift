
import SwiftUI

struct AuthView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var isRegisterMode = false
    @State private var isSubmitting = false
    @State private var statusMessage: String?

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                    Spacer(minLength: 24)

                    // Ícono superior de burbujas sin recorte
                    ZStack {
                        Image(systemName: "bubble.left.fill")
                            .font(.system(size: 38))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(red: 0.42, green: 0.25, blue: 0.92), Color(red: 0.24, green: 0.56, blue: 0.98)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .offset(x: -14, y: -4)

                        Image(systemName: "bubble.right.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(red: 0.30, green: 0.45, blue: 0.96), Color(red: 0.20, green: 0.72, blue: 0.98)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .offset(x: 16, y: 6)
                    }
                    .frame(height: 64)
                    .padding(.top, 12)

                    VStack(spacing: 8) {
                        Text("Chatty")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(Color.black)

                        Text("Conecta con el mundo.")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(Color(white: 0.45))
                    }

                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            Image(systemName: "envelope")
                                .foregroundStyle(Color(white: 0.50))
                            TextField("Correo electrónico", text: $email)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.emailAddress)
                                .autocorrectionDisabled(true)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 54)
                        .background(Color(white: 0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        HStack(spacing: 12) {
                            Image(systemName: "lock")
                                .foregroundStyle(Color(white: 0.50))
                            SecureField("Contraseña", text: $password)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 54)
                        .background(Color(white: 0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(.top, 8)

                    Button {
                        handleSubmit()
                    } label: {
                        HStack(spacing: 8) {
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(isRegisterMode ? "Crear cuenta" : "Iniciar sesión")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.43, green: 0.24, blue: 0.92), Color(red: 0.25, green: 0.56, blue: 0.98)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isSubmitting)
                    .padding(.top, 4)

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.system(size: 14))
                            .foregroundStyle(Color(red: 0.35, green: 0.25, blue: 0.85))
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        isRegisterMode.toggle()
                        statusMessage = nil
                    } label: {
                        if isRegisterMode {
                            Text("¿Ya tienes cuenta? ")
                                .foregroundStyle(Color(white: 0.35))
                            + Text("Inicia sesión")
                                .foregroundStyle(Color(red: 0.38, green: 0.27, blue: 0.88))
                                .fontWeight(.semibold)
                        } else {
                            Text("¿No tienes cuenta? ")
                                .foregroundStyle(Color(white: 0.35))
                            + Text("Regístrate")
                                .foregroundStyle(Color(red: 0.38, green: 0.27, blue: 0.88))
                                .fontWeight(.semibold)
                        }
                    }
                    .font(.system(size: 15))
                    .padding(.top, 6)

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func handleSubmit() {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty, !password.isEmpty else {
            statusMessage = "Completa tu correo electrónico y contraseña."
            return
        }

        isSubmitting = true
        statusMessage = nil

        // Conecta aquí con ChattyStore / APIClient según tu implementación actual
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            isSubmitting = false
            statusMessage = isRegisterMode
                ? "Listo para registrar a \(trimmedEmail)"
                : "Listo para iniciar sesión con \(trimmedEmail)"
        }
    }
}

#Preview {
    AuthView()
}
