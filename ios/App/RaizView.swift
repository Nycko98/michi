import SwiftUI

/// Pantalla raíz de la app: las 5 pestañas.
struct RaizView: View {
    enum Pestana: Hashable { case hoy, tomas, panales, sueno, mas }
    @State private var pestana: Pestana = .hoy
    
    var body: some View {
        TabView(selection: $pestana) {
            HoyView()
                .tabItem { Label("Hoy", systemImage: "house") }
                .tag(Pestana.hoy)
            
            TomasView()
                .tabItem { Label("Tomas", systemImage: "waterbottle") }
                .tag(Pestana.tomas)
            
            PantallaPendiente(titulo: "Pañales", icono: "face.smiling")
                .tabItem { Label("Pañales", systemImage: "face.smiling") }
                .tag(Pestana.panales)
            
            PantallaPendiente(titulo: "Sueño", icono: "moon.fill")
                .tabItem { Label("Sueño", systemImage: "moon") }
                .tag(Pestana.sueno)
            
            PantallaPendiente(titulo: "Más", icono: "ellipsis.circle")
                .tabItem { Label("Más", systemImage: "ellipsis") }
                .tag(Pestana.mas)
        }
        .tint(.michiPrimario)
        .overlay(alignment: .top) {
            AvisoArriba()
        }
    }
}

/// Pantalla de relleno mientras construimos cada sección.
struct PantallaPendiente: View {
    let titulo: String
    let icono: String
    
    var body: some View {
        ZStack{
            FondoMichi()
            TarjetaVidrio {
                VStack(spacing: 8) {
                    Image(systemName: icono)
                        .font(.largeTitle)
                        .foregroundStyle(Color.michiPrimario)
                    Text(titulo).font(.title2.bold())
                    Text("Próximamente").foregroundStyle(Color.michiTenue)
                }
                .frame(maxWidth: .infinity)
            }
            .padding()
        }
    }
}

#Preview { RaizView() }
