import Foundation
import Testing

/// Lo que se le declara a Apple debe ir dentro de la app y de cada laExtension.
struct PrivacidadTests {
    private func declarado(_ bundle: Bundle) throws -> [String: Any] {
        let url = try #require(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        return try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
    }

    private func motivos(_ declarado: [String: Any]) -> [String] {
        let usos = declarado["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []
        return usos.flatMap { $0["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? [] }
    }

    @Test func laAppDeclaraSoloLaZonaDelClima() throws {
        let app = try declarado(.main)
        #expect(app["NSPrivacyTracking"] as? Bool == false)
        let datos = try #require(app["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        #expect(datos.map { $0["NSPrivacyCollectedDataType"] as? String } == ["NSPrivacyCollectedDataTypeCoarseLocation"])
        #expect(datos.first?["NSPrivacyCollectedDataTypeLinked"] as? Bool == false)
        #expect(motivos(app) == ["CA92.1", "1C8F.1"])
    }

    @Test(arguments: ["SerenoWidgets", "SerenoAvisos"])
    func lasExtensionesNoRecogenNada(_ nombre: String) throws {
        let carpeta = try #require(Bundle.main.builtInPlugInsURL)
        let laExtension = try declarado(#require(Bundle(url: carpeta.appending(path: "\(nombre).appex"))))
        #expect((laExtension["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true)
        #expect(motivos(laExtension) == ["1C8F.1"])
    }
}
