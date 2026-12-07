
import SwiftUI

struct DiscoverView: View {
    @State private var busqueda = ""

    private let columnas = [
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3),
        GridItem(.flexible(), spacing: 3)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TextField("Buscar personas y publicaciones", text: $busqueda)
                        .padding()
                        .background(ChattyTheme.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal)

                    Text("Descubre contenido")
                        .font(.title2.bold())
                        .padding(.horizontal)

                    LazyVGrid(columns: columnas, spacing: 3) {
                        ForEach(0..<30, id: \.self) { index in
                            Rectangle()
                                .fill(
                                    index.isMultiple(of: 2)
                                    ? ChattyTheme.purple.opacity(0.35)
                                    : ChattyTheme.blue.opacity(0.35)
                                )
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    Image(systemName: "photo")
                                        .font(.title2)
                                        .foregroundStyle(.white)
                                }
                        }
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Explorar")
        }
    }
}
