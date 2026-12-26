import SwiftData
import SwiftUI

/// La sección de sugerencias: la idea que toca, lo que se acaba de responder o nada.
struct UnaIdea<Encabezado: View>: View {
    let hoy: Dia
    var conEvidencia = true
    let lector: ScrollViewProxy
    let alAgregar: () -> Void
    @ViewBuilder let encabezado: Encabezado

    @Environment(\.modelContext) private var contexto
    @Environment(\.accessibilityReduceMotion) private var menosMovimiento
    @Query private var actividades: [Actividad]
    @State private var fallo = false
    @State private var mirando: Idea?

    private var sugerencias: Sugerencias { .comun }

    var body: some View {
        Group {
            if let respuesta = sugerencias.respuesta, respuesta.dia == hoy {
                seccion {
                    hecho(
                        respuesta.idea.objeto,
                        respuesta.aceptada ? respuesta.idea.listo : respuesta.idea.igual
                    ) { try sugerencias.deshacer(Diario(contexto: contexto), actividades, hoy: hoy) }
                }
            } else if sugerencias.recienApagadas {
                seccion {
                    hecho(nil, (String(localized: "Sin sugerencias"), String(localized: "Puedes prenderlas en el engrane de Hoy."))) { sugerencias.prendidas = true }
                }
            } else if let idea = sugerencias.siguiente(actividades, hoy: hoy) {
                seccion { tarjeta(idea) }
            }
        }
        .sheet(item: $mirando) { idea in
            PorQueView(idea: idea) { responder(idea, $0) }
        }
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private func seccion(@ViewBuilder _ contenido: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            encabezado
            contenido()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
        .id("unaIdea")
    }

    private func tarjeta(_ idea: Idea) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ObjetoEnDisco(objeto: idea.objeto, disco: 48, lado: 40, fondo: Tema.discoDeRitmo)
                VStack(alignment: .leading, spacing: 4) {
                    Text(idea.titulo).texto(17, .semibold).accessibilityAddTraits(.isHeader)
                    Text(idea.detalle).texto(15).foregroundStyle(Tema.gris)
                }
            }
            if conEvidencia { EvidenciaDeIdea(idea: idea) }
            VStack(spacing: 2) {
                BotonesDeIdea(idea: idea) { responder(idea, $0) }
                BotonDeTexto("Por qué esta idea", color: Tema.enlace) { mirando = idea }
                    .padding(.bottom, -10)
            }
        }
        .padding(18)
        .carta(radio: 28)
        .transition(.opacity)
    }

    private func hecho(_ objeto: String?, _ texto: (titulo: String, detalle: String), deshacer: @escaping () throws -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let objeto { ObjetoEnDisco(objeto: objeto, disco: 48, lado: 40, fondo: Tema.discoDeRitmo) }
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(texto.titulo).texto(17, .semibold)
                    Text(texto.detalle).texto(15).foregroundStyle(Tema.gris)
                }
                .accessibilityElement(children: .combine)
                Button { intentar(deshacer) } label: {
                    Text("Deshacer").texto(15, .semibold).foregroundStyle(Tema.enlace).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .carta(radio: 28)
        .transition(.opacity)
    }

    private func responder(_ idea: Idea, _ respuesta: BotonesDeIdea.Respuesta) {
        intentar {
            switch respuesta {
            case .si: try sugerencias.aceptar(idea, Diario(contexto: contexto), actividades, hoy: hoy)
            case .no: sugerencias.rechazar(idea, hoy: hoy)
            case .ninguna: sugerencias.apagarDesdeUnaIdea()
            }
        }
        guard !fallo else { return }
        if respuesta == .si, idea.clase == .nueva { return alAgregar() }
        if respuesta == .si { AccessibilityNotification.Announcement(idea.listo.titulo).post() }
    }

    private func intentar(_ hacer: () throws -> Void) {
        do {
            try withAnimation(menosMovimiento ? nil : .smooth(duration: 0.35)) {
                try hacer()
                // La tarjeta cambia de alto: sin esto, lo que dice y «Deshacer» pueden quedar fuera de la vista.
                lector.scrollTo("unaIdea", anchor: UnitPoint(x: 0.5, y: 0.3))
            }
        } catch { fallo = true }
    }
}

/// Aceptar o dejarla como está.
struct BotonesDeIdea: View {
    enum Respuesta { case si, no, ninguna }

    let idea: Idea
    let alResponder: (Respuesta) -> Void

    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        // Cada uno toma el ancho de su texto. Con letra grande, uno sobre otro.
        let acomodo = letra >= .xxLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(Parejas(espacio: 8))
        acomodo {
            BotonDeVidrio(LocalizedStringKey(idea.si)) { alResponder(.si) }
            BotonDeVidrio(LocalizedStringKey(idea.no), .secundario()) { alResponder(.no) }
        }
    }
}

/// De dónde salió la idea y qué cambia si se acepta.
private struct PorQueView: View {
    let idea: Idea
    let alResponder: (BotonesDeIdea.Respuesta) -> Void

    @Environment(\.dismiss) private var cerrar
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        Hoja {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Por qué esta idea").texto(22, .semibold).accessibilityAddTraits(.isHeader)
                    Text(idea.fuente).texto(15).foregroundStyle(Tema.gris)
                }
                EvidenciaDeIdea(idea: idea)
                if !idea.datos.isEmpty { datos }
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(idea.puntos, id: \.texto) { punto in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: punto.icono)
                                .font(.system(size: 17))
                                .foregroundStyle(Tema.enlace)
                                .frame(width: 22)
                                .accessibilityHidden(true)
                            Text(punto.texto).texto(15)
                        }
                    }
                }
                VStack(spacing: 8) {
                    BotonDeVidrio(LocalizedStringKey(idea.si)) { responder(.si) }
                    BotonDeVidrio(LocalizedStringKey(idea.no), .secundario()) { responder(.no) }
                    BotonDeTexto("No quiero sugerencias", color: Tema.gris) { responder(.ninguna) }
                }
            }
            .foregroundStyle(Tema.tinta)
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(claro: 0xFFFFFF, oscuro: 0x171A2B))
    }

    private var datos: some View {
        let acomodo = letra.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return acomodo {
            ForEach(Array(idea.datos.enumerated()), id: \.offset) { i, dato in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "\(dato.numero)").texto(26, .bold).foregroundStyle(i == 0 ? Tema.enlace : Tema.tinta)
                    Text(dato.texto).texto(14).foregroundStyle(Tema.gris)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .carta(radio: 22)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func responder(_ respuesta: BotonesDeIdea.Respuesta) {
        cerrar()
        alResponder(respuesta)
    }
}
