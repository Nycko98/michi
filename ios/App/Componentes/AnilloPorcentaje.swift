import SwiftUI

/// Anillo con porcentaje al centro: blanco en la tarjeta rosada de Hoy, de color y más grande en Tomas.
struct AnilloPorcentaje: View {
    let progreso: Double
    var color: Color = .white
    var grosor: CGFloat = 9
    var lado: CGFloat = 92
    /// Color del porcentaje; si no se indica, el mismo del anillo.
    var colorTexto: Color?
    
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
                .font(.system(size: lado * 0.22, weight: .black, design: .rounded))
                .foregroundStyle(colorTexto ?? color)
        }
        .padding(grosor / 2)
        .frame(width: lado, height: lado)
    }
}

#Preview {
    AnilloPorcentaje(progreso: 0.7)
        .padding()
        .background(Color.michiPrimario)
    
}
