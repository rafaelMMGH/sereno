import SwiftData
import SwiftUI

/// Cómo van los hábitos: un puntaje, su gráfica y la lista de todos, que también sirve para elegir cuál ver.
struct RitmoView: View {
    let hoy: Dia
    @Binding var ruta: [Ruta]
    let espacio: Namespace.ID
    let alAbrir: (Encima) -> Void

    @Query(sort: \Actividad.orden) private var actividades: [Actividad]

    var body: some View {
        // Las marcas se leen aquí una vez; lo que se toca en la pantalla ya no vuelve a recorrerlas.
        let registros = registros
        let semana = Semana(registros, lunes: Semana.lunesPorVer(hoy), hoy: hoy)
        ContenidoDeRitmo(
            registros: registros, hoy: hoy, semana: semana.cuenta.hechas > 0 ? semana : nil, espacio: espacio,
            alAbrir: alAbrir
        ) { ruta = [.habito($0)] }
    }

    private var registros: [Registro] {
        Momento.allCases.flatMap { momento in
            actividades.filter { $0.esHabito && !$0.todoElDia && $0.momento == momento }.map { Registro($0, hoy: hoy) }
        } + actividades.filter { $0.esHabito && $0.todoElDia }.map { Registro($0, hoy: hoy) }
    }
}

private struct ContenidoDeRitmo: View {
    let registros: [Registro]
    let hoy: Dia
    /// La última que terminó, si tuvo algo.
    let semana: Semana?
    let espacio: Namespace.ID
    let alAbrir: (Encima) -> Void
    let abrir: (UUID) -> Void

    @State private var rango = Rango.semana
    /// Sin valor, todos los momentos.
    @State private var etapa: Momento?
    /// El hábito que se ve en la gráfica. Sin valor, todos los de la etapa.
    @State private var viendo: UUID?
    @State private var tocada: Int?

    @Environment(\.dynamicTypeSize) private var letra
    @Environment(\.accessibilityReduceMotion) private var menosMovimiento

    private static let arriba = "arriba"

    init(
        registros: [Registro], hoy: Dia, semana: Semana?, espacio: Namespace.ID,
        alAbrir: @escaping (Encima) -> Void, abrir: @escaping (UUID) -> Void
    ) {
        self.registros = registros
        self.hoy = hoy
        self.semana = semana
        self.espacio = espacio
        self.alAbrir = alAbrir
        self.abrir = abrir
        #if DEBUG
        _rango = State(initialValue: Demostracion.rango ?? .semana)
        _etapa = State(initialValue: Demostracion.etapa)
        _viendo = State(initialValue: registros.first { $0.nombre == Demostracion.habito }?.id)
        #endif
    }

    private var ritmo: Ritmo { Ritmo(registros, rango: rango, hoy: hoy) }
    private var deLaEtapa: [Registro] { etapa == nil ? registros : registros.filter { $0.todoElDia || $0.momento == etapa } }
    /// Si se quitó mientras se veía, se vuelve a todos.
    private var visto: Registro? { registros.first { $0.id == viendo } }

    var body: some View {
        let ritmo = ritmo
        ScrollViewReader { lector in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    puntaje(ritmo)
                    if let semana { filaDeLaSemana(semana) }
                    tendencias(ritmo) { ver($0, lector) }
                    UnaIdea(hoy: hoy, lector: lector) { alAbrir(.nueva) } encabezado: { encabezado("Una idea") }
                    let destacados = ritmo.destacados(deLaEtapa)
                    if !destacados.isEmpty { destacan(destacados) { ver($0, lector) } }
                    if !registros.isEmpty { lista(ritmo) { ver($0, lector) } }
                }
                .padding(Tema.margen)
                .id(Self.arriba)
            }
            // Siempre se puede deslizar, aunque todo quepa.
            .scrollBounceBehavior(.always)
        }
        .foregroundStyle(Tema.tinta)
        // Redondea arriba y llega hasta abajo. La lista no ignora el margen: ahí se reserva el lugar de las pestañas.
        .background { hoja.fill(Tema.fondo).ignoresSafeArea(edges: .bottom) }
        .mask { hoja.ignoresSafeArea(edges: .bottom) }
        .padding(.top, 6)
    }

    private var hoja: UnevenRoundedRectangle { UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36) }

    private func ver(_ registro: Registro, _ lector: ScrollViewProxy) {
        withAnimation(menosMovimiento ? nil : .smooth(duration: 0.4)) {
            tocada = nil
            viendo = registro.id
            lector.scrollTo(Self.arriba, anchor: .top)
        }
        let cuenta = Ritmo(registros, rango: rango, hoy: hoy).cuenta(registro)
        AccessibilityNotification.Announcement("\(registro.nombre), \(cuenta.texto)").post()
    }

    private func cambiar(_ hacer: () -> Void) {
        withAnimation(menosMovimiento ? nil : .smooth(duration: 0.3)) {
            tocada = nil
            hacer()
        }
    }

    // MARK: Puntaje

    private func puntaje(_ ritmo: Ritmo) -> some View {
        let porCiento = ritmo.sinMarcas ? nil : ritmo.puntaje.porCiento
        return HStack(spacing: 16) {
            Anillo(parte: porCiento == nil ? 0 : ritmo.puntaje.parte ?? 0, grueso: 9)
                .overlay {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(porCiento.map(String.init) ?? "–").font(.system(size: 20, weight: .bold))
                        if porCiento != nil { Text("%").font(.system(size: 12, weight: .semibold)).foregroundStyle(Tema.gris) }
                    }
                    .contentTransition(.numericText())
                }
                .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 2) {
                Text(rango.titulo).texto(20, .bold)
                Text(ritmo.frase).texto(15).foregroundStyle(Tema.gris)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .carta(radio: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rango.titulo)
        .accessibilityValue((porCiento.map { String(localized: "\($0) por ciento.") + " " } ?? "") + ritmo.frase)
    }

    // MARK: Resumen de la semana

    private func filaDeLaSemana(_ semana: Semana) -> some View {
        Button { alAbrir(.semana(semana.lunes)) } label: {
            HStack(spacing: 12) {
                Image(semana.luna)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 38, height: 38)
                    .frame(width: 48, height: 48)
                    .background(Color(hex: 0x141D42), in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Resumen de la semana").texto(16, .semibold)
                    Text(semana.fechas).texto(14).foregroundStyle(Tema.gris)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.gris)
            }
            .padding(.leading, 12)
            .padding(.trailing, 18)
            .padding(.vertical, 10)
            .carta(radio: 34)
            .contentShape(.rect(cornerRadius: 34))
        }
        .buttonStyle(.plain)
        .origen(Encima.semana(semana.lunes), en: espacio)
        .accessibilityElement(children: .combine)
    }

    // MARK: Tendencias

    private func tendencias(_ ritmo: Ritmo, ver: @escaping (Registro) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    tituloDeTendencias(ritmo)
                    Spacer(minLength: 0)
                    periodo
                }
                VStack(alignment: .leading, spacing: 10) {
                    tituloDeTendencias(ritmo)
                    periodo
                }
            }
            Linea().stroke(Tema.division, style: StrokeStyle(lineWidth: 1, dash: [4, 4])).frame(height: 1)
            if let visto {
                elegido(visto)
                datos(visto, ritmo)
                switch ritmo.forma(visto) {
                case .uno: FichaDeHoy(registro: visto, hoy: ritmo.hoy)
                case .fichas: FichasDeLaSemana(registro: visto, dias: ritmo.diasSueltos(visto), hoy: ritmo.hoy).dynamicTypeSize(...DynamicTypeSize.xxLarge)
                case .calendario: CalendarioDelHabito(registro: visto, dias: ritmo.diasSueltos(visto), hoy: ritmo.hoy).dynamicTypeSize(...DynamicTypeSize.xxLarge)
                case .barras: columnas(ritmo, [visto])
                }
                BotonDeVidrio("Ver hábito", .secundario(texto: Tema.enlace)) { abrir(visto.id) }
            } else {
                etapas
                if rango == .dia, etapa != nil {
                    RejillaDeHoy(registros: deLaEtapa, hoy: ritmo.hoy, ver: ver)
                    pie(cuenta(ritmo.cuenta(deLaEtapa)))
                } else {
                    columnas(ritmo, deLaEtapa)
                }
            }
        }
        .padding(18)
        .carta(radio: 32)
    }

    private func tituloDeTendencias(_ ritmo: Ritmo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tendencias").texto(20, .bold).accessibilityAddTraits(.isHeader)
            Text(ritmo.fechas).texto(13).foregroundStyle(Tema.gris)
        }
        .layoutPriority(1)
    }

    private var periodo: some View {
        Menu {
            Picker("Periodo", selection: Binding { rango } set: { nuevo in cambiar { rango = nuevo } }) {
                ForEach(Rango.allCases) { Text($0.nombre).tag($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(rango.nombre).texto(15, .medium).lineLimit(1).fixedSize()
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .control()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Periodo")
        .accessibilityValue(rango.nombre)
    }

    /// Siempre cuatro: caben a lo ancho sin importar cuántos hábitos haya.
    private var etapas: some View {
        Parejas {
            pastilla(String(localized: "Todos"), nil)
            ForEach(Momento.allCases) { pastilla($0.nombre, $0) }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func pastilla(_ nombre: String, _ valor: Momento?) -> some View {
        Button { cambiar { etapa = valor } } label: {
            Text(nombre)
                .texto(15, .medium)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .control(elegido: etapa == valor)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(etapa == valor ? .isSelected : [])
    }

    /// El hábito que se ve, con su equis, y flechas para pasar al de al lado sin volver a la lista.
    private func elegido(_ registro: Registro) -> some View {
        HStack(spacing: 8) {
            Button { cambiar { viendo = nil } } label: {
                HStack(spacing: 8) {
                    ObjetoEnDisco(objeto: registro.objeto, disco: 34, lado: 29, fondo: Color(hex: 0xE3ECFB))
                    Text(registro.nombre).texto(15, .medium).lineLimit(1)
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold))
                }
                .padding(.leading, 6)
                .padding(.trailing, 14)
                .frame(minHeight: 44)
                .control(elegido: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(registro.nombre)
            .accessibilityHint("Lo quita de la gráfica y vuelve a todos")
            Spacer(minLength: 0)
            flecha("chevron.backward", "Hábito anterior", -1)
            flecha("chevron.forward", "Hábito siguiente", 1)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func flecha(_ icono: String, _ nombre: LocalizedStringKey, _ paso: Int) -> some View {
        Button {
            let lista = deLaEtapa.contains { $0.id == viendo } ? deLaEtapa : registros
            guard let i = lista.firstIndex(where: { $0.id == viendo }) else { return }
            cambiar { viendo = lista[(i + paso + lista.count) % lista.count].id }
        } label: {
            Image(systemName: icono).font(.system(size: 15, weight: .semibold)).frame(width: 44, height: 44).control()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nombre)
    }

    private func datos(_ registro: Registro, _ ritmo: Ritmo) -> some View {
        let cuenta = ritmo.cuenta(registro)
        let estado = registro.huella(ritmo.hoy).nombre
        // Recién creado, «0 de 0» no dice nada.
        let enDias = rango != .dia && cuenta.tocaban > 0
        let nota = Nota(registro.enPausa != nil ? String(localized: "En pausa") : Etapa(veces: registro.veces).nombre)
        let dato = HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(enDias ? cuenta.texto : estado).texto(30, .bold)
            if enDias { Text(cuenta.tocaban == 1 ? "día" : "días").texto(15, .medium).foregroundStyle(Tema.gris) }
        }
        return VStack(alignment: .leading, spacing: 0) {
            // La nota va junto al número: al lado de la hora no siempre cabe, y la tarjeta daría saltos.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    dato.fixedSize()
                    Spacer(minLength: 0)
                    nota.fixedSize()
                }
                VStack(alignment: .leading, spacing: 8) {
                    dato
                    nota
                }
            }
            if let hora = hora(registro) { Text(hora).texto(14).foregroundStyle(Tema.gris) }
        }
        .accessibilityElement(children: .combine)
    }

    private func hora(_ registro: Registro) -> String? {
        if rango == .dia, let marcada = registro.marcadaHoy { return String(localized: "Hoy \(Espera.aLas(marcada, completa: true))") }
        return registro.horaHabitual.map { String(localized: "Casi siempre \(Espera.aLas($0, completa: true))") }
    }

    @ViewBuilder
    private func columnas(_ ritmo: Ritmo, _ registros: [Registro]) -> some View {
        let columnas = ritmo.columnas(registros)
        GraficaDeColumnas(columnas: columnas, sinMarcas: ritmo.sinMarcas, tocada: $tocada)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        if ritmo.sinMarcas {
            pie(String(localized: "Aquí verás tus días conforme los marques."))
        } else if let columna = columnas.first(where: { $0.id == tocada }) {
            pie("\(columna.nombre): \(columna.cuenta.texto)")
        } else if visto == nil {
            pie(cuenta(ritmo.cuenta(registros)))
        }
    }

    private func cuenta(_ cuenta: Cuenta) -> String {
        cuenta.tocaban == 0 ? String(localized: "Nada que contar aquí.") : String(localized: "Hiciste \(cuenta.hechas) de \(cuenta.tocaban) cosas.")
    }

    private func pie(_ texto: String) -> some View {
        Text(texto)
            .texto(14)
            .foregroundStyle(Tema.gris)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, -4)
    }

    // MARK: Destacan

    private func destacan(_ destacados: [Destacado], ver: @escaping (Registro) -> Void) -> some View {
        let acomodo = letra.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 12) {
            encabezado("Destacan")
            acomodo {
                ForEach(destacados) { destacado in
                    Button { ver(destacado.registro) } label: { tarjeta(destacado) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Lo muestra en la gráfica")
                }
                // Una sola no se estira a todo lo ancho.
                if destacados.count == 1, !letra.isAccessibilitySize { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tarjeta(_ destacado: Destacado) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(destacado.registro.nombre)
                .texto(15)
                .foregroundStyle(Tema.gris)
                .multilineTextAlignment(.leading)
                .padding(.trailing, 50)
                .frame(minHeight: 40, alignment: .top)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(destacado.dato).texto(24, .bold)
                Text(destacado.unidad).texto(14, .medium).foregroundStyle(Tema.gris)
            }
            Nota(destacado.nota)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            Image(destacado.registro.objeto)
                .resizable()
                .interpolation(.high)
                .frame(width: 52, height: 52)
                .padding(12)
                .accessibilityHidden(true)
        }
        .carta(radio: 28)
        .contentShape(.rect(cornerRadius: 28))
    }

    private func encabezado(_ titulo: LocalizedStringKey) -> some View {
        Text(titulo)
            .texto(20, .bold)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 4)
            .padding(.top, 8)
    }

    // MARK: Lista

    private func lista(_ ritmo: Ritmo, ver: @escaping (Registro) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                encabezado("Hábito por hábito")
                Text("Toca uno para verlo en la gráfica.").texto(14).foregroundStyle(Tema.gris).padding(.horizontal, 4)
            }
            ForEach(Momento.allCases.filter { etapa == nil || etapa == $0 }) { momento in
                let suyos = registros.filter { !$0.todoElDia && $0.momento == momento }
                if !suyos.isEmpty { grupo(momento, suyos, ritmo, ver: ver) }
            }
            let deTodoElDia = registros.filter(\.todoElDia)
            if !deTodoElDia.isEmpty { grupo(nil, deTodoElDia, ritmo, ver: ver) }
        }
    }

    /// Sin momento, lo de todo el día.
    private func grupo(_ momento: Momento?, _ suyos: [Registro], _ ritmo: Ritmo, ver: @escaping (Registro) -> Void) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if let momento {
                    Image(Paisaje(momento: momento, fase: Luna.fase(.now)).icono)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 26, height: 26)
                        .accessibilityHidden(true)
                }
                Text(momento?.nombre ?? String(localized: "Todo el día")).texto(15, .semibold).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !ritmo.sinMarcas, let porCiento = ritmo.cuenta(suyos).porCiento {
                    Text("\(porCiento)%").texto(15, .semibold)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .padding(.bottom, 6)
            ForEach(suyos) { fila($0, ritmo, ver: ver) }
        }
        .padding(.horizontal, 8)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .carta(radio: 28)
    }

    private func fila(_ registro: Registro, _ ritmo: Ritmo, ver: @escaping (Registro) -> Void) -> some View {
        let cuenta = ritmo.cuenta(registro)
        let nota = nota(registro, ritmo)
        let hechaHoy = rango == .dia && registro.hecho(ritmo.hoy)
        let elegida = registro.id == viendo
        return Button { ver(registro) } label: {
            HStack(spacing: 12) {
                ObjetoEnDisco(objeto: registro.objeto, disco: 46, lado: 38, fondo: Tema.discoDeRitmo)
                VStack(alignment: .leading, spacing: nota == nil ? 7 : 1) {
                    Text(registro.nombre).texto(16, .medium).multilineTextAlignment(.leading)
                    if let nota {
                        Text(nota).texto(14).foregroundStyle(Tema.gris)
                    } else if rango == .semana {
                        SieteDias(semana: ritmo.dias.map(registro.huella), ancho: 18, alto: 6)
                    } else {
                        avance(cuenta.parte ?? 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if hechaHoy {
                    Check(16).foregroundStyle(Tema.enlace)
                } else if nota == nil {
                    Text(cuenta.texto).texto(15).monospacedDigit().foregroundStyle(Tema.gris)
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 60)
            .background(elegida ? Tema.sobreCarta : .clear, in: .rect(cornerRadius: 22))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(registro.nombre)
        .accessibilityValue(nota ?? cuenta.texto)
        .accessibilityHint("Lo muestra en la gráfica")
        .accessibilityAddTraits(elegida ? [.isButton, .isSelected] : .isButton)
    }

    private func avance(_ parte: Double) -> some View {
        Capsule()
            .fill(Tema.anillo)
            .frame(width: 150, height: 6)
            .overlay(alignment: .leading) { Capsule().fill(Tema.hecho).frame(width: 150 * parte) }
    }

    /// Lo que se dice en palabras cuando no hay un avance que dibujar.
    private func nota(_ registro: Registro, _ ritmo: Ritmo) -> String? {
        if let pausa = registro.enPausa { return pausa }
        if registro.hechos.isEmpty, registro.partes.isEmpty { return String(localized: "Aún sin marcar") }
        if rango == .dia {
            let huella = registro.huella(ritmo.hoy)
            guard huella == .hecha else { return huella == .descanso ? String(localized: "Hoy descansa") : huella.nombre }
            return registro.marcadaHoy.map { Espera.aLas($0, completa: true).conMayuscula } ?? String(localized: "Hecha")
        }
        return ritmo.cuenta(registro).tocaban == 0 ? String(localized: "Nada que contar aún") : nil
    }
}

private struct Linea: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        }
    }
}
