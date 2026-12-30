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
            HoyView(abrirCuenta: { abrir(.ajustes) }, abrirJuegos: { abrir(.juegos) }, abrirSalud: { abrir(.salud) })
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
            // Se cerró sin elegir: vuelve de inmediato a la pestaña anterior, sin animación, para que el indicador no se demore.
            if !abierta, foto != nil, pestana == .mas {
                var sinAnim = Transaction()
                sinAnim.disablesAnimations = true
                withTransaction(sinAnim) { pestana = anterior; foto = nil }
            }
        }
        .overlay(alignment: .top) {
            AvisoArriba()
        }
        // El cronómetro de la pantalla bloqueada sigue al sueño en curso, lo haya anotado quien lo haya anotado.
        .task(id: CambioSueno(alDia: modelo.alDia, estado: EstadoSueno(modelo.suenos))) {
            // Lo guardado en el teléfono puede ser viejo: se espera la respuesta del servidor.
            guard modelo.alDia, let bebe = modelo.bebe else { return }
            EstadoSueno(modelo.suenos).guardar()   // para el widget y el control de sueño
            await CronometroSueno.sincronizar(inicio: modelo.suenoEnCurso?.inicio, nombre: bebe.nombre)
        }
        // En Sueño, mientras duerme, todo se pone de noche: también la barra de abajo y la hora del iPhone.
        .preferredColorScheme(pestana == .sueno && modelo.suenoEnCurso != nil ? .dark : Apariencia.compartida.modo.esquema)
    }
}

private struct CambioSueno: Equatable {
    let alDia: Bool
    let estado: EstadoSueno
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
