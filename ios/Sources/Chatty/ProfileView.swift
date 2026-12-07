
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var store: ChattyStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // FOTO DE PERFIL
                    Circle()
                        .fill(ChattyTheme.gradient)
                        .frame(width: 105, height: 105)
                        .overlay {
                            Image(systemName: "person.fill")
                                .font(.system(size: 45))
                                .foregroundStyle(.white)
                        }

                    // INFORMACIÓN
                    VStack(spacing: 5) {
                        Text(store.usuario?.nombre ?? "Usuario Chatty")
                            .font(.title2.bold())

                        Text("@\(store.usuario?.usuario ?? "usuario")")
                            .foregroundStyle(.secondary)

                        Text(store.usuario?.correo ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // ESTADÍSTICAS
                    HStack {
                        estadistica(
                            "0",
                            titulo: "Publicaciones"
                        )

                        estadistica(
                            "0",
                            titulo: "Seguidores"
                        )

                        estadistica(
                            "0",
                            titulo: "Siguiendo"
                        )
                    }

                    Button("Editar perfil") {}
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(ChattyTheme.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    // PRIVACIDAD
                    VStack(alignment: .leading, spacing: 15) {
                        Label("Privacidad y seguridad", systemImage: "lock.shield")
                            .font(.headline)

                        Toggle(
                            isOn: Binding(
                                get: { store.cuentaPrivada },
                                set: { nuevoValor in
                                    Task {
                                        await store.cambiarPrivacidad(nuevoValor)
                                    }
                                }
                            )
                        ) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Cuenta privada")
                                    .fontWeight(.semibold)

                                Text(
                                    store.cuentaPrivada
                                    ? "Solo tus seguidores aprobados pueden ver tus publicaciones."
                                    : "Cualquier usuario puede ver tus publicaciones."
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        .disabled(store.cargandoPrivacidad)

                        if store.cargandoPrivacidad {
                            ProgressView("Actualizando privacidad...")
                                .font(.caption)
                        }

                        Divider()

                        HStack {
                            Label(
                                "Solicitudes de seguimiento",
                                systemImage: "person.badge.clock"
                            )
                            .font(.headline)

                            Spacer()

                            Text("\(store.solicitudesSeguimiento.count)")
                                .font(.caption.bold())
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(ChattyTheme.secondaryBackground)
                                .clipShape(Capsule())
                        }

                        if store.solicitudesSeguimiento.isEmpty {
                            Text("No tienes solicitudes pendientes.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 5)
                        } else {
                            ForEach(store.solicitudesSeguimiento) { solicitud in
                                solicitudRow(solicitud)
                            }
                        }

                        Button {
                            Task {
                                await store.cargarSolicitudesSeguimiento()
                            }
                        } label: {
                            Label(
                                "Actualizar solicitudes",
                                systemImage: "arrow.clockwise"
                            )
                            .font(.subheadline.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(ChattyTheme.secondaryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // CONFIGURACIÓN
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

                        Label("Ayuda", systemImage: "questionmark.circle")
                            .padding(.vertical, 10)

                        Label("Acerca de Chatty", systemImage: "info.circle")
                            .padding(.vertical, 10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // CERRAR SESIÓN
                    Button(role: .destructive) {
                        store.cerrarSesion()
                    } label: {
                        Label(
                            "Cerrar sesión",
                            systemImage: "rectangle.portrait.and.arrow.right"
                        )
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                }
                .padding()
            }
            .navigationTitle("Mi perfil")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await store.cargarConfiguracionPrivacidad()
                            await store.cargarSolicitudesSeguimiento()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task {
                await store.cargarConfiguracionPrivacidad()
                await store.cargarSolicitudesSeguimiento()
            }
            .alert(
                "Chatty",
                isPresented: Binding(
                    get: { store.mensajeError != nil },
                    set: { mostrar in
                        if !mostrar {
                            store.mensajeError = nil
                        }
                    }
                )
            ) {
                Button("Aceptar", role: .cancel) {
                    store.mensajeError = nil
                }
            } message: {
                Text(store.mensajeError ?? "")
            }
        }
    }

    // MARK: - Solicitud

    private func solicitudRow(
        _ solicitud: SolicitudSeguimiento
    ) -> some View {
        HStack(spacing: 11) {
            Circle()
                .fill(ChattyTheme.gradient)
                .frame(width: 42, height: 42)
                .overlay {
                    Image(systemName: "person.fill")
                        .foregroundStyle(.white)
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(solicitud.display_name ?? solicitud.username)
                    .font(.subheadline.bold())

                Text("@\(solicitud.username)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 5)

            VStack(spacing: 7) {
                Button {
                    Task {
                        await store.aceptarSolicitud(solicitud)
                    }
                } label: {
                    Text("Aceptar")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.green)
                        .clipShape(Capsule())
                }

                Button {
                    Task {
                        await store.rechazarSolicitud(solicitud)
                    }
                } label: {
                    Text("Rechazar")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.vertical, 7)
    }

    // MARK: - Estadísticas

    private func estadistica(
        _ numero: String,
        titulo: String
    ) -> some View {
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
