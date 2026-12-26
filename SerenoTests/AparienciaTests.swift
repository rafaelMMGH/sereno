import Testing
import UIKit
@testable import Sereno

struct AparienciaTests {
    @Test func cadaOpcionPoneSuEstilo() {
        #expect(Apariencia.allCases.map(\.nombre) == ["Claro", "Oscuro", "Sistema"])
        #expect(Apariencia.claro.estilo == .light)
        #expect(Apariencia.oscuro.estilo == .dark)
        // Sin especificar, la ventana sigue al iPhone.
        #expect(Apariencia.sistema.estilo == .unspecified)
    }

    @Test func loGuardadoSeVuelveALeer() {
        for opcion in Apariencia.allCases { #expect(Apariencia(rawValue: opcion.rawValue) == opcion) }
        #expect(Apariencia(rawValue: "otra") == nil)
    }
}
