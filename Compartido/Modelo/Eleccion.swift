import Foundation

/// Lo que se va eligiendo en la bienvenida, antes de guardarlo.
struct Eleccion: Equatable {
    /// Lo que se ofrece para empezar. Al elegirlas quedan escritas como están: después son de quien las eligió.
    static let sugeridas: [Momento: [String]] = [
        .manana: [
            String(localized: "Tender la cama"), String(localized: "Bañarme"), String(localized: "Desayunar"),
            String(localized: "Lavarme los dientes"), String(localized: "Tomar agua"),
        ],
        .tarde: [
            String(localized: "Comer"), String(localized: "Caminar 15 minutos"),
            String(localized: "Lavar los trastes"), String(localized: "Estirarme"),
        ],
        .noche: [
            String(localized: "Cenar"), String(localized: "Preparar la ropa"),
            String(localized: "Lavarme los dientes"), String(localized: "Leer"),
        ],
    ]

    /// Lo que ya es parte del día: no se vuelve a ofrecer.
    private let yaEstan: [Momento: [String]]
    private var propias: [Momento: [String]] = [:]
    private var elegidas: [Momento: Set<String>] = [:]

    init(yaEstan: [Momento: [String]] = [:]) {
        self.yaEstan = yaEstan
    }

    var cuantas: Int { elegidas.values.reduce(0) { $0 + $1.count } }

    func opciones(_ momento: Momento) -> [String] {
        (Self.sugeridas[momento] ?? []).filter { !contiene(yaEstan[momento], $0) } + (propias[momento] ?? [])
    }

    func incluye(_ nombre: String, en momento: Momento) -> Bool {
        elegidas[momento]?.contains(nombre) == true
    }

    /// Las elegidas en el orden en que se ofrecen, no en el que se tocaron.
    func lista(_ momento: Momento) -> [String] {
        opciones(momento).filter { incluye($0, en: momento) }
    }

    /// Todo lo que habrá en ese momento al terminar.
    func completa(_ momento: Momento) -> [String] {
        (yaEstan[momento] ?? []) + lista(momento)
    }

    mutating func alternar(_ nombre: String, en momento: Momento) {
        elegidas[momento, default: []].formSymmetricDifference([nombre])
    }

    /// Una escrita a mano queda elegida. Si ya se ofrecía, se elige esa en vez de repetirla.
    mutating func escribir(_ texto: String, en momento: Momento) {
        let nombre = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nombre.isEmpty, !contiene(yaEstan[momento], nombre) else { return }
        if let igual = opciones(momento).first(where: { iguales($0, nombre) }) {
            elegidas[momento, default: []].insert(igual)
        } else {
            propias[momento, default: []].append(nombre)
            elegidas[momento, default: []].insert(nombre)
        }
    }

    /// Dónde conviene empezar: en este momento si tiene algo; si no, en el que sigue o en el primero que tenga.
    func inicio(desde actual: Momento) -> Momento {
        let conAlgo = Momento.allCases.filter { !completa($0).isEmpty }
        let sigue = Momento.allCases.drop { $0 != actual }.first(where: conAlgo.contains)
        return sigue ?? conAlgo.first ?? actual
    }

    private func contiene(_ nombres: [String]?, _ nombre: String) -> Bool {
        nombres?.contains { iguales($0, nombre) } == true
    }

    private func iguales(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: .caseInsensitive) == .orderedSame
    }
}
