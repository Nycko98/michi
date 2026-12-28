import SwiftUI

struct RaizView: View {
    enum Pestana: Hashable { case hoy, tomas, panales, sueno, mas }
    @State private var pestana: Pestana = .hoy
    @State private var seccionMas: SeccionMas = .ajustes
    @State private var hojaMas = false

    private var seleccion: Binding<Pestana> {
        Binding(
            get: { pestana },
            set: { nueva in
                if nueva == .mas { hojaMas = true } else { pestana = nueva }
            }
        )
    }

    private func abrir(_ seccion: SeccionMas) {
        seccionMas = seccion
        hojaMas = false
        pestana = .mas
    }

    var body: some View {
        TabView(selection: seleccion) {
            HoyView(abrirCuenta: { abrir(.ajustes) })
                .background(InterceptorMas { hojaMas = true })
                .tabItem { Label("Hoy", systemImage: "house") }
                .tag(Pestana.hoy)

            TomasView()
                .tabItem { Label("Tomas", systemImage: "waterbottle") }
                .tag(Pestana.tomas)

            PanalesView()
                .tabItem { Label("Pañales", systemImage: "face.smiling") }
                .tag(Pestana.panales)

            SuenoView()
                .tabItem { Label("Sueño", systemImage: "moon") }
                .tag(Pestana.sueno)

            ContenidoMas(seccion: seccionMas)
                .tabItem { Label("Más", systemImage: "ellipsis") }
                .tag(Pestana.mas)
        }
        .tint(.michiPrimario)
        .sheet(isPresented: $hojaMas) {
            HojaMas(elegir: abrir)
        }
        .overlay(alignment: .top) {
            AvisoArriba()
        }
    }
}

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

private struct InterceptorMas: UIViewControllerRepresentable {
    let alTocar: () -> Void

    func makeUIViewController(context: Context) -> Controlador { Controlador() }

    func updateUIViewController(_ controlador: Controlador, context: Context) {
        controlador.delegado.alTocar = alTocar
    }

    final class Controlador: UIViewController {
        let delegado = DelegadoMas()

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let barra = tabBarController, barra.delegate !== delegado else { return }
            delegado.original = barra.delegate
            barra.delegate = delegado
        }
    }
}

private final class DelegadoMas: NSObject, UITabBarControllerDelegate {
    private let indiceMas = 4
    var alTocar: () -> Void = {}
    nonisolated(unsafe) weak var original: (any NSObjectProtocol)?

    func tabBarController(_ barra: UITabBarController, shouldSelect vista: UIViewController) -> Bool {
        if barra.viewControllers?.firstIndex(of: vista) == indiceMas {
            alTocar()
            return false
        }
        return (original as? UITabBarControllerDelegate)?
            .tabBarController?(barra, shouldSelect: vista) ?? true
    }

    @available(iOS 18.0, *)
    func tabBarController(_ barra: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if barra.tabs.firstIndex(of: tab) == indiceMas {
            alTocar()
            return false
        }
        return (original as? UITabBarControllerDelegate)?
            .tabBarController?(barra, shouldSelectTab: tab) ?? true
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (original?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }
}

#Preview { RaizView().environment(Modelo.demo()) }
