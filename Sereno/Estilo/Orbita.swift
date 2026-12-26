import CoreGraphics
import Foundation

/// El movimiento de Hoy: lo pendiente descansa abajo; lo hecho vuela a la esfera y gira a su alrededor.
/// Solo son cuentas: la vista pregunta en cada cuadro dónde va cada cosa.
@MainActor
final class Orbita {
    /// Lo que la vista dibuja de una actividad.
    struct Estado {
        var lugar: CGPoint
        var ancho: CGFloat
        var alto: CGFloat
        var escala: CGFloat
        var opacidad: CGFloat
        /// Qué tanto se lee el nombre: en órbita ya no.
        var texto: CGFloat
        var capa: Double
    }

    /// Lo que rodea a la esfera.
    struct Escena {
        var centro: CGPoint
        var escala: CGFloat
        var radios: CGSize
        /// De 0 a 1, cuánto va del momento.
        var luz: CGFloat
        /// De 1 a 0 desde que algo llega.
        var pulso: CGFloat
        /// Qué tanto se ve la segunda órbita.
        var segunda: CGFloat
        var flota: CGFloat
        /// Los segundos que lleva moviéndose, para los colores de la burbuja.
        var tiempo: CGFloat
        /// En qué página de pendientes se está; entre dos mientras se deslizan.
        var pagina: CGFloat
        var cola: [Rastro]
    }

    /// Un punto de la cola de la que vuela.
    struct Rastro: Equatable {
        var lugar: CGPoint
        /// De 1 a 0 conforme pasa el tiempo.
        var fuerza: CGFloat
    }

    /// Las capas, de atrás hacia adelante.
    enum Capa {
        static let detras = 10.0, esfera = 20.0, anillo = 24.0, delante = 28.0, abajo = 30.0, vuelo = 50.0
    }

    static let inclinacion = 14 * CGFloat.pi / 180
    /// Más de estas ya no caben en una sola órbita.
    static let porOrbita = 6
    static let satelite: CGFloat = 48
    /// Lo que tarda en llegar a la órbita, y en acomodarse en ella.
    static let llegada = 0.55, vuelo = 1.3
    private static let segundosPorVuelta = 20.0
    /// Lo que gira la órbita en un segundo. Nunca se detiene ni va hacia atrás.
    static let rapidez = 2 * CGFloat.pi / CGFloat(segundosPorVuelta)
    private static let frente: CGFloat = 0.95

    private struct Cuerpo {
        var ancho: CGFloat
        var hecha: Bool
        /// 0 es abajo; 1, en órbita.
        var k: CGFloat
        var lugar: CGPoint
        var meta: CGPoint
        /// Lo que le falta por recorrer de la vuelta con la que llega.
        var resto: CGFloat = 0
        /// Su lugar en la órbita, y al que se recorre para dejarles espacio a las demás. Siempre hacia adelante.
        var fase: CGFloat = 0
        var metaFase: CGFloat = 0
        /// Ya tiene lugar en la órbita.
        var formada = false
        /// -1 en la primera órbita, 1 en la segunda.
        var inclinada: CGFloat = -1
        var metaInclinada: CGFloat = -1
        var turno = 0
        /// Lo que la lleva movida el dedo.
        var tiron: CGSize = .zero
        var agarrada = false
        var entrada: CGFloat = 1
    }

    private var cuerpos: [UUID: Cuerpo] = [:]
    private var grupo: AnyHashable?
    private var acomodo: Acomodo?
    private var pastilla: CGFloat = 48
    private var turnos = 0
    private var ultima: Date?
    private var reloj: CGFloat = 0
    private var giro: CGFloat = 0.5
    private var centroY: CGFloat = 0
    private var escala: CGFloat = 1
    private var luz: CGFloat = 0
    private var segunda: CGFloat = 0
    private var metaSegunda: CGFloat = 0
    private var pulso: CGFloat = 0
    private var cola: [Rastro] = []
    private var quieta = false
    private var pagina: CGFloat = 0
    private var metaPagina = 0
    /// Lo que el dedo lleva movida la página.
    private var jalon: CGFloat = 0

    // MARK: - Lo que hay

    /// Pone al día lo que hay. Lo que cambió de hecho a pendiente, o al revés, empieza a volar.
    /// `quieta`, todo va directo a su lugar. Otro `grupo` es otra lista: entra sin volar.
    func poner(_ piezas: [(id: UUID, ancho: CGFloat, hecha: Bool)], en acomodo: Acomodo, pastilla: CGFloat, grupo: AnyHashable, quieta: Bool) {
        let otra = self.grupo != grupo
        let primera = self.acomodo == nil
        self.grupo = grupo
        self.acomodo = acomodo
        self.pastilla = pastilla
        self.quieta = quieta
        if otra {
            cuerpos = [:]
            cola = []
            pulso = 0
            pagina = 0
            metaPagina = 0
            jalon = 0
        }
        let ids = Set(piezas.map(\.id))
        let antes = Set(cuerpos.filter(\.value.hecha).keys)
        cuerpos = cuerpos.filter { ids.contains($0.key) }

        var lanzada: UUID?
        for pieza in piezas {
            let meta = acomodo.lugares[pieza.id]
            guard var c = cuerpos[pieza.id] else {
                let lugar = meta ?? CGPoint(x: acomodo.centro.x, y: acomodo.zona.upperBound)
                var nuevo = Cuerpo(ancho: pieza.ancho, hecha: pieza.hecha, k: pieza.hecha ? 1 : 0, lugar: lugar, meta: lugar)
                nuevo.entrada = quieta ? 1 : 0
                if pieza.hecha { nuevo.turno = siguienteTurno() }
                cuerpos[pieza.id] = nuevo
                continue
            }
            c.ancho = pieza.ancho
            if let meta { c.meta = meta }
            if pieza.hecha != c.hecha {
                c.hecha = pieza.hecha
                if pieza.hecha {
                    c.turno = siguienteTurno()
                    c.lugar.x += c.tiron.width
                    c.lugar.y += c.tiron.height
                    c.tiron = .zero
                    if c.k == 0 {
                        c.resto = 2 * .pi * 0.95
                        c.formada = false
                    }
                    lanzada = pieza.id
                } else if let suya = acomodo.pagina[pieza.id] {
                    // Se va a donde se pueda ver.
                    metaPagina = suya
                }
            }
            cuerpos[pieza.id] = c
        }
        metaPagina = min(metaPagina, acomodo.paginas - 1)
        if Set(cuerpos.filter(\.value.hecha).keys) != antes || lanzada != nil { repartir() }
        // Al abrir, la pantalla todavía se está midiendo: nada debe deslizarse por eso.
        let abriendo = reloj < 0.5 && lanzada == nil
        if quieta || primera || otra || abriendo { asentar(todo: quieta || primera || abriendo) }
    }

    /// La siguiente en llegar va al final de la fila.
    private func siguienteTurno() -> Int {
        turnos += 1
        return turnos
    }

    /// Les da lugar a las hechas, a la misma distancia una de otra.
    private func repartir() {
        let hechas = cuerpos.filter(\.value.hecha)
        let formadas = hechas.filter(\.value.formada).sorted { Self.vuelta($0.value.fase) < Self.vuelta($1.value.fase) }.map(\.key)
        let nuevas = hechas.filter { !$0.value.formada }.sorted { $0.value.turno < $1.value.turno }.map(\.key)
        let dos = hechas.count > Self.porOrbita, habiaDos = metaSegunda == 1
        metaSegunda = dos ? 1 : 0

        var orbitas: [[UUID]] = [[], []]
        for (i, id) in formadas.enumerated() {
            orbitas[!dos ? 0 : habiaDos ? (cuerpos[id]!.metaInclinada > 0 ? 1 : 0) : i % 2].append(id)
        }
        var porFormar: [[UUID]] = [[], []]
        for id in nuevas {
            let enLaSegunda = dos && orbitas[1].count + porFormar[1].count < orbitas[0].count + porFormar[0].count
            porFormar[enLaSegunda ? 1 : 0].append(id)
        }
        // Las dos órbitas llevan los mismos huecos: así las de una siempre pasan entre las de la otra.
        // Con menos de cinco se tocarían donde se cruzan.
        let huecos = max(dos ? 5 : 0, orbitas[0].count + porFormar[0].count, orbitas[1].count + porFormar[1].count)
        var ancla: CGFloat?
        for i in 0...1 {
            for id in orbitas[i] + porFormar[i] { cuerpos[id]!.metaInclinada = i == 0 ? -1 : 1 }
            var fila = orbitas[i]
            var lugares = Self.lugares(fila.map { cuerpos[$0]!.fase }, huecos: huecos, ancla: ancla)
            for id in porFormar[i] {
                // Entra por el hueco que la deja más cerca de donde se ve mejor al llegar.
                let alLlegar = giro + CGFloat(Self.vuelo) * Self.rapidez
                let opciones = (0...fila.count).map { hueco in
                    var fases: [CGFloat?] = fila.map { cuerpos[$0]!.fase }
                    fases.insert(nil, at: hueco)
                    let lugares = Self.lugares(fases, huecos: huecos, ancla: ancla, libre: Self.frente - alLlegar)
                    return (hueco, lugares, abs(Self.corta(alLlegar + lugares[hueco] - Self.frente)))
                }
                let mejor = opciones.min { $0.2 < $1.2 }!
                fila.insert(id, at: mejor.0)
                lugares = mejor.1
                // La que apenas sale no tiene de dónde recorrerse.
                cuerpos[id]!.fase = lugares[mejor.0]
                cuerpos[id]!.inclinada = cuerpos[id]!.metaInclinada
                cuerpos[id]!.formada = true
            }
            for (id, lugar) in zip(fila, lugares) { cuerpos[id]!.metaFase = lugar }
            ancla = lugares.first
        }
    }

    /// Reparte parejo a las que ya giran, recorriéndolas lo menos posible y solo hacia adelante. Sin fase es una nueva.
    /// Con `ancla`, quedan a la mitad de los huecos de la otra órbita. `libre` es dónde empezar si no hay ninguna.
    private static func lugares(_ fases: [CGFloat?], huecos: Int, ancla: CGFloat?, libre: CGFloat = 0) -> [CGFloat] {
        guard !fases.isEmpty else { return [] }
        let paso = 2 * .pi / CGFloat(huecos)
        var inicios = if let ancla {
            (0..<huecos).map { ancla + (CGFloat($0) + 0.5) * paso }
        } else {
            fases.enumerated().compactMap { i, fase in fase.map { $0 - CGFloat(i) * paso } }
        }
        if inicios.isEmpty { inicios = [libre] }
        let opciones = inicios.map { inicio in
            fases.enumerated().map { i, fase in
                let lugar = inicio + CGFloat(i) * paso
                guard let fase else { return (lugar: lugar, recorre: CGFloat(0)) }
                let falta = vuelta(lugar - fase)
                let recorre = falta > 2 * .pi - 0.001 ? 0 : falta
                return (lugar: fase + recorre, recorre: recorre)
            }
        }
        return opciones.min { $0.map(\.recorre).max()! < $1.map(\.recorre).max()! }!.map(\.lugar)
    }

    /// El mismo ángulo, de 0 a una vuelta.
    private static func vuelta(_ angulo: CGFloat) -> CGFloat {
        let resto = angulo.truncatingRemainder(dividingBy: 2 * .pi)
        return resto < 0 ? resto + 2 * .pi : resto
    }

    /// El mismo ángulo, por el lado más corto.
    private static func corta(_ angulo: CGFloat) -> CGFloat {
        let a = vuelta(angulo)
        return a > .pi ? a - 2 * .pi : a
    }

    private var metaDeLuz: CGFloat {
        cuerpos.isEmpty ? 0 : CGFloat(cuerpos.count { $0.value.hecha }) / CGFloat(cuerpos.count)
    }

    /// Todo a su lugar, sin camino de por medio. Con otra lista, la esfera sí se mueve poco a poco.
    private func asentar(todo: Bool) {
        for id in cuerpos.keys {
            cuerpos[id]!.k = cuerpos[id]!.hecha ? 1 : 0
            cuerpos[id]!.resto = 0
            cuerpos[id]!.fase = cuerpos[id]!.metaFase
            cuerpos[id]!.inclinada = cuerpos[id]!.metaInclinada
            if !cuerpos[id]!.agarrada {
                cuerpos[id]!.lugar = cuerpos[id]!.meta
                cuerpos[id]!.tiron = .zero
            }
        }
        guard todo, let acomodo else { return }
        pagina = CGFloat(metaPagina)
        centroY = acomodo.centro.y
        escala = acomodo.escala
        luz = metaDeLuz
        segunda = metaSegunda
        pulso = 0
        cola = []
    }

    // MARK: - El tiempo

    /// Avanza hasta `fecha`. Repetir la misma fecha no mueve nada.
    func avanzar(a fecha: Date) {
        guard !quieta else { ultima = nil; return }
        defer { ultima = max(ultima ?? fecha, fecha) }
        guard let ultima, fecha > ultima else { return }
        // Después de una pausa se sigue de donde se quedó.
        paso(min(fecha.timeIntervalSince(ultima), 0.05))
    }

    func paso(_ segundos: Double) {
        guard let acomodo else { return }
        let dt = CGFloat(segundos)
        func acercar(_ a: CGFloat, _ b: CGFloat, _ rapidez: CGFloat) -> CGFloat { a + (b - a) * (1 - exp(-dt * rapidez)) }
        reloj += dt
        giro += dt * Self.rapidez
        if jalon == 0 { pagina = acercar(pagina, CGFloat(metaPagina), 11) }
        centroY = acercar(centroY, acomodo.centro.y, 6)
        escala = acercar(escala, acomodo.escala, 6)
        luz = acercar(luz, metaDeLuz, 4)
        segunda = acercar(segunda, metaSegunda, 4)
        pulso = max(0, pulso - dt / 0.9)

        var volando: UUID?
        for id in cuerpos.keys {
            var c = cuerpos[id]!
            let antes = c.k
            c.k = c.hecha ? min(1, c.k + dt / CGFloat(Self.vuelo)) : max(0, c.k - dt / 0.65)
            if c.hecha, antes < Self.cerca, c.k >= Self.cerca { pulso = 1 }
            c.resto *= exp(-dt * 2.1)
            c.fase = min(acercar(c.fase, c.metaFase, 4), c.fase + dt * 1.8)
            c.inclinada = acercar(c.inclinada, c.metaInclinada, 4)
            c.entrada = min(1, c.entrada + dt / 0.35)
            c.lugar.x = acercar(c.lugar.x, c.meta.x, 11)
            c.lugar.y = acercar(c.lugar.y, c.meta.y, 11)
            if !c.agarrada {
                c.tiron.width = acercar(c.tiron.width, 0, 12)
                c.tiron.height = acercar(c.tiron.height, 0, 12)
            }
            cuerpos[id] = c
            if c.hecha, c.k < 1, volando.map({ cuerpos[$0]!.turno < c.turno }) ?? true { volando = id }
        }
        dejarCola(volando, dt)
    }

    /// Los puntos van a la misma distancia uno de otro, sin importar qué tan rápido se dibuje, para que la cola salga pareja.
    private func dejarCola(_ volando: UUID?, _ dt: CGFloat) {
        for i in cola.indices { cola[i].fuerza -= dt / 0.36 }
        cola.removeAll { $0.fuerza <= 0 }
        guard let volando else { return }
        let p = punto(cuerpos[volando]!).lugar
        guard let u = cola.first else { return cola = [Rastro(lugar: p, fuerza: 1)] }
        let distancia = hypot(u.lugar.x - p.x, u.lugar.y - p.y)
        // La cola que hubiera era de otra.
        guard distancia < 160 else { return cola = [Rastro(lugar: p, fuerza: 1)] }
        for i in 0..<Int(distancia / Self.pasoDeCola) {
            let t = CGFloat(i + 1) * Self.pasoDeCola / distancia
            cola.insert(Rastro(
                lugar: CGPoint(x: Self.mezcla(u.lugar.x, p.x, t), y: Self.mezcla(u.lugar.y, p.y, t)),
                fuerza: Self.mezcla(u.fuerza, 1, t)
            ), at: 0)
        }
    }

    static let pasoDeCola: CGFloat = 3

    // MARK: - El dedo

    func agarrar(_ id: UUID, _ tiron: CGSize) {
        cuerpos[id]?.agarrada = true
        cuerpos[id]?.tiron = tiron
    }

    func soltar(_ id: UUID) {
        cuerpos[id]?.agarrada = false
        if quieta { cuerpos[id]?.tiron = .zero }
    }

    /// `avance` es lo que se ha movido el dedo de lado. En las orillas cede poco.
    func jalarPagina(_ avance: CGFloat) {
        guard let acomodo, acomodo.tamano.width > 0 else { return }
        let ultima = CGFloat(acomodo.paginas - 1)
        let lugar = pagina + avance / acomodo.tamano.width * (acomodo.alReves ? 1 : -1)
        let dentro = min(max(lugar, 0), ultima)
        jalon = dentro + (lugar - dentro) * 0.25 - pagina
    }

    /// Al soltar pasa a la de junto si se jaló lo suficiente o con ganas. `impulso` es hasta dónde llegaría el dedo.
    func soltarPagina(impulso: CGFloat = 0) {
        guard jalon != 0, let acomodo else { return }
        let hacia = pagina + impulso / acomodo.tamano.width * (acomodo.alReves ? 1 : -1)
        pagina += jalon
        jalon = 0
        irAPagina(metaPagina + (hacia - CGFloat(metaPagina) > 0.4 ? 1 : hacia - CGFloat(metaPagina) < -0.4 ? -1 : 0))
    }

    func irAPagina(_ cual: Int) {
        metaPagina = min(max(cual, 0), (acomodo?.paginas ?? 1) - 1)
        if quieta { pagina = CGFloat(metaPagina) }
    }

    /// La página en la que se está o a la que se va.
    var paginaActual: Int { metaPagina }

    /// Hacia la esfera queda hecha; hacia abajo, pendiente. `impulso` es hasta dónde llegaría el dedo.
    static func resultado(hecha: Bool, avance: CGFloat, impulso: CGFloat) -> Bool {
        let subida = -avance, conImpulso = -impulso
        if subida >= 60 || (subida > 10 && conImpulso >= 160) { return true }
        if subida <= -60 || (subida < -10 && conImpulso <= -160) { return false }
        return hecha
    }

    // MARK: - Dónde va cada cosa

    /// A partir de aquí ya está junto a la esfera.
    private static let cerca: CGFloat = 0.42

    private var radios: CGSize {
        guard let acomodo else { return .zero }
        let ancho = min(acomodo.tamano.width / 2 - 45, 180) * pow(escala, 0.35)
        return CGSize(width: ancho, height: 54 * acomodo.base * escala)
    }

    private func punto(_ c: Cuerpo) -> (lugar: CGPoint, llega: CGFloat, hondo: CGFloat) {
        let angulo = giro + c.fase - c.resto
        let llega = Self.suave(c.k / Self.cerca)
        let x = radios.width * cos(angulo), y = radios.height * sin(angulo)
        let i = c.inclinada * Self.inclinacion
        let enOrbita = CGPoint(
            x: (acomodo?.centro.x ?? 0) + x * cos(i) - y * sin(i),
            y: centroY + x * sin(i) + y * cos(i)
        )
        // Las otras páginas quedan a un lado, fuera de la pantalla.
        let hoja = (pagina + jalon) * (acomodo?.tamano.width ?? 0) * (acomodo?.alReves == true ? 1 : -1)
        let lugar = CGPoint(
            x: Self.mezcla(c.lugar.x + hoja, enOrbita.x, llega) + c.tiron.width,
            y: Self.mezcla(c.lugar.y, enOrbita.y, llega) + c.tiron.height
        )
        return (lugar, llega, sin(angulo))
    }

    func estado(_ id: UUID) -> Estado? {
        guard let c = cuerpos[id] else { return nil }
        let p = punto(c)
        let encoge = Self.suave(c.k / 0.26)
        let entrada = Self.suave(c.entrada)
        let capa: Double = if c.agarrada || (c.k > 0 && p.llega < 0.9) {
            Capa.vuelo
        } else if c.k == 0 {
            Capa.abajo
        } else {
            p.hondo > 0 ? Capa.delante : Capa.detras
        }
        return Estado(
            lugar: p.lugar,
            ancho: Self.mezcla(c.ancho, Self.satelite, encoge),
            alto: Self.mezcla(pastilla, Self.satelite, encoge),
            escala: Self.mezcla(1, 1 + 0.11 * p.hondo, p.llega) * (c.agarrada ? 1.05 : 1) * (0.86 + 0.14 * entrada),
            opacidad: entrada * Self.mezcla(1, 0.9 + 0.1 * p.hondo, p.llega),
            texto: 1 - Self.suave(c.k / 0.16),
            capa: capa
        )
    }

    var escena: Escena {
        Escena(
            centro: CGPoint(x: acomodo?.centro.x ?? 0, y: centroY),
            escala: escala * (acomodo?.base ?? 1),
            radios: radios,
            luz: luz,
            pulso: pulso,
            segunda: segunda,
            flota: quieta ? 0 : sin(reloj * 1.2) * 4,
            tiempo: quieta ? 0 : reloj,
            pagina: pagina + jalon,
            cola: cola
        )
    }

    private static func suave(_ t: CGFloat) -> CGFloat {
        let x = min(max(t, 0), 1)
        return x * x * (3 - 2 * x)
    }

    private static func mezcla(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
}
