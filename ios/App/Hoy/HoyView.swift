import SwiftUI

/// Inicio: "Hoy con Michi". Resumen del día con la leche, accesos rápidos y el adelanto del día.
struct HoyView: View {
    @Environment(Modelo.self) private var modelo
    @State private var anotando = false
    @State private var suplementoAbierto: Suplemento?
    
    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(spacing: 14) {
                    encabezado
                    if let bebe = modelo.bebe {
                        tarjetaLeche(bebe)
                    }
                    botonAnotar
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        tarjetaPanal
                        tarjetaSueno
                        tarjetaSuplemento
                        TarjetaDato(titulo: "Juegos hoy", valor: "—", detalle: "Muy pronto")
                    }
                    adelantoDia
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .refreshable {
                await modelo.recargar()
            }
        }
        .sheet(isPresented: $anotando) {
            EditorToma(toma: nil).presentationDetents([.large])
        }
        .sheet(item: $suplementoAbierto) { s in
            HojaSuplemento(suplementoId: s.id).presentationDetents([.medium])
        }
    }
    
    // MARK: Partes de la pantalla
    
    private var encabezado: some View {
        Encabezado(titulo: nombre.map { "Hoy con \($0)" } ?? "Hoy", subtitulo: fechaHoy) {
            // Cuenta: el único lugar con "Cerrar sesión" (en la v1.1 pasa a Más → Ajustes).
            Menu {
                Button("Cerrar sesión", role: .destructive) { Task { await modelo.salir() } }
            } label: {
                Image(systemName: "person.crop.circle")
                    .font(.title2)
                    .foregroundStyle(Color.michiTexto)
                    .frame(width: 44, height: 44)
                    .fondoVidrio(en: Circle())
            }
            .accessibilityLabel("Cuenta")
        }
    }
    
    private func tarjetaLeche(_ bebe: Bebe) -> some View {
        let meta = bebe.metaMl
        let total = modelo.totalHoy
        let cumplida = total >= meta
        
        return HStack(spacing: 16) {
            AnilloPorcentaje(progreso: Double(total) / Double(max(meta, 1)))
            VStack(alignment: .leading, spacing: 2) {
                Text("Leche de hoy")
                    .font(.subheadline.weight(.bold))
                    .opacity(0.9)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(total)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("de \(meta) ml").font(.callout.weight(.bold))
                }
                Text(lineaUltima).font(.footnote.weight(.bold))
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(cumplida ? Color.michiOk : Color.michiPrimario, in: .rect(cornerRadius: 28))
        .shadow(color: Color.michiPrimario.opacity(0.3), radius: 16, y: 8)
    }
    
    private var botonAnotar: some View {
        Button { anotando = true } label: {
            Label("Anotar toma", systemImage: "plus.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
        }
        .foregroundStyle(Color.michiPrimario)
        .fondoVidrio(en: Capsule())
    }
    
    private var adelantoDia: some View {
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 10) {
                Text(nombre.map { "El día de \($0)" } ?? "El día").font(.headline)
                if modelo.deHoy.isEmpty {
                    Text("Todavía no hay registros hoy.")
                        .foregroundStyle(Color.michiTenue)
                }
                ForEach(modelo.deHoy.prefix(3)) { toma in
                    HStack(spacing: 10) {
                        Text(Dia.hora(toma.tomadaEn, zona: zona))
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                        Circle().fill(Color.michiPrimario).frame(width: 10, height: 10)
                        Text("Toma \(toma.ml) ml").font(.subheadline.weight(.semibold))
                        Spacer()
                        if let quien = modelo.bebe?.nombreDe(toma.registradoPor) {
                            Text(quien).font(.caption).foregroundStyle(Color.michiTenue)
                        }
                    }
                }
            }
        }
    }
    
    /// "Duerme hace" o "Despierta hace", se actualiza cada minuto.
    private var tarjetaSueno: some View {
        TimelineView(.everyMinute) { ctx in
            if let s = modelo.suenoEnCurso {
                TarjetaDato(titulo: "Duerme hace", valor: Dia.hace(s.inicio, ahora: ctx.date),
                            detalle: "desde las \(Dia.hora(s.inicio, zona: zona))", oscura: true)
            } else if let fin = modelo.ultimoSueno?.fin {
                TarjetaDato(titulo: "Despierta hace", valor: Dia.hace(fin, ahora: ctx.date),
                            detalle: "Hoy durmió \(Dia.duracion(minutos: modelo.suenoHoy.total))", oscura: true)
            } else {
                TarjetaDato(titulo: "Sueño", valor: "–", detalle: "Sin registros", oscura: true)
            }
        }
    }

    @ViewBuilder
    private var tarjetaPanal: some View {
        if let panal = modelo.ultimoPanal {
            TarjetaDato(
                titulo: "Último pañal",
                valor: "hace \(Dia.hace(panal.cambiadoEn))",
                detalle: [panal.tipo.texto, modelo.bebe?.nombreDe(panal.registradoPor)]
                    .compactMap { $0 }
                    .joined(separator: " · ")
            )
        } else {
            TarjetaDato(titulo: "Último pañal", valor: "-", detalle: "Sin registros")
        }
    }
    
    @ViewBuilder
    private var tarjetaSuplemento: some View {
        if let s = modelo.suplementosActivos.first {
            Button { suplementoAbierto = s } label: {
                TarjetaDato(
                    titulo: s.nombre,
                    valor: s.dado ? "Dado" : "Pendiente",
                    detalle: detalleSuplemento(s),
                    destacado: !s.dado
                )
            }
            .buttonStyle(EstiloPresion())
        } else {
            TarjetaDato(titulo: "Suplemento", valor: "–", detalle: "Sin suplementos")
        }
    }

    private func detalleSuplemento(_ s: Suplemento) -> String {
        if let en = s.dadoEn {
            return [s.dadoPor, Dia.hora(en, zona: zona)].compactMap { $0 }.joined(separator: " · ")
        }
        return s.toca(zona: zona) ? "Ya toca" : "Toca \(s.horaAviso.prefix(5))–\(s.horaLimite.prefix(5))"
    }
    
    // MARK: Datos calculados
    
    private var nombre: String? { modelo.bebe?.nombre }
    private var zona: TimeZone {modelo.bebe?.zona ?? Config.zona}
    
    private var lineaUltima: String {
        guard let ultima = modelo.deHoy.first else { return "Aún no hay tomas hoy" }
        return "Última hace \(Dia.hace(ultima.tomadaEn)) · \(ultima.ml) ml"
    }
    
    private var fechaHoy: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CL")
        f.timeZone = zona
        f.dateFormat = "EEEE d 'de' MMMM"
        let texto = f.string(from: .now)
        return texto.prefix(1).uppercased() + texto.dropFirst()
    }
}

#Preview {
    HoyView().environment(Modelo.demo())
}
