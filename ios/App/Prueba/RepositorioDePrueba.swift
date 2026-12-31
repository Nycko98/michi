//
//  RepositorioDePrueba.swift
//  Michi
//
//  Created by Nicolás Figueroa Tapia on 16-12-26.
//

import Foundation

/// Repositorio falso para los #Preview: no toca la red y responde al tiro.
final class RepositorioDePrueba: RepositorioMichi {
    static let bebe = Bebe(
        id: "bebe-prueba", nombre: "Michi", metaMl: 600, zonaHoraria: "America/Santiago",
        miembros: [Miembro(id: "u1", nombre: "Nico"), Miembro(id: "u2", nombre: "Fernanda")]
    )

    var guardadas: [Toma]
    
    var panalesGuardados: [Panal] = [
        Panal(id: UUID().uuidString.lowercased(), cambiadoEn: .now.addingTimeInterval(-55 * 60),
              tipo: .pipi, consistencia: nil, color: nil, mucosidad: false, registradoPor: "u2"),
        Panal(id: UUID().uuidString.lowercased(), cambiadoEn: .now.addingTimeInterval(-3 * 3600),
              tipo: .ambos, consistencia: .blanda, color: .amarilla, mucosidad: false, registradoPor: "u1"),
    ]

    init() {
        let ahora = Date.now
        guardadas = [
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-100 * 60), ml: 90, aprox: false, registradoPor: "u2"),
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-4 * 3600), ml: 120, aprox: false, registradoPor: "u1"),
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-7 * 3600), ml: 100, aprox: true, registradoPor: "u2"),
        ]
    }

    func login(usuario: String, password: String) async throws {}
    func logout() async {}
    func yo() async throws -> Yo { Yo(id: "u1", nombre: "Nico") }
    func bebe() async throws -> Bebe? { Self.bebe }
    func bebes() async throws -> [Bebe] { [Self.bebe] }
    func crearBebe(nombre: String, nacimiento: String?, zona: String?) async throws -> Bebe { Self.bebe }
    func tomas(bebeId: String) async throws -> [Toma] { guardadas }

    func guardarToma(bebeId: String, id: String, en: Date, ml: Int, aprox: Bool, nueva: Bool) async throws -> Toma {
        let toma = Toma(id: id, tomadaEn: en, ml: ml, aprox: aprox, registradoPor: "u1")
        guardadas.removeAll { $0.id == id }
        guardadas.append(toma)
        return toma
    }

    func borrarToma(bebeId: String, id: String) async throws {
        guardadas.removeAll { $0.id == id }
    }
    
    func panales(bebeId: String) async throws -> [Panal] { panalesGuardados }

    func guardarPanal(bebeId: String, panal: Panal, nueva: Bool) async throws -> Panal {
        panalesGuardados.removeAll { $0.id == panal.id }
        panalesGuardados.append(panal)
        return panal
    }

    func borrarPanal(bebeId: String, id: String) async throws {
        panalesGuardados.removeAll { $0.id == id }
    }
    
    var suenosGuardados: [Sueno] = [
        Sueno(id: UUID().uuidString.lowercased(), inicio: .now.addingTimeInterval(-84 * 60), fin: nil, registradoPor: nil),
        Sueno(id: UUID().uuidString.lowercased(), inicio: .now.addingTimeInterval(-5 * 3600),
              fin: .now.addingTimeInterval(-4 * 3600), registradoPor: nil),
    ]

    func suenos(bebeId: String) async throws -> [Sueno] { suenosGuardados }

    func marcarSueno(bebeId: String, accion: String, en: Date) async throws -> Sueno {
        if accion == "iniciar" {
            let s = Sueno(id: UUID().uuidString.lowercased(), inicio: en, fin: nil, registradoPor: nil)
            suenosGuardados.append(s); return s
        }
        guard let i = suenosGuardados.firstIndex(where: \.enCurso) else { throw ErrorAPI.servidor("No hay un sueño en curso.") }
        suenosGuardados[i].fin = en
        return suenosGuardados[i]
    }

    func guardarSueno(bebeId: String, id: String?, inicio: Date, fin: Date?) async throws -> Sueno {
        let s = Sueno(id: id ?? UUID().uuidString.lowercased(), inicio: inicio, fin: fin, registradoPor: nil)
        suenosGuardados.removeAll { $0.id == s.id }
        suenosGuardados.append(s); return s
    }

    func borrarSueno(bebeId: String, id: String) async throws { suenosGuardados.removeAll { $0.id == id } }
    
    var suplementosGuardados: [Suplemento] = [
        Suplemento(id: UUID().uuidString.lowercased(), nombre: "BioGaia", dosis: "5 gotas", activo: true,
                   horaAviso: "19:00", horaLimite: "20:00", dadoEn: nil, dadoPor: nil),
    ]

    func suplementos(bebeId: String) async throws -> [Suplemento] { suplementosGuardados }

    func darDosis(bebeId: String, id: String) async throws {
        guard let i = suplementosGuardados.firstIndex(where: { $0.id == id }) else { return }
        suplementosGuardados[i].dadoEn = .now
        suplementosGuardados[i].dadoPor = "Nico"
    }

    func deshacerDosis(bebeId: String, id: String) async throws {
        guard let i = suplementosGuardados.firstIndex(where: { $0.id == id }) else { return }
        suplementosGuardados[i].dadoEn = nil
        suplementosGuardados[i].dadoPor = nil
    }
    
    func guardarSuplemento(bebeId: String, id: String?, nombre: String, dosis: String,
                           horaAviso: String, horaLimite: String, activo: Bool) async throws {
        let s = Suplemento(id: id ?? UUID().uuidString.lowercased(), nombre: nombre, dosis: dosis, activo: activo,
                           horaAviso: horaAviso, horaLimite: horaLimite, dadoEn: nil, dadoPor: nil)
        suplementosGuardados.removeAll { $0.id == s.id }
        suplementosGuardados.append(s)
    }

    func borrarSuplemento(bebeId: String, id: String) async throws {
        suplementosGuardados.removeAll { $0.id == id }
    }

    // Salud: datos fijos para ver la pantalla; guardar no hace nada.
    func mediciones(bebeId: String) async throws -> [Medicion] {
        [Medicion(id: "m1", fecha: "2026-09-08", pesoG: 3700, tallaCm: 49, cabezaCm: 35, nota: nil),
         Medicion(id: "m2", fecha: "2026-10-10", pesoG: 4600, tallaCm: 53, cabezaCm: 37, nota: nil),
         Medicion(id: "m3", fecha: "2026-12-21", pesoG: 5800, tallaCm: 60, cabezaCm: 39.5, nota: nil)]
    }
    func vacunas(bebeId: String) async throws -> [Vacuna] {
        [Vacuna(codigo: "a", meses: 2, nombre: "Hexavalente", detalle: "1ª dosis", fechaSugerida: "2026-11-08", puestaEn: "2026-11-11"),
         Vacuna(codigo: "b", meses: 4, nombre: "Hexavalente", detalle: "2ª dosis", fechaSugerida: "2027-01-08", puestaEn: nil)]
    }
    func vacunasExtra(bebeId: String) async throws -> [VacunaExtra] {
        [VacunaExtra(id: "x1", nombre: "Rotavirus", dosis: "1ª dosis", fecha: "2026-12-30", puesta: false, nota: nil)]
    }
    func examenes(bebeId: String) async throws -> [Examen] {
        [Examen(id: "e1", nombre: "Ecografía de caderas", fecha: "2026-12-19", realizado: true, resultado: "Normal", nota: nil)]
    }
    func citas(bebeId: String) async throws -> [Cita] {
        [Cita(id: "c1", fechaHora: .now.addingTimeInterval(3 * 86_400), titulo: "Pediatra", lugar: "Clínica", nota: nil)]
    }
    func guardarMedicion(bebeId: String, id: String?, fecha: String, pesoG: Int?, tallaCm: Double?, cabezaCm: Double?, nota: String) async throws {}
    func marcarVacunas(bebeId: String, codigos: [String], fecha: String?) async throws {}
    func guardarVacunaExtra(bebeId: String, id: String?, nombre: String, dosis: String, fecha: String, puesta: Bool, nota: String) async throws {}
    func guardarExamen(bebeId: String, id: String?, nombre: String, fecha: String, realizado: Bool, resultado: String, nota: String) async throws {}
    func guardarCita(bebeId: String, id: String?, en: Date, titulo: String, lugar: String, nota: String) async throws {}
    func borrarDeSalud(_ tipo: TipoSalud, bebeId: String, id: String) async throws {}

    func hitos(bebeId: String) async throws -> [Hito] {
        [Hito(id: "h1", fecha: "2026-12-12", titulo: "Descubrió sus manos", nota: "Se quedó pegada mirando cómo movía sus manitos.", registradoPor: "u1"),
         Hito(id: "h2", fecha: "2026-12-01", titulo: "Primera carcajada", nota: "Con besitos en el cuello.", registradoPor: "u2")]
    }
    func diario(bebeId: String) async throws -> [EntradaDiario] {
        [EntradaDiario(id: "d1", fecha: "2026-12-19", hora: "15:20", etiquetas: ["sueno"], quePaso: "Despertó somnolienta.",
                       queFunciono: "Dejarla dormir la segunda siesta", registradoPor: "u1")]
    }
    func guardarHito(bebeId: String, id: String?, fecha: String, titulo: String, nota: String) async throws {}
    func borrarHito(bebeId: String, id: String) async throws {}
    func guardarDiario(bebeId: String, id: String?, fecha: String, hora: String?, etiquetas: [String], quePaso: String, queFunciono: String) async throws {}
    func borrarDiario(bebeId: String, id: String) async throws {}

    func actividades(bebeId: String) async throws -> [Actividad] {
        [Actividad(id: "a1", codigo: "tummy", inicio: .now.addingTimeInterval(-3600), fin: .now.addingTimeInterval(-3000), nota: "Levantó la cabeza", registradoPor: "u1")]
    }
    func iniciarActividad(bebeId: String, tipo: TipoActividad, en: Date) async throws {}
    func terminarActividad(bebeId: String, en: Date) async throws {}
    func guardarActividad(bebeId: String, id: String?, tipo: TipoActividad, inicio: Date, fin: Date?, nota: String) async throws {}
    func borrarActividad(bebeId: String, id: String) async throws {}
    func guardarLimitePantalla(bebeId: String, minutos: Int) async throws {}
    func bolso(bebeId: String) async throws -> [ItemBolso] {
        [ItemBolso(id: "b1", texto: "Pañales", marcado: true, marcadoPor: "Fernanda"), ItemBolso(id: "b2", texto: "Mamadera", marcado: false, marcadoPor: nil)]
    }
    func accionBolso(bebeId: String, _ accion: AccionBolso, id: String?, texto: String?) async throws {}
    func resumen(bebeId: String, dia: String) async throws -> ResumenDia {
        func persona(_ id: String, _ nombre: String, _ tomas: Int, _ panales: Int, _ suenos: Int) -> ResumenDia.Persona {
            .init(id: id, nombre: nombre, tomas: tomas, ml: tomas * 90, panales: panales, cacas: 1, suenos: suenos, suenoMin: 60,
                  juegos: 0, actividades: [], suplementos: [], hitos: [])
        }
        return ResumenDia(metaMl: 600, tomas: .init(n: 6, ml: 550), panales: .init(n: 5, caca: 2), sueno: .init(n: 6, min: 700),
                          juegos: [], suplementos: [], hitos: [], miembros: [persona("u1", "Nico", 3, 3, 4), persona("u2", "Fernanda", 3, 2, 2)])
    }

    func guardarMeta(bebeId: String, metaMl: Int) async throws {}
}

extension Modelo {
    /// Un Modelo ya cargado con datos de prueba, listo para usar en los #Preview.
    static func demo() -> Modelo {
        let repo = RepositorioDePrueba()
        let modelo = Modelo(repo: repo)
        modelo.bebe = RepositorioDePrueba.bebe
        modelo.tomas = repo.guardadas
        modelo.panales = repo.panalesGuardados
        modelo.suenos = repo.suenosGuardados
        modelo.suplementos = repo.suplementosGuardados
        modelo.estado = .listo
        return modelo
    }
}
