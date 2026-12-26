import SwiftUI

/// Hoy: abajo, lo que falta; al tocarlo vuela a la esfera y se queda en su órbita.
struct FichasView: View {
    /// Por qué no hay nada que mostrar.
    enum Vacio {
        /// Nunca se ha elegido nada; no hay nada en este momento; hoy no toca nada de lo que hay.
        case dia, momento, hoy
    }

    @Binding var momento: Momento
    let actividades: [Actividad]
    let dia: Dia
    /// A qué hora avisan las que esperan a otra.
    let esperas: [UUID: Date]
    let vacio: Vacio?
    /// Nunca se ha marcado nada.
    let sinEstrenar: Bool
    let aviso: String?
    let espacio: Namespace.ID
    let avance: (Momento) -> String
    /// Una vez más o una menos.
    let marcar: (_ actividad: Actividad, _ adelante: Bool) -> Void
    let gestionar: (Gestion) -> Void
    let abrirHabito: (Actividad) -> Void
    let abrir: (Encima) -> Void

    @Environment(\.accessibilityReduceMotion) private var menosMovimiento
    @Environment(\.accessibilityVoiceOverEnabled) private var conVoz
    @Environment(\.layoutDirection) private var direccion
    @Environment(\.colorScheme) private var tema
    @Environment(\.scenePhase) private var fase
    @Environment(\.dynamicTypeSize) private var tamanoDeLetra
    @AppStorage("sabeRegresar") private var sabeRegresar = false

    @State private var orbita = Orbita()
    /// Ya no falta nada, pero la última todavía va volando.
    @State private var porCerrar = false
    /// Cambia con el dedo, para volver a dibujar aunque la órbita esté quieta.
    @State private var movida = 0
    @State private var visible = false
    @State private var ensenaRegreso = false
    @State private var golpes = 0
    @State private var detalle = false
    @State private var altoDeMomentos: CGFloat = 56
    @State private var altoDeLaPista: CGFloat = 0
    @State private var altoDelPie: CGFloat = 0

    @ScaledMetric(relativeTo: .body) private var letra: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var letraChica: CGFloat = 12

    /// Con VoiceOver nada se mueve de donde se acaba de encontrar.
    private var quieta: Bool { menosMovimiento || conVoz }
    private var completa: Bool { !actividades.isEmpty && actividades.allSatisfy { $0.hecha(dia) } }
    private var cerrada: Bool { completa && !porCerrar }
    private var paisaje: Paisaje { .deHoy(momento, tema: tema) }
    private var altoDePastilla: CGFloat { max(48, letra * 1.25 + letraChica * 1.25 + 12) }

    var body: some View {
        GeometryReader { geo in
            let ancho = geo.size.width
            let piezas = piezas(ancho)
            let acomodo = Acomodo(
                piezas.filter { !$0.hecha }.map { ($0.id, $0.ancho) },
                en: .init(
                    tamano: geo.size, techo: altoDeMomentos, pie: altoDelPie,
                    pastilla: altoDePastilla, alReves: direccion == .rightToLeft
                )
            )
            let _ = orbita.poner(
                piezas.map { ($0.id, $0.ancho, $0.hecha) }, en: acomodo, pastilla: altoDePastilla,
                grupo: [momento.rawValue, dia.clave], quieta: quieta
            )
            let _ = movida
            ZStack(alignment: .top) {
                escena(piezas, acomodo)
                SelectorDeMomento(momento: $momento, avance: avance) { Paisaje.deHoy($0, tema: tema).icono }
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { altoDeMomentos = $0 }
                if let texto = aviso ?? (ensenaRegreso ? String(localized: "Tócala en su órbita para regresarla.") : nil) {
                    cartel(texto).padding(.top, altoDeMomentos + 10)
                }
            }
            .frame(width: ancho, height: geo.size.height, alignment: .top)
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    // Aparta el mismo lugar en los tres momentos, tengan botón o no.
                    BotonDeVidrio("Resumen del día", .secundario()) {}
                        .frame(maxWidth: 200)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { altoDelPie = $0 }
                    if vacio == .dia || vacio == .momento || momento == .noche { pie }
                }
                .padding(.horizontal, Tema.margen)
                .padding(.bottom, Acomodo.sobreLaBarra)
            }
        }
        .foregroundStyle(Tema.tinta)
        .background { Cielo(paisaje: paisaje).ignoresSafeArea() }
        .sensoryFeedback(.impact(weight: .light), trigger: actividades.reduce(0) { $0 + $1.cuenta(dia) })
        .sensoryFeedback(.impact(flexibility: .soft), trigger: golpes)
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onChange(of: momento) { porCerrar = false; ensenaRegreso = false }
        .task(id: porCerrar) {
            guard porCerrar, (try? await Task.sleep(for: .seconds(Orbita.vuelo))) != nil else { return }
            porCerrar = false
        }
        .task(id: ensenaRegreso) {
            guard ensenaRegreso, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
            withAnimation(.smooth(duration: 0.3)) { ensenaRegreso = false }
        }
        .sheet(isPresented: $detalle) {
            DetalleDelMomentoView(momento: momento, actividades: actividades, dia: dia, esperas: esperas, marcar: cambiar) {
                detalle = false
                abrirHabito($0)
            }
        }
    }

    private func mover() { movida += 1 }

    /// Todas las formas de marcar pasan por aquí. Solo vuela cuando se completa.
    private func cambiar(_ actividad: Actividad, _ adelante: Bool) {
        let cuenta = actividad.cuenta(dia), meta = actividad.meta(dia)
        guard adelante ? cuenta < meta : cuenta > 0 else { return }
        let completa = adelante && cuenta + 1 == meta
        porCerrar = completa && !quieta && actividades.allSatisfy { $0.id == actividad.id || $0.hecha(dia) }
        marcar(actividad, adelante)
        guard completa else { return }
        if !sabeRegresar {
            sabeRegresar = true
            withAnimation(.smooth(duration: 0.3)) { ensenaRegreso = true }
        }
        if !quieta {
            Task {
                try? await Task.sleep(for: .seconds(Orbita.llegada))
                golpes += 1
            }
        }
    }

    // MARK: - Lo que hay

    fileprivate struct Pieza: Identifiable {
        let actividad: Actividad
        let nota: String?
        let hecha: Bool
        let ancho: CGFloat
        /// Las veces que van y las que son.
        let cuenta: Int
        let meta: Int

        var id: UUID { actividad.id }
    }

    /// Una pieza y dónde va en este instante.
    private struct EnCuadro: Identifiable {
        let pieza: Pieza
        let estado: Orbita.Estado

        var id: UUID { pieza.id }
    }

    private func piezas(_ pantalla: CGFloat) -> [Pieza] {
        let fila = pantalla - Acomodo.margen * 2
        // Con letra muy grande cada una puede ocupar toda la fila.
        let media = tamanoDeLetra.isAccessibilitySize ? fila : Acomodo.pastillaMedia(pantalla)
        return actividades.map { actividad in
            let cuenta = actividad.cuenta(dia), meta = actividad.meta(dia)
            let nota: String? = if let espera = esperas[actividad.id] {
                String(localized: "Aviso \(Espera.aLas(espera))")
            } else if meta > 1 {
                String(localized: "\(cuenta) de \(meta)")
            } else if let semana = actividad.textoDeLaSemana(hoy: dia) {
                semana.titulo
            } else {
                actividad.esHabito ? nil : String(localized: "Solo por hoy")
            }
            let texto = max(
                Self.ancho(actividad.nombre, letra, .medium),
                nota.map { Self.ancho($0, letraChica, .regular) } ?? 0
            )
            let orillas = altoDePastilla + 4 + 18
            // Un nombre largo va en dos líneas, y la pastilla se ajusta a ellas. Con nota solo hay lugar para una.
            let cabe = texto + orillas <= media || nota != nil
            let ancho = cabe ? texto : enDosLineas(actividad.nombre) + 2
            return Pieza(
                actividad: actividad, nota: nota, hecha: actividad.hecha(dia),
                ancho: min(ancho + orillas, fila), cuenta: cuenta, meta: meta
            )
        }
    }

    /// Lo más angosto que puede quedar el nombre partido en dos.
    private func enDosLineas(_ nombre: String) -> CGFloat {
        let palabras = nombre.split(separator: " ")
        return (1..<max(palabras.count, 2)).map { corte in
            max(
                Self.ancho(palabras.prefix(corte).joined(separator: " "), letra, .medium),
                Self.ancho(palabras.dropFirst(corte).joined(separator: " "), letra, .medium)
            )
        }.min()!
    }

    private static func ancho(_ texto: String, _ letra: CGFloat, _ peso: UIFont.Weight) -> CGFloat {
        ceil((texto as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: letra, weight: peso)]).width) + 1
    }

    // MARK: - La escena

    private func escena(_ piezas: [Pieza], _ acomodo: Acomodo) -> some View {
        // Mientras se vea, la órbita no deja de girar.
        let horario = AnimationTimelineSchedule(paused: quieta || !visible || fase != .active)
        let paisaje = paisaje
        return ZStack(alignment: .top) {
            TimelineView(horario) { tiempo in
                let _ = orbita.avanzar(a: tiempo.date)
                DetrasDeLaEsfera(escena: orbita.escena, paisaje: paisaje)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // Cuando no falta nada, el texto ocupa el lugar de las pastillas.
            if let encabezado {
                titulo(encabezado)
                    .padding(.horizontal, Tema.margen)
                    .position(x: acomodo.tamano.width / 2, y: (acomodo.zona.lowerBound + acomodo.zona.upperBound) / 2)
                    .transition(.opacity.animation(quieta ? nil : .smooth(duration: 0.4)))
            } else if sinEstrenar {
                // Solo si cabe entre la esfera y las pastillas.
                let cabe = acomodo.zona.lowerBound - acomodo.centro.y - 90 * acomodo.base * acomodo.escala > altoDeLaPista + 14
                pista("Toca una actividad y entra en órbita.")
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { altoDeLaPista = $0 }
                    .position(x: acomodo.tamano.width / 2, y: acomodo.zona.lowerBound - 14 - altoDeLaPista / 2)
                    .opacity(cabe ? 1 : 0)
                    .accessibilityHidden(!cabe)
            }

            TimelineView(horario) { tiempo in
                let _ = orbita.avanzar(a: tiempo.date)
                alrededor(piezas, acomodo, paisaje)
            }
            // Las cuentas ya consideran hacia dónde se lee.
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func alrededor(_ piezas: [Pieza], _ acomodo: Acomodo, _ paisaje: Paisaje) -> some View {
        let escena = orbita.escena
        // El lugar de cada una va como dato: si `ForEach` recibe lo mismo que antes, no vuelve a dibujar y la órbita se congela.
        let cuadro = piezas.compactMap { pieza in orbita.estado(pieza.id).map { EnCuadro(pieza: pieza, estado: $0) } }
        return ZStack {
            if acomodo.paginas > 1 {
                // También se desliza desde los huecos entre las pastillas.
                Color.clear
                    .contentShape(.rect)
                    .frame(height: acomodo.zona.upperBound - acomodo.zona.lowerBound + Acomodo.puntos)
                    .gesture(PaseDePagina(orbita: orbita, alMover: mover))
                    .position(x: acomodo.tamano.width / 2, y: (acomodo.zona.lowerBound + acomodo.zona.upperBound + Acomodo.puntos) / 2)
                    .accessibilityHidden(true)
                puntos(acomodo, escena.pagina)
            }
            Button { detalle = true } label: { Esfera(escena: escena, paisaje: paisaje) }
                .buttonStyle(.plain)
                // Desactivado se vería deslavado.
                .allowsHitTesting(!actividades.isEmpty)
                .accessibilityLabel("Tu \(momento.nombre.conMinuscula)")
                .accessibilityValue([avance(momento), paisaje.descripcion].compactMap(\.self).joined(separator: ". "))
                .accessibilityHint("Abre la lista completa")
                .accessibilityHidden(actividades.isEmpty)
                .position(x: escena.centro.x, y: escena.centro.y + escena.flota)
                .zIndex(Orbita.Capa.esfera)
            DelanteDelSol(escena: escena, paisaje: paisaje)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .zIndex(Orbita.Capa.esfera + 1)
            Anillos(escena: escena, color: paisaje.orbita, delante: true)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .zIndex(Orbita.Capa.anillo)
            ForEach(cuadro) { esta in
                let pieza = esta.pieza
                Pastilla(
                    pieza: pieza, estado: esta.estado, lectura: direccion, orbita: orbita,
                    conPaginas: acomodo.paginas > 1, alMover: mover, gestionar: gestionar
                ) { cambiar(pieza.actividad, $0) }
                .position(esta.estado.lugar)
                .zIndex(esta.estado.capa)
                // Lo de otra página se lee al llegar a ella.
                .accessibilityHidden(acomodo.pagina[pieza.id].map { $0 != orbita.paginaActual } ?? false)
            }
        }
    }

    private func puntos(_ acomodo: Acomodo, _ pagina: CGFloat) -> some View {
        HStack(spacing: 7) {
            ForEach(0..<acomodo.paginas, id: \.self) { i in
                Circle()
                    .fill(Tema.orbita.opacity(0.28 + 0.72 * max(0, 1 - abs(CGFloat(i) - pagina))))
                    .frame(width: 7, height: 7)
            }
        }
        .environment(\.layoutDirection, direccion)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Página de actividades")
        .accessibilityValue("\(orbita.paginaActual + 1) de \(acomodo.paginas)")
        .accessibilityAdjustableAction {
            orbita.irAPagina(orbita.paginaActual + ($0 == .increment ? 1 : -1))
            mover()
        }
        .position(x: acomodo.tamano.width / 2, y: acomodo.zona.upperBound + Acomodo.puntos / 2)
        .zIndex(Orbita.Capa.abajo)
    }

    // MARK: - Los textos

    private func titulo(_ encabezado: Text) -> some View {
        VStack(spacing: 8) {
            encabezado
                .texto(27, .semibold)
                .lineSpacing(1)
                .accessibilityAddTraits(.isHeader)
            switch vacio {
            case .dia: pista("Agrega algo cuando quieras. Con una actividad basta para empezar.")
            case .momento: pista("Agrega algo cuando quieras.")
            case .hoy: pista("Hoy no hay nada en este momento.")
            case nil: EmptyView()
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        // Más grande ya no cabría en el lugar de las pastillas.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func pista(_ texto: LocalizedStringKey) -> some View {
        Text(texto).texto(15).foregroundStyle(Tema.gris)
    }

    /// Mientras falte algo por hacer no hay nada que decir.
    private var encabezado: Text? {
        if let vacio {
            vacio == .dia ? tenue("Tu día está ") + fuerte("en blanco") : tenue("\(momento.nombre) ") + fuerte("libre")
        } else if cerrada {
            fuerte("\(momento.nombre) lista.\n") + despedida
        } else {
            nil
        }
    }

    private func fuerte(_ texto: LocalizedStringKey) -> Text { Text(texto).foregroundStyle(Tema.tinta) }
    private func tenue(_ texto: LocalizedStringKey) -> Text { Text(texto).foregroundStyle(Tema.gris) }

    private var despedida: Text {
        switch momento {
        case .manana: tenue("La tarde, ") + fuerte("a tu paso.")
        case .tarde: tenue("La noche, ") + fuerte("a tu paso.")
        case .noche: tenue("Que ") + fuerte("descanses.")
        }
    }

    private func cartel(_ texto: String) -> some View {
        Text(texto)
            .texto(15, .medium)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(.regularMaterial, in: .rect(cornerRadius: 22))
            .padding(.horizontal, Tema.margen)
            .transition(.opacity)
    }

    // MARK: - Los botones

    private var pie: some View {
        HStack(spacing: 10) { botones }
            // Cuando son dos van lado a lado: uno sobre otro taparían el texto.
            .dynamicTypeSize(...(vacio == .momento && momento == .noche ? DynamicTypeSize.xxxLarge : .accessibility5))
    }

    @ViewBuilder
    private var botones: some View {
        if vacio == .dia || vacio == .momento {
            BotonDeVidrio("Elegir actividades", .principal(Tema.hecho, texto: Tema.sobreHecho)) { abrir(.elegir) }
                .origen(Encima.elegir, en: espacio)
                .frame(maxWidth: 260)
        }
        if momento == .noche, vacio != .dia {
            BotonDeVidrio(
                "Resumen del día",
                cerrada ? .principal(Tema.hecho, texto: Tema.sobreHecho) : .secundario(texto: Tema.enlace)
            ) { abrir(.resumen) }
                .origen(Encima.resumen, en: espacio)
                .frame(maxWidth: 200)
        }
    }
}

// MARK: - Una actividad

/// La misma pieza abajo y en órbita: al volar pierde el nombre y se queda en su objeto.
/// Tocarla la marca o la regresa; también arrastrarla hacia la esfera o hacia abajo.
/// Si es de varias veces, cada toque suma una y el anillo se va llenando.
private struct Pastilla: View {
    let pieza: FichasView.Pieza
    let estado: Orbita.Estado
    let lectura: LayoutDirection
    let orbita: Orbita
    /// Hay más de una página: el dedo de lado es para pasar a la otra.
    let conPaginas: Bool
    let alMover: () -> Void
    let gestionar: (Gestion) -> Void
    let marcar: (Bool) -> Void

    /// Para qué es el dedo, según hacia dónde empezó.
    private enum Dedo { case pastilla, pagina }
    @State private var dedo: Dedo?
    @GestureState private var tocando = false

    var body: some View {
        let disco = min(estado.alto - 8, 64), momento = pieza.actividad.momento
        HStack(spacing: 8) {
            ObjetoEnDisco(objeto: pieza.actividad.objeto, disco: disco, lado: disco * 0.9, fondo: Tema.disco(momento))
                .overlay {
                    if pieza.meta > 1 {
                        Anillo(parte: Double(pieza.cuenta) / Double(pieza.meta), grueso: 3).padding(-2).opacity(estado.texto)
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(pieza.actividad.nombre)
                    .texto(15, .medium)
                    .lineLimit(pieza.nota == nil ? 2 : 1)
                if let nota = pieza.nota {
                    Text(nota).texto(12).lineLimit(1).foregroundStyle(Tema.gris)
                }
            }
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.leading)
            // El texto no se acomoda de nuevo mientras la pastilla se encoge.
            .frame(width: max(pieza.ancho - estado.alto - 4 - 12, 0), alignment: .leading)
            .opacity(estado.texto)
        }
        .padding(.leading, 4)
        .frame(width: estado.ancho, height: estado.alto, alignment: .leading)
        .environment(\.layoutDirection, lectura)
        .background(Tema.pastilla(momento))
        .clipShape(.capsule)
        .contentShape(.capsule)
        .shadow(color: Tema.sombra(momento).opacity(0.14), radius: 7, y: 4)
        .onTapGesture { marcar(!pieza.hecha) }
        .menuDeActividad(pieza.actividad, titulo: pieza.hecha ? pieza.actividad.nombre : "", radio: estado.alto / 2, gestionar: gestionar)
        .gesture(arrastre)
        .onChange(of: tocando) {
            // Aunque el sistema haya interrumpido el gesto, nada se queda a medio camino.
            guard !tocando, dedo != nil else { return }
            soltar()
        }
        .scaleEffect(estado.escala)
        .opacity(estado.opacidad)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pieza.actividad.nombre)
        .accessibilityValue(pieza.hecha ? String(localized: "Hecha") : pieza.meta > 1 ? String(localized: "\(pieza.cuenta) de \(pieza.meta)") : String(localized: "Sin marcar"))
        .accessibilityHint(pieza.meta > 1 && !pieza.hecha ? String(localized: "Suma una") : pieza.nota ?? "")
        .accessibilityAddTraits(pieza.hecha ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { marcar(!pieza.hecha) }
        .accessibilityActions {
            if pieza.meta > 1, pieza.cuenta > 0, !pieza.hecha { Button("Quitar una") { marcar(false) } }
        }
    }

    private var arrastre: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($tocando) { _, tocando, _ in tocando = true }
            .onChanged {
                let lado = $0.translation.width, alto = $0.translation.height
                if dedo == nil { dedo = conPaginas && !pieza.hecha && abs(lado) > abs(alto) ? .pagina : .pastilla }
                if dedo == .pagina { orbita.jalarPagina(lado) } else { orbita.agarrar(pieza.id, $0.translation) }
                alMover()
            }
            .onEnded {
                let era = dedo
                soltar(impulso: $0.predictedEndTranslation.width)
                guard era == .pastilla else { return }
                let queda = Orbita.resultado(hecha: pieza.hecha, avance: $0.translation.height, impulso: $0.predictedEndTranslation.height)
                if queda != pieza.hecha {
                    marcar(queda)
                } else if pieza.cuenta > 0, !Orbita.resultado(hecha: true, avance: $0.translation.height, impulso: $0.predictedEndTranslation.height) {
                    // Hacia abajo quita una, aunque todavía no esté completa.
                    marcar(false)
                }
            }
    }

    private func soltar(impulso: CGFloat = 0) {
        if dedo == .pagina { orbita.soltarPagina(impulso: impulso) } else { orbita.soltar(pieza.id) }
        dedo = nil
        alMover()
    }
}

/// Deslizar de lado para ver las demás pendientes.
private struct PaseDePagina: Gesture {
    let orbita: Orbita
    let alMover: () -> Void

    var body: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged {
                orbita.jalarPagina($0.translation.width)
                alMover()
            }
            .onEnded {
                orbita.soltarPagina(impulso: $0.predictedEndTranslation.width)
                alMover()
            }
    }
}
