import SwiftUI

struct RaizView: View {
    enum Pestana: Hashable { case hoy, tomas, panales, sueno, mas }
    @Environment(Modelo.self) private var modelo
    @State private var pestana: Pestana = .hoy
    @State private var seccionMas: SeccionMas = .ajustes
    @State private var hojaMas = false
    /// De dónde venías al tocar Más, para volver si cierras la hoja sin elegir.
    @State private var anterior: Pestana = .hoy
    /// Foto de esa pantalla: queda detrás de la hoja mientras el indicador ya está en Más.
    @State private var foto: UIView?

    private func abrirHoja(_ pantalla: UIView?) {
        if pestana != .mas {
            anterior = pestana
            foto = pantalla ?? UIView()
        }
        hojaMas = true
    }

    private func abrir(_ seccion: SeccionMas) {
        seccionMas = seccion
        foto = nil
        hojaMas = false
        pestana = .mas
    }

    var body: some View {
        TabView(selection: $pestana) {
            HoyView(abrirCuenta: { abrir(.ajustes) })
                .background(InterceptorMas(alTocar: abrirHoja))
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

            Group {
                if let foto {
                    FotoPantalla(foto: foto)
                        .background(FondoMichi())
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                } else {
                    ContenidoMas(seccion: seccionMas)
                }
            }
            .tabItem { Label("Más", systemImage: "ellipsis") }
            .tag(Pestana.mas)
        }
        .tint(.michiPrimario)
        .sheet(isPresented: $hojaMas) {
            HojaMas(elegir: abrir)
        }
        .onChange(of: hojaMas) { _, abierta in
            // Se cerró sin elegir nada: vuelve a la pestaña de antes.
            if !abierta, foto != nil, pestana == .mas { pestana = anterior }
        }
        .overlay(alignment: .top) {
            AvisoArriba()
        }
        // En Sueño, mientras duerme, todo se pone de noche: también la barra de abajo y la hora del iPhone.
        .preferredColorScheme(pestana == .sueno && modelo.suenoEnCurso != nil ? .dark : Apariencia.compartida.modo.esquema)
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

/// Muestra la foto que tomó `InterceptorMas`.
private struct FotoPantalla: UIViewRepresentable {
    let foto: UIView

    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ marco: UIView, context: Context) {
        guard foto.superview !== marco else { return }
        marco.subviews.forEach { $0.removeFromSuperview() }
        marco.addSubview(foto)
    }
}

/// Avisa que tocaron Más justo antes de que iOS cambie de pestaña, con una foto de la pantalla actual.
/// No cancela el toque: así el indicador llega a Más y se queda ahí.
private struct InterceptorMas: UIViewControllerRepresentable {
    let alTocar: (UIView?) -> Void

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

/// Escucha solo Más. Lo demás se lo pasa al delegado de SwiftUI.
private final class DelegadoMas: NSObject, UITabBarControllerDelegate {
    private let indiceMas = 4
    var alTocar: (UIView?) -> Void = { _ in }
    nonisolated(unsafe) weak var original: (any NSObjectProtocol)?

    private func avisar(_ barra: UITabBarController) {
        alTocar(barra.selectedViewController?.view.snapshotView(afterScreenUpdates: false))
    }

    func tabBarController(_ barra: UITabBarController, shouldSelect vista: UIViewController) -> Bool {
        if barra.viewControllers?.firstIndex(of: vista) == indiceMas { avisar(barra) }
        return (original as? UITabBarControllerDelegate)?
            .tabBarController?(barra, shouldSelect: vista) ?? true
    }

    @available(iOS 18.0, *)
    func tabBarController(_ barra: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if barra.tabs.firstIndex(of: tab) == indiceMas { avisar(barra) }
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
