
import SwiftUI

struct CreatePostView: View {
    @EnvironmentObject var store: ChattyStore
    @State private var texto = ""
    @State private var publicado = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Crear publicación")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)

                TextEditor(text: $texto)
                    .frame(minHeight: 180)
                    .padding(8)
                    .background(ChattyTheme.secondaryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                    .overlay(alignment: .topLeading) {
                        if texto.isEmpty {
                            Text("¿Qué quieres compartir?")
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }

                Button {
                    Task {
                        await store.publicar(texto: texto)
                        if store.mensajeError == nil {
                            texto = ""
                            publicado = true
                        }
                    }
                } label: {
                    Text("Publicar")
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(ChattyTheme.gradient)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding()
            .navigationTitle("Nueva publicación")
            .alert("Publicación enviada", isPresented: $publicado) {
                Button("Aceptar", role: .cancel) {}
            }
        }
    }
}
