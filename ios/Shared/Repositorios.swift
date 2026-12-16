//
//  Repositorios.swift
//  Michi
//
//  Created by Nicolás Figueroa Tapia on 15-12-26.
//

import Foundation

/// Entrar y salir.
protocol RepositorioSesion {
    func login(usuario: String, password: String) async throws
    func logout() async
}

/// La bebé de las familia: nombre, meta, zona horaria y miembros.
protocol RepositorioBebe {
    func bebe() async throws -> Bebe?
}

/// Las tomas de la leche de una bebé.
protocol RepositorioTomas {
    func tomas(bebeId: String) async throws -> [Toma]
    @discardableResult
    func guardarToma(bebeId: String, id: String, en: Date, ml: Int, aprox: Bool, nueva: Bool) async throws -> Toma
    func borrarToma(bebeId: String, id: String) async throws
}

/// Todo junto: lo que una el modelo de la app.
typealias RepositorioMichi = RepositorioSesion & RepositorioBebe & RepositorioTomas

extension API: RepositorioSesion, RepositorioBebe, RepositorioTomas {}

enum Repositorios {
    static let actual: any RepositorioMichi = API.compartida
}
