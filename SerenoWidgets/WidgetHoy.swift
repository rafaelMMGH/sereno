import SwiftUI
import WidgetKit

/// Lo que toca en este momento, para ver y marcar.
struct WidgetHoy: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Hoy", provider: Proveedor()) { entrada in
            VistaHoy(resumen: entrada.resumen)
        }
        .configurationDisplayName("Hoy")
        .description("Lo que toca en este momento del día.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

private struct VistaHoy: View {
    let resumen: ResumenDeMomento?

    @Environment(\.widgetFamily) private var familia
    @Environment(\.widgetRenderingMode) private var modo

    private var paleta: Paleta { Paleta(modo) }

    var body: some View {
        Group {
            if let resumen {
                switch familia {
                case .accessoryRectangular: Bloqueo(resumen: resumen, paleta: paleta)
                case .systemSmall: Pequeno(resumen: resumen, paleta: paleta)
                case .systemLarge: Grande(resumen: resumen, paleta: paleta)
                default: Mediano(resumen: resumen, paleta: paleta)
                }
            } else {
                SinAbrir(paleta: paleta)
            }
        }
        .enWidget()
        .widgetURL(resumen.map { Enlace.momento($0.momento).url })
    }
}

private struct Encabezado: View {
    let resumen: ResumenDeMomento
    let paleta: Paleta
    var tamano: CGFloat = 18

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(resumen.momento.nombre)
                .texto(tamano, .semibold)
                .foregroundStyle(paleta.tinta)
            Spacer()
            Text(resumen.estado)
                .texto(15)
                .foregroundStyle(paleta.secundario)
        }
        .lineLimit(1)
    }
}

private struct Pequeno: View {
    let resumen: ResumenDeMomento
    let paleta: Paleta

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(resumen.momento.nombre)
                .texto(18, .semibold)
                .foregroundStyle(paleta.tinta)
            Spacer(minLength: 8)
            HStack(alignment: .bottom, spacing: resumen.cosas.count > 7 ? 4 : 9) {
                ForEach(resumen.cosas) { cosa in
                    Capsule()
                        .fill(cosa.hecha ? paleta.hecho : paleta.apagado)
                        .frame(maxWidth: 10)
                        .frame(height: cosa.hecha ? 44 : 12)
                }
            }
            .frame(height: 44, alignment: .bottom)
            .accessibilityHidden(true)
            Spacer(minLength: 8)
            Text(resumen.cosas.isEmpty ? resumen.estado : String(localized: "\(resumen.hechas) de \(resumen.cosas.count)"))
                .texto(15)
                .foregroundStyle(paleta.secundario)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct Mediano: View {
    let resumen: ResumenDeMomento
    let paleta: Paleta

    var body: some View {
        let cosas = resumen.visibles(4)
        VStack(spacing: 8) {
            Encabezado(resumen: resumen, paleta: paleta)
            Spacer(minLength: 0)
            ForEach(Array(stride(from: 0, to: cosas.count, by: 2)), id: \.self) { i in
                HStack(spacing: 8) {
                    boton(cosas[i])
                    if i + 1 < cosas.count {
                        boton(cosas[i + 1])
                    } else if cosas.count > 1 {
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 46)
                    }
                }
            }
            if cosas.isEmpty { Spacer(minLength: 0) }
        }
    }

    private func boton(_ cosa: ResumenDeMomento.Cosa) -> some View {
        BotonDeCosa(cosa: cosa, dia: resumen.dia, paleta: paleta) {
            HStack(spacing: 6) {
                Text(cosa.nombre)
                    .texto(15, .semibold)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if cosa.hecha { Check(15) } else if let avance = cosa.avance { Text(avance).texto(13).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, maxHeight: 46)
        }
    }
}

private struct Grande: View {
    let resumen: ResumenDeMomento
    let paleta: Paleta

    var body: some View {
        VStack(spacing: 6) {
            Encabezado(resumen: resumen, paleta: paleta, tamano: 20)
                .padding(.bottom, 8)
            ForEach(resumen.visibles(6)) { cosa in
                BotonDeCosa(cosa: cosa, dia: resumen.dia, paleta: paleta) {
                    HStack(spacing: 8) {
                        Text(cosa.nombre)
                            .texto(16, .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if cosa.hecha { Check(15) } else if let avance = cosa.avance { Text(avance).texto(14).lineLimit(1).fixedSize() }
                        Spacer(minLength: 4)
                        if !cosa.semana.isEmpty { Barritas(semana: cosa.semana) }
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, maxHeight: 42)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct BotonDeCosa<Etiqueta: View>: View {
    let cosa: ResumenDeMomento.Cosa
    let dia: Dia
    let paleta: Paleta
    @ViewBuilder let etiqueta: Etiqueta

    var body: some View {
        Button(intent: Marcar(cosa, en: dia)) {
            etiqueta
                .foregroundStyle(cosa.hecha ? paleta.sobreHecho : paleta.tinta)
                .background(cosa.hecha ? paleta.hecho : paleta.superficie, in: .rect(cornerRadius: 13))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(cosa.nombre)
        .accessibilityValue(cosa.hecha ? String(localized: "Hecha") : cosa.avance ?? String(localized: "Sin hacer"))
    }
}

/// Pantalla de bloqueo: solo para mirar.
private struct Bloqueo: View {
    let resumen: ResumenDeMomento
    let paleta: Paleta

    private var terminado: Bool { !resumen.cosas.isEmpty && resumen.faltan == 0 }

    private var detalle: String {
        if let siguiente = resumen.siguiente { return siguiente.nombre }
        return terminado && resumen.momento == .noche ? String(localized: "Buenas noches") : String(localized: "Todo a su paso")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(terminado ? String(localized: "\(resumen.momento.nombre) lista") : resumen.estado)
                .font(.headline)
                .foregroundStyle(paleta.tinta)
            Text(detalle)
                .font(.subheadline)
                .foregroundStyle(paleta.secundario)
            if !resumen.cosas.isEmpty {
                HStack(spacing: resumen.cosas.count > 8 ? 2 : 5) {
                    ForEach(0..<resumen.cosas.count, id: \.self) { i in
                        Capsule().fill(i < resumen.hechas ? paleta.hecho : paleta.apagado)
                    }
                }
                .frame(height: 6)
                .padding(.top, 5)
                .widgetAccentable()
                .accessibilityHidden(true)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct SinAbrir: View {
    let paleta: Paleta

    var body: some View {
        Text("Abre Sereno para empezar")
            .texto(16, .semibold)
            .minimumScaleFactor(0.7)
            .foregroundStyle(paleta.tinta)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
