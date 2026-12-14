import SwiftUI

/// Fondo de la app: color base + manchas de color difuminadas, como en los mockup.
struct FondoMichi: View {
    var body: some View {
        ZStack {
            Color.michiFondo
            Circle().fill(Color.michiPrimario.opacity(0.35))
                .frame(width: 320).blur(radius: 90)
                .offset(x: -120, y: -300)
            Circle().fill(Color(hex: 0xFFD9C7).opacity(0.6))
                .frame(width: 280).blur(radius: 90)
                .offset(x: 150, y: -120)
            Circle().fill(Color(hex: 0xE8D2FF).opacity(0.55))
                .frame(width: 340).blur(radius: 100)
                .offset(x: 80, y: 320)
        }
        .ignoresSafeArea()
    }
}

#Preview { FondoMichi() }
