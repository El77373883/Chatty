
import SwiftUI

struct ClipsView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 65))
                    .foregroundStyle(ChattyTheme.gradient)

                Text("Chatty Clips")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                Text("Aquí aparecerán los videos verticales.")
                    .foregroundStyle(.white.opacity(0.7))

                Text("Próximamente")
                    .font(.headline)
                    .foregroundStyle(ChattyTheme.blue)
            }
        }
    }
}
