import SwiftUI

// Anillo chico con porcentaje al centro, para la tarjeta rosada de Hoy.
struct AnilloPorcentaje: View {
    let progreso: Double
    var color: Color = .white
    var grosor: CGFloat = 9
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.3), lineWidth: grosor)
            Circle()
                .trim(from: 0, to: min(1, progreso))
                .stroke(color, style: StrokeStyle(lineWidth: grosor, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progreso)
            Text("\(Int((progreso * 100).rounded()))%")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(color)
        }
        .padding(grosor / 2)
        .frame(width: 92, height: 92)
    }
}

#Preview {
    AnilloPorcentaje(progreso: 0.7)
        .padding()
        .background(Color.michiPrimario)
    
}
