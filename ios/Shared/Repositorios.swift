//
//  Repositorios.swift
//  Michi
//
//  Created by Nicolás Figueroa Tapia on 15-12-26.
//

import Foundation

struct Yo: Codable {
    let id: String
    let nombre: String?
}

/// Entrar y salir.
protocol RepositorioSesion {
    func login(usuario: String, password: String) async throws
    func logout() async
    /// Quién tiene la sesión abierta.
    func yo() async throws -> Yo
}

/// La bebé de las familia: nombre, meta, zona horaria y miembros.
protocol RepositorioBebe {
    func bebe() async throws -> Bebe?
    /// Todos los bebés de los que el usuario es cuidador.
    func bebes() async throws -> [Bebe]
    /// Crea un bebé y vincula al usuario actual.
    func crearBebe(nombre: String, nacimiento: String?, zona: String?) async throws -> Bebe
    func guardarMeta(bebeId: String, metaMl: Int) async throws
}

/// Las tomas de la leche de una bebé.
protocol RepositorioTomas {
    func tomas(bebeId: String) async throws -> [Toma]
    @discardableResult
    func guardarToma(bebeId: String, id: String, en: Date, ml: Int, aprox: Bool, nueva: Bool) async throws -> Toma
    func borrarToma(bebeId: String, id: String) async throws
}

protocol RepositorioPanales {
    func panales(bebeId: String) async throws -> [Panal]
    @discardableResult
    func guardarPanal(bebeId: String, panal: Panal, nueva: Bool) async throws -> Panal
    func borrarPanal(bebeId: String, id: String) async throws
}

protocol RepositorioSuenos {
    func suenos(bebeId: String) async throws -> [Sueno]
    @discardableResult
    func marcarSueno(bebeId: String, accion: String, en: Date) async throws -> Sueno
    @discardableResult
    func guardarSueno(bebeId: String, id: String?, inicio: Date, fin: Date?) async throws -> Sueno
    func borrarSueno(bebeId: String, id: String) async throws
}

protocol RepositorioSuplementos {
    func suplementos(bebeId: String) async throws -> [Suplemento]
    func darDosis(bebeId: String, id: String) async throws
    func deshacerDosis(bebeId: String, id: String) async throws
    func guardarSuplemento(bebeId: String, id: String?, nombre: String, dosis: String,
                           horaAviso: String, horaLimite: String, activo: Bool) async throws
    func borrarSuplemento(bebeId: String, id: String) async throws
}

typealias RepositorioMichi = RepositorioSesion & RepositorioBebe & RepositorioTomas & RepositorioPanales & RepositorioSuenos & RepositorioSuplementos & RepositorioSalud & RepositorioRecuerdos & RepositorioResumen
    & RepositorioActividades & RepositorioBolso

extension API: RepositorioSesion, RepositorioBebe, RepositorioTomas, RepositorioPanales, RepositorioSuenos, RepositorioSuplementos {}

enum Repositorios {
    static let actual: any RepositorioMichi = API.compartida
}
