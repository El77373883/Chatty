import SwiftUI

struct SplashView: View {
    @State private var logo = false
    @State private var texto = false
    @State private var autor = false
    @State private var progreso: CGFloat = 0
    @State private var brillo = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.05, green: 0.10, blue: 0.35),
                                    Color(red: 0.10, green: 0.45, blue: 0.95),
                                    Color(red: 0.55, green: 0.25, blue: 0.90)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.18))
                        .frame(width: 190, height: 190)
                        .scaleEffect(brillo ? 1.25 : 0.9)
                        .opacity(brillo ? 0 : 1)
                    Circle()
                        .fill(.white)
                        .frame(width: 130, height: 130)
                        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 58))
                        .foregroundStyle(LinearGradient(colors: [.blue, .purple],
                                                        startPoint: .top, endPoint: .bottom))
                }
                .scaleEffect(logo ? 1 : 0.2)
                .rotationEffect(.degrees(logo ? 0 : -25))
                .opacity(logo ? 1 : 0)

                Text("Chatty")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .offset(y: texto ? 0 : 24)
                    .opacity(texto ? 1 : 0)

                Text("by Adrian")
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(.white.opacity(0.85))
                    .opacity(autor ? 1 : 0)
                    .offset(y: autor ? 0 : 10)

                Spacer()

                VStack(spacing: 10) {
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.25)).frame(width: 160, height: 5)
                        Capsule().fill(.white).frame(width: 160 * progreso, height: 5)
                    }
                    Text("Cargando…")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .opacity(autor ? 1 : 0)
                .padding(.bottom, 60)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.6)) { logo = true }
            withAnimation(.easeOut(duration: 0.6).delay(0.35)) { texto = true }
            withAnimation(.easeOut(duration: 0.6).delay(0.7)) { autor = true }
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(0.5)) { brillo = true }
            withAnimation(.easeInOut(duration: 1.6).delay(0.6)) { progreso = 1 }
        }
    }
}
